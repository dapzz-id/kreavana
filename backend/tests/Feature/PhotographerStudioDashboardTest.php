<?php

namespace Tests\Feature;

use App\Enums\RoleType;
use App\Models\CreatorCapacitySchedule;
use App\Models\CreatorService;
use App\Models\JobContract;
use App\Models\Opportunity;
use App\Models\OpportunityApplication;
use App\Models\PortfolioItem;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class PhotographerStudioDashboardTest extends TestCase
{
    use RefreshDatabase;

    public function test_photographer_dashboard_overview_returns_real_database_workspace_metrics(): void
    {
        $photographer = User::factory()->create([
            'role' => RoleType::Creator,
            'sub_role' => 'photographer',
            'is_creator_approved' => true,
            'is_verified' => true,
            'used_storage_bytes' => 52428800, // 50 MB
            'photography_gear' => ['Sony A7IV', '85mm f/1.4 GM'],
            'photography_niches' => ['Wedding', 'Produk & UMKM'],
            'photography_service_areas' => ['Jakarta', 'Bekasi'],
        ]);

        $client = User::factory()->create(['role' => RoleType::User]);

        $opp = Opportunity::factory()->create([
            'posted_by' => $client->id,
            'title' => 'Pemotretan Wedding Outdoor',
            'sub_role_slug' => 'photographer',
            'status' => 'open',
        ]);

        JobContract::create([
            'creator_id' => $photographer->id,
            'client_id' => $client->id,
            'opportunity_id' => $opp->id,
            'title' => 'Sesi Wedding Outdoor',
            'agreed_price' => 4500000,
            'escrow_amount' => 2250000,
            'work_status' => 'in_progress',
            'contract_status' => 'approved',
            'payment_status' => 'escrow_held',
            'scheduled_start_date' => now()->addDays(3)->toDateString(),
            'scheduled_end_date' => now()->addDays(3)->toDateString(),
        ]);

        OpportunityApplication::create([
            'opportunity_id' => $opp->id,
            'creator_id' => $photographer->id,
            'sub_role_slug' => 'photographer',
            'pitch_message' => 'Siap menangani dokumentasi wedding.',
            'status' => 'approved',
            'worker_status' => 'in_progress',
            'worker_progress' => 55,
        ]);

        PortfolioItem::create([
            'user_id' => $photographer->id,
            'title' => 'Golden Hour Wedding',
            'category' => 'wedding',
            'image_url' => 'https://cdn.kreavana.com/portfolio/golden-hour.jpg',
        ]);

        CreatorService::create([
            'creator_id' => $photographer->id,
            'title' => 'Paket Wedding Full Day',
            'description' => 'Liputan akad + resepsi',
            'category' => 'creator_package',
            'package_type' => 'foto_paket',
            'price' => 6000000,
            'status' => 'active',
            'package_specs' => [
                'duration_hours' => 8,
                'edited_photos_count' => 100,
                'delivery_days' => 7,
                'includes_raw' => true,
                'includes_print_album' => true,
            ],
        ]);

        // Block next Saturday to verify weekend_availability reflects DB schedule
        $nextSat = now()->next(\Carbon\Carbon::SATURDAY)->toDateString();
        CreatorCapacitySchedule::create([
            'creator_id' => $photographer->id,
            'date' => $nextSat,
            'max_capacity' => 0,
            'is_unavailable' => true,
            'notes' => 'Libur keluarga',
        ]);

        $res = $this->actingAsApi($photographer)->getJson('/api/client-dashboard/overview?role_type=creator');
        $res->assertStatus(200);

        $ws = $res->json('data.photographer_workspace');
        $this->assertNotNull($ws);
        $this->assertEquals(1, $ws['summary']['upcoming_shoots_count']);
        $this->assertEquals(1, $ws['summary']['editing_queue_count']);
        $this->assertEquals(1, $ws['summary']['portfolio_count']);
        $this->assertEquals(1, $ws['summary']['active_packages_count']);
        $this->assertEquals(2250000, $ws['summary']['escrow_held_amount']);
        $this->assertEquals('Sony A7IV', $ws['studio_profile']['photography_gear'][0]);
        $this->assertEquals('Editing & Retouching', $ws['post_production_queue'][0]['stage_label']);

        $blockedWeekend = collect($ws['weekend_availability'])->firstWhere('date', $nextSat);
        $this->assertNotNull($blockedWeekend);
        $this->assertEquals('blocked', $blockedWeekend['status']);
    }

    public function test_photographer_studio_profile_update_enforces_rbac_and_persists_gear_and_niches(): void
    {
        $nonPhotographer = User::factory()->create([
            'role' => RoleType::Creator,
            'sub_role' => 'videographer',
            'is_creator_approved' => true,
        ]);

        // Non-photographer blocked (403)
        $this->actingAsApi($nonPhotographer)->putJson('/api/photographer/studio-profile', [
            'photography_gear' => ['Canon R5'],
        ])->assertStatus(403);

        $photographer = User::factory()->create([
            'role' => RoleType::Creator,
            'sub_role' => 'photographer',
            'is_creator_approved' => true,
        ]);

        $res = $this->actingAsApi($photographer)->putJson('/api/photographer/studio-profile', [
            'photography_gear' => ['Canon R6 II', 'RF 50mm f/1.2', 'Canon R6 II'],
            'photography_niches' => ['Wedding', 'Wisuda'],
            'photography_service_areas' => ['Bandung', 'Jakarta'],
        ]);
        $res->assertStatus(200);

        $fresh = $photographer->fresh();
        $this->assertEquals(['Canon R6 II', 'RF 50mm f/1.2'], $fresh->photography_gear);
        $this->assertEquals(['Wedding', 'Wisuda'], $fresh->photography_niches);
        $this->assertEquals(['Bandung', 'Jakarta'], $fresh->photography_service_areas);
    }

    public function test_creator_service_persists_structured_photography_package_specs(): void
    {
        $photographer = User::factory()->create([
            'role' => RoleType::Creator,
            'sub_role' => 'photographer',
            'is_creator_approved' => true,
        ]);

        $res = $this->actingAsApi($photographer)->postJson('/api/creator-services', [
            'title' => 'Paket Foto Produk UMKM',
            'description' => 'Foto katalog produk dengan lighting studio.',
            'category' => 'creator_package',
            'package_type' => 'foto_paket',
            'price' => 1250000,
            'thumbnail_url' => 'https://cdn.kreavana.com/thumbs/produk.jpg',
            'package_specs' => json_encode([
                'duration_hours' => 4,
                'edited_photos_count' => 30,
                'delivery_days' => 3,
                'includes_raw' => false,
                'includes_print_album' => false,
            ]),
        ]);

        $res->assertStatus(201);
        $serviceId = $res->json('data.id');
        $service = CreatorService::find($serviceId);
        $this->assertNotNull($service);
        $this->assertEquals(4, $service->package_specs['duration_hours']);
        $this->assertEquals(30, $service->package_specs['edited_photos_count']);
        $this->assertEquals(3, $service->package_specs['delivery_days']);
        $this->assertFalse($service->package_specs['includes_raw']);
    }
}
