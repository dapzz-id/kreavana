<?php

namespace Tests\Feature;

use App\Enums\ContractStatus;
use App\Enums\CreatorSubRole;
use App\Enums\RoleType;
use App\Enums\WorkStatus;
use App\Models\CreatorService;
use App\Models\JobContract;
use App\Models\Opportunity;
use App\Models\OpportunityApplication;
use App\Models\OpportunityReview;
use App\Models\PortfolioItem;
use App\Models\User;
use Database\Seeders\VideographerDemoSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class VideographerProductionSuiteTest extends TestCase
{
    use RefreshDatabase;

    public function test_videographer_dashboard_overview_returns_real_production_suite_workspace(): void
    {
        $videographer = User::factory()->create([
            'name' => 'Cinema Craft Studio',
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::VIDEOGRAPHER->value,
            'is_creator_approved' => true,
            'is_verified' => true,
            'used_storage_bytes' => 104857600, // 100 MB
            'video_gear' => ['Sony FX3', 'DJI RS4 Pro'],
            'video_capabilities' => ['4K 60fps 10-bit', 'S-Log3 / DaVinci Grading'],
            'video_niches' => ['Company Profile', 'Wedding Cinema'],
            'video_service_areas' => ['Jabodetabek', 'Bandung'],
        ]);

        $client = User::factory()->create(['role' => RoleType::User]);

        $opp = Opportunity::factory()->open()->forUser($client->id)->create([
            'title' => 'Produksi Video Company Profile BUMN',
            'sub_role_slug' => 'videographer',
        ]);

        $shootDate = now()->startOfDay()->addDays(4);
        JobContract::create([
            'creator_id' => $videographer->id,
            'client_id' => $client->id,
            'opportunity_id' => $opp->id,
            'title' => 'Syuting Company Profile 2 Hari',
            'agreed_price' => 18000000,
            'escrow_amount' => 9000000,
            'contract_status' => ContractStatus::Active,
            'work_status' => WorkStatus::InProgress,
            'payment_status' => 'escrow_held',
            'scheduled_start_date' => $shootDate->toDateString(),
            'scheduled_end_date' => $shootDate->copy()->addDay()->toDateString(),
        ]);

        OpportunityApplication::create([
            'opportunity_id' => $opp->id,
            'creator_id' => $videographer->id,
            'sub_role_slug' => 'videographer',
            'pitch_message' => 'Tim kamera cinema 4K siap produksi.',
            'status' => 'approved',
            'worker_status' => 'in_progress',
            'worker_progress' => 70, // Color Grading & Audio Mix stage
        ]);

        PortfolioItem::create([
            'user_id' => $videographer->id,
            'title' => 'Showreel Cinema 2026',
            'category' => 'commercial',
            'image_url' => 'https://cdn.kreavana.com/showreel/cinema-2026.jpg',
        ]);

        CreatorService::create([
            'creator_id' => $videographer->id,
            'title' => 'Paket Video Company Profile 4K',
            'description' => 'Full production dengan color grading cinema.',
            'category' => 'creator_package',
            'package_type' => 'video_paket',
            'price' => 15000000,
            'status' => 'active',
            'package_specs' => [
                'shoot_duration_hours' => 8,
                'final_video_minutes' => 5,
                'resolution' => '4K 60fps Cinema',
                'delivery_days' => 14,
                'revisions_count' => 2,
                'includes_color_grading' => true,
                'includes_drone' => true,
            ],
        ]);

        $res = $this->actingAsApi($videographer)
            ->getJson('/api/client-dashboard/overview?role_type=creator');

        $res->assertStatus(200);
        $ws = $res->json('data.videographer_workspace');
        $this->assertNotNull($ws);

        $this->assertSame(1, $ws['summary']['upcoming_shoots_count']);
        $this->assertSame(4, $ws['summary']['next_shoot_countdown_days']);
        $this->assertSame(1, $ws['summary']['post_production_count']);
        $this->assertSame(1, $ws['summary']['showreel_count']);
        $this->assertSame(1, $ws['summary']['active_packages_count']);
        $this->assertSame(9000000, $ws['summary']['escrow_held_amount']);
        $this->assertSame('Rp 9.000.000', $ws['summary']['escrow_held_formatted']);

        // Call sheet countdown & 4-stage pipeline label
        $this->assertSame('H-4', $ws['upcoming_shoots'][0]['countdown_label']);
        $this->assertSame('Color Grading & Audio Mix', $ws['post_production_pipeline'][0]['stage_label']);

        // Studio profile persisted
        $this->assertSame(['Sony FX3', 'DJI RS4 Pro'], $ws['studio_profile']['video_gear']);
        $this->assertSame(['4K 60fps 10-bit', 'S-Log3 / DaVinci Grading'], $ws['studio_profile']['video_capabilities']);
    }

    public function test_videographer_studio_profile_enforces_rbac_and_persists_deduplicated_data(): void
    {
        $nonVideographer = User::factory()->create([
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::PHOTOGRAPHER->value,
            'is_creator_approved' => true,
        ]);

        $this->actingAsApi($nonVideographer)->getJson('/api/videographer/studio-profile')->assertStatus(403);
        $this->actingAsApi($nonVideographer)->putJson('/api/videographer/studio-profile', [
            'video_gear' => ['Sony FX6'],
        ])->assertStatus(403);

        $videographer = User::factory()->create([
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::VIDEOGRAPHER->value,
            'is_creator_approved' => true,
        ]);

        // Over max:12 capabilities must return 422
        $this->actingAsApi($videographer)->putJson('/api/videographer/studio-profile', [
            'video_capabilities' => array_map(fn ($i) => "Cap $i", range(1, 13)),
        ])->assertStatus(422);

        $res = $this->actingAsApi($videographer)->putJson('/api/videographer/studio-profile', [
            'video_gear' => ['Sony FX3', 'Aputure 300D', 'Sony FX3'],
            'video_capabilities' => ['4K 60fps 10-bit', 'Drone Aerial 4K', '4K 60fps 10-bit'],
            'video_niches' => ['TVC / Iklan Komersial', 'Aftermovie Event'],
            'video_service_areas' => ['Jakarta', 'Bali', 'Jakarta'],
        ]);

        $res->assertStatus(200);
        $fresh = $videographer->fresh();
        $this->assertSame(['Sony FX3', 'Aputure 300D'], $fresh->video_gear);
        $this->assertSame(['4K 60fps 10-bit', 'Drone Aerial 4K'], $fresh->video_capabilities);
        $this->assertSame(['TVC / Iklan Komersial', 'Aftermovie Event'], $fresh->video_niches);
        $this->assertSame(['Jakarta', 'Bali'], $fresh->video_service_areas);

        $getRes = $this->actingAsApi($videographer)->getJson('/api/videographer/studio-profile');
        $getRes->assertStatus(200);
        $this->assertSame(['Sony FX3', 'Aputure 300D'], $getRes->json('data.studio_profile.video_gear'));
    }

    public function test_creator_service_persists_structured_videography_package_specs(): void
    {
        $videographer = User::factory()->create([
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::VIDEOGRAPHER->value,
            'is_creator_approved' => true,
        ]);

        $res = $this->actingAsApi($videographer)->postJson('/api/creator-services', [
            'title' => 'Paket Aftermovie Event 4K + Reels',
            'description' => 'Liputan cinematic 1 hari penuh + 1 reels vertikal.',
            'category' => 'creator_package',
            'package_type' => 'video_paket',
            'price' => 8500000,
            'thumbnail_url' => 'https://cdn.kreavana.com/thumbs/aftermovie.jpg',
            'package_specs' => json_encode([
                'shoot_duration_hours' => 8,
                'final_video_minutes' => 3,
                'resolution' => '4K UHD',
                'delivery_days' => 7,
                'revisions_count' => 2,
                'includes_color_grading' => true,
                'includes_drone' => false,
                'includes_vertical_reels' => true,
                'includes_raw_footage' => false,
            ]),
        ]);

        $res->assertStatus(201);
        $service = CreatorService::find($res->json('data.id'));
        $this->assertNotNull($service);
        $this->assertSame(8, $service->package_specs['shoot_duration_hours']);
        $this->assertSame(3, $service->package_specs['final_video_minutes']);
        $this->assertSame('4K UHD', $service->package_specs['resolution']);
        $this->assertSame(7, $service->package_specs['delivery_days']);
        $this->assertSame(2, $service->package_specs['revisions_count']);
        $this->assertTrue($service->package_specs['includes_color_grading']);
        $this->assertFalse($service->package_specs['includes_drone']);
        $this->assertTrue($service->package_specs['includes_vertical_reels']);
        $this->assertFalse($service->package_specs['includes_raw_footage']);
    }

    public function test_videographer_dashboard_aggregates_reviews_and_prioritizes_upcoming_shoots(): void
    {
        $videographer = User::factory()->create([
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::VIDEOGRAPHER->value,
            'is_creator_approved' => true,
        ]);
        $client = User::factory()->create(['role' => RoleType::User]);

        $opp = Opportunity::factory()->closed()->forUser($client->id)->create([
            'title' => 'Proyek Video Event',
            'sub_role_slug' => 'videographer',
        ]);
        $opp2 = Opportunity::factory()->closed()->forUser($client->id)->create([
            'title' => 'Proyek Video Event 2',
            'sub_role_slug' => 'videographer',
        ]);

        OpportunityReview::create([
            'opportunity_id' => $opp->id,
            'reviewer_id' => $client->id,
            'creator_id' => $videographer->id,
            'review_direction' => 'client_to_creator',
            'rating' => 4.8,
            'is_revealed' => true,
            'dispute_status' => 'none',
            'comment' => 'Sinematografi tajam dan delivery cepat.',
        ]);

        // Removed dispute review should be excluded from aggregate
        OpportunityReview::create([
            'opportunity_id' => $opp2->id,
            'reviewer_id' => $client->id,
            'creator_id' => $videographer->id,
            'review_direction' => 'client_to_creator',
            'rating' => 1.0,
            'is_revealed' => true,
            'dispute_status' => 'removed',
        ]);

        // Seed 7 past-due contracts + 1 upcoming H+2 contract to verify upcoming shoot prioritization
        for ($i = 1; $i <= 7; $i++) {
            JobContract::create([
                'creator_id' => $videographer->id,
                'client_id' => $client->id,
                'title' => "Past Contract $i",
                'agreed_price' => 1000000,
                'escrow_amount' => 1000000,
                'contract_status' => ContractStatus::Active,
                'work_status' => WorkStatus::InProgress,
                'scheduled_start_date' => now()->subDays(20 - $i)->toDateString(),
            ]);
        }

        JobContract::create([
            'creator_id' => $videographer->id,
            'client_id' => $client->id,
            'title' => 'Upcoming H-2 Shoot',
            'agreed_price' => 5000000,
            'escrow_amount' => 5000000,
            'contract_status' => ContractStatus::Approved,
            'work_status' => WorkStatus::Scheduled,
            'scheduled_start_date' => now()->addDays(2)->toDateString(),
        ]);

        $res = $this->actingAsApi($videographer)
            ->getJson('/api/client-dashboard/overview?role_type=creator');

        $res->assertStatus(200);
        $ws = $res->json('data.videographer_workspace');
        $this->assertNotNull($ws);
        $this->assertSame(1, $ws['summary']['reviews_count']);
        $this->assertEquals(4.8, $ws['summary']['avg_rating']);
        $this->assertSame(2, $ws['summary']['next_shoot_countdown_days']);
        $this->assertSame('Upcoming H-2 Shoot', $ws['upcoming_shoots'][0]['title']);
        $this->assertSame('H-2', $ws['upcoming_shoots'][0]['countdown_label']);
    }

    public function test_portfolio_store_validates_image_url_and_videographer_seeder_populates_empty_menus(): void
    {
        $videographer = User::factory()->create([
            'email' => 'videographer@kreavana.id',
            'username' => 'videographer_demo',
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::VIDEOGRAPHER->value,
            'is_creator_approved' => true,
        ]);
        User::factory()->create([
            'email' => 'client@kreavana.id',
            'username' => 'client_demo',
            'role' => RoleType::User,
        ]);

        // Reject unsafe javascript: URL
        $this->actingAsApi($videographer)->postJson('/api/portfolio', [
            'title' => 'Invalid Showreel',
            'image_url' => 'javascript:alert(1)',
        ])->assertStatus(422);

        // Accept valid https URL
        $this->actingAsApi($videographer)->postJson('/api/portfolio', [
            'title' => 'Showreel URL Valid',
            'category' => 'Commercial',
            'image_url' => 'https://cdn.kreavana.com/showreel/valid.jpg',
        ])->assertStatus(201);

        $this->seed(VideographerDemoSeeder::class);

        $pkgRes = $this->actingAsApi($videographer)
            ->getJson('/api/creator-services/mine?category=creator_package&package_type=video_paket');
        $pkgRes->assertStatus(200);
        $this->assertCount(5, $pkgRes->json('data'));

        $eqRes = $this->actingAsApi($videographer)
            ->getJson('/api/creator-services/mine?package_type=video_equipment');
        $eqRes->assertStatus(200);
        $this->assertCount(5, $eqRes->json('data'));

        $fresh = $videographer->fresh();
        $this->assertNotEmpty($fresh->video_gear);
        $this->assertNotEmpty($fresh->video_capabilities);
        $this->assertNotEmpty($fresh->video_niches);
        $this->assertNotEmpty($fresh->video_service_areas);
        $this->assertGreaterThan(0, (int) $fresh->used_storage_bytes);
    }
}
