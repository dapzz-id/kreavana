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
use App\Models\OpportunityRequirement;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class WoAtelierCommandCenterTest extends TestCase
{
    use RefreshDatabase;

    public function test_wo_dashboard_overview_returns_real_wedding_atelier_command_center_workspace(): void
    {
        $woUser = User::factory()->create([
            'name' => 'Botanical Vows WO',
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::WEDDING_ORGANIZER->value,
            'is_creator_approved' => true,
            'wo_styles' => ['Intimate Wedding', 'Adat Jawa / Sunda'],
            'wo_guest_scale' => '300 - 800 pax',
            'wo_service_types' => ['Full Planning & Konsep', 'On-The-Day Crew'],
            'wo_service_areas' => ['Jabodetabek', 'Bandung'],
        ]);

        $mua = User::factory()->create([
            'name' => 'Griya Rias Pengantin',
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::MAKEUP_ARTIST->value,
            'is_creator_approved' => true,
        ]);

        $photographer = User::factory()->create([
            'name' => 'Lensa Sakral Studio',
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::PHOTOGRAPHER->value,
            'is_creator_approved' => true,
        ]);

        $mc = User::factory()->create([
            'name' => 'MC Akad & Resepsi',
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::MC->value,
            'is_creator_approved' => true,
        ]);

        $weddingDate = now()->startOfDay()->addDays(6);
        $opp = Opportunity::factory()->open()->forUser($woUser->id)->create([
            'title' => 'Resepsi Adat Sunda — Putri & Dimas',
            'sub_role_slug' => 'wedding_organizer',
            'location' => 'Bandung',
            'event_date' => $weddingDate,
            'budget_range' => 'Rp 90.000.000 - Rp 120.000.000',
        ]);

        OpportunityRequirement::create([
            'opportunity_id' => $opp->id,
            'sub_role_slug' => 'makeup_artist',
            'quantity' => 1,
        ]);
        OpportunityRequirement::create([
            'opportunity_id' => $opp->id,
            'sub_role_slug' => 'photographer',
            'quantity' => 2,
        ]);

        // 2 approved vendors + 1 pending proposal
        OpportunityApplication::create([
            'opportunity_id' => $opp->id,
            'creator_id' => $mua->id,
            'sub_role_slug' => 'makeup_artist',
            'pitch_message' => 'Siap rias akad & resepsi adat Sunda.',
            'bid_price' => 12000000,
            'status' => 'approved',
        ]);
        OpportunityApplication::create([
            'opportunity_id' => $opp->id,
            'creator_id' => $photographer->id,
            'sub_role_slug' => 'photographer',
            'pitch_message' => 'Tim dokumentasi 2 fotografer + 1 videografer.',
            'bid_price' => 14000000,
            'status' => 'approved',
        ]);
        OpportunityApplication::create([
            'opportunity_id' => $opp->id,
            'creator_id' => $mc->id,
            'sub_role_slug' => 'mc',
            'pitch_message' => 'Siap memandu akad & resepsi bilingual.',
            'bid_price' => 4500000,
            'status' => 'pending',
        ]);

        // 1 escrow-held running contract + 1 released completed contract
        JobContract::create([
            'client_id' => $woUser->id,
            'creator_id' => $mua->id,
            'opportunity_id' => $opp->id,
            'title' => 'Kontrak MUA & Busana Adat',
            'agreed_price' => 12000000,
            'escrow_amount' => 12000000,
            'contract_status' => ContractStatus::Active,
            'work_status' => WorkStatus::InProgress,
            'payment_status' => 'escrow_held',
        ]);

        JobContract::create([
            'client_id' => $woUser->id,
            'creator_id' => $photographer->id,
            'title' => 'Prewedding Intimate Lembang',
            'agreed_price' => 7500000,
            'escrow_amount' => 0,
            'contract_status' => ContractStatus::Active,
            'work_status' => WorkStatus::Completed,
            'payment_status' => 'released',
        ]);

        $res = $this->actingAsApi($woUser)
            ->getJson('/api/client-dashboard/overview?role_type=creator');

        $res->assertStatus(200);
        $ws = $res->json('data.wo_workspace');
        $this->assertNotNull($ws);

        // Countdown & vendor readiness
        $this->assertCount(1, $ws['wedding_command_list']);
        $cmd = $ws['wedding_command_list'][0];
        $this->assertSame('Resepsi Adat Sunda — Putri & Dimas', $cmd['title']);
        $this->assertSame(6, $cmd['days_remaining']);
        $this->assertSame('H-6', $cmd['countdown_label']);
        $this->assertSame(2, $cmd['vendor_filled']);
        $this->assertSame(3, $cmd['vendor_total']);
        $this->assertSame(1, $cmd['pending_applicants']);

        // Pending proposals
        $this->assertCount(1, $ws['pending_proposals']);
        $this->assertSame('MC Akad & Resepsi', $ws['pending_proposals'][0]['creator_name']);

        // Escrow & disbursed cashflow
        $this->assertSame(12000000, $ws['summary']['escrow_held_amount']);
        $this->assertSame(7500000, $ws['summary']['disbursed_amount']);
        $this->assertSame('Rp 12.000.000', $ws['summary']['escrow_held_formatted']);
        $this->assertSame('Rp 7.500.000', $ws['summary']['disbursed_formatted']);
        $this->assertSame(6, $ws['summary']['next_wedding_countdown_days']);

        // Atelier profile
        $this->assertSame(['Intimate Wedding', 'Adat Jawa / Sunda'], $ws['atelier_profile']['wo_styles']);
        $this->assertSame('300 - 800 pax', $ws['atelier_profile']['wo_guest_scale']);
    }

    public function test_wo_atelier_profile_enforces_rbac_and_persists_deduplicated_data(): void
    {
        $nonWo = User::factory()->create([
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::EVENT_ORGANIZER->value,
            'is_creator_approved' => true,
        ]);

        $this->actingAsApi($nonWo)->getJson('/api/wo/atelier-profile')->assertStatus(403);
        $this->actingAsApi($nonWo)->putJson('/api/wo/atelier-profile', [
            'wo_styles' => ['Intimate Wedding'],
        ])->assertStatus(403);

        $woUser = User::factory()->create([
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::WEDDING_ORGANIZER->value,
            'is_creator_approved' => true,
        ]);

        // Exceeding max:12 styles returns 422
        $this->actingAsApi($woUser)->putJson('/api/wo/atelier-profile', [
            'wo_styles' => array_map(fn ($i) => "Style $i", range(1, 13)),
        ])->assertStatus(422);

        $res = $this->actingAsApi($woUser)->putJson('/api/wo/atelier-profile', [
            'wo_styles' => ['Outdoor Garden', 'Intimate Wedding', 'Outdoor Garden'],
            'wo_guest_scale' => '100 - 300 pax',
            'wo_service_types' => ['Full Planning & Konsep', 'On-The-Day Crew', 'On-The-Day Crew'],
            'wo_service_areas' => ['Jakarta', 'Bali', 'Jakarta'],
        ]);

        $res->assertStatus(200);
        $fresh = $woUser->fresh();
        $this->assertSame(['Outdoor Garden', 'Intimate Wedding'], $fresh->wo_styles);
        $this->assertSame('100 - 300 pax', $fresh->wo_guest_scale);
        $this->assertSame(['Full Planning & Konsep', 'On-The-Day Crew'], $fresh->wo_service_types);
        $this->assertSame(['Jakarta', 'Bali'], $fresh->wo_service_areas);

        $getRes = $this->actingAsApi($woUser)->getJson('/api/wo/atelier-profile');
        $getRes->assertStatus(200);
        $this->assertSame('100 - 300 pax', $getRes->json('data.atelier_profile.wo_guest_scale'));
    }

    public function test_creator_service_persists_structured_wo_package_specs(): void
    {
        $woUser = User::factory()->create([
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::WEDDING_ORGANIZER->value,
            'is_creator_approved' => true,
        ]);

        $res = $this->actingAsApi($woUser)->postJson('/api/creator-services', [
            'title' => 'Paket Intimate Garden Wedding 300 Pax',
            'description' => 'Full planning, 8 crew WO on-the-day, MUA & dekorasi.',
            'category' => 'creator_package',
            'package_type' => 'wo_paket',
            'price' => 65000000,
            'thumbnail_url' => 'https://cdn.kreavana.com/thumbs/wo-garden.jpg',
            'package_specs' => json_encode([
                'guest_capacity' => 300,
                'wo_crew_count' => 8,
                'wo_service_scope' => 'Full Planning & Konsep',
                'includes_mua' => true,
                'includes_decor' => true,
                'includes_documentation' => true,
                'includes_catering' => false,
                'includes_mc_talent' => true,
            ]),
        ]);

        $res->assertStatus(201);
        $service = CreatorService::find($res->json('data.id'));
        $this->assertNotNull($service);
        $this->assertSame(300, $service->package_specs['guest_capacity']);
        $this->assertSame(8, $service->package_specs['wo_crew_count']);
        $this->assertSame('Full Planning & Konsep', $service->package_specs['wo_service_scope']);
        $this->assertTrue($service->package_specs['includes_mua']);
        $this->assertTrue($service->package_specs['includes_decor']);
        $this->assertTrue($service->package_specs['includes_documentation']);
        $this->assertFalse($service->package_specs['includes_catering']);
        $this->assertTrue($service->package_specs['includes_mc_talent']);
    }
}
