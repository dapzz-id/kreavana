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

class EoCommandCenterTest extends TestCase
{
    use RefreshDatabase;

    public function test_eo_dashboard_overview_returns_real_command_center_workspace_countdown_crew_and_escrow(): void
    {
        $eoUser = User::factory()->create([
            'name' => 'Nusantara Live EO',
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::EVENT_ORGANIZER->value,
            'is_creator_approved' => true,
            'eo_event_types' => ['Corporate Summit', 'Festival Musik'],
            'eo_audience_scale' => '500 - 2.000 pax',
            'eo_service_areas' => ['Jabodetabek', 'Bandung'],
        ]);

        $vendor1 = User::factory()->create([
            'name' => 'Stage Sound Pro',
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::VENDOR->value,
            'is_creator_approved' => true,
        ]);

        $vendor2 = User::factory()->create([
            'name' => 'Lensa Dokumentasi',
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::PHOTOGRAPHER->value,
            'is_creator_approved' => true,
        ]);

        $vendor3 = User::factory()->create([
            'name' => 'MC Profesional ID',
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::MC->value,
            'is_creator_approved' => true,
        ]);

        $eventDate = now()->startOfDay()->addDays(5);
        $opp = Opportunity::factory()->open()->forUser($eoUser->id)->create([
            'title' => 'Indonesia Tech Summit 2026',
            'sub_role_slug' => 'event_organizer',
            'location' => 'Jakarta Selatan',
            'event_date' => $eventDate,
            'budget_range' => 'Rp 50.000.000 - Rp 80.000.000',
        ]);

        // 4 total crew slots across 2 requirements
        OpportunityRequirement::create([
            'opportunity_id' => $opp->id,
            'sub_role_slug' => 'vendor',
            'quantity' => 2,
        ]);
        OpportunityRequirement::create([
            'opportunity_id' => $opp->id,
            'sub_role_slug' => 'photographer',
            'quantity' => 2,
        ]);

        // 2 approved crew slots + 1 pending proposal
        OpportunityApplication::create([
            'opportunity_id' => $opp->id,
            'creator_id' => $vendor1->id,
            'sub_role_slug' => 'vendor',
            'pitch_message' => 'Siap supply line array dan lighting panggung.',
            'bid_price' => 15000000,
            'status' => 'approved',
        ]);
        OpportunityApplication::create([
            'opportunity_id' => $opp->id,
            'creator_id' => $vendor2->id,
            'sub_role_slug' => 'photographer',
            'pitch_message' => 'Tim dokumentasi 3 orang siap liputan full day.',
            'bid_price' => 8000000,
            'status' => 'approved',
        ]);
        OpportunityApplication::create([
            'opportunity_id' => $opp->id,
            'creator_id' => $vendor3->id,
            'sub_role_slug' => 'mc',
            'pitch_message' => 'Siap memandu sesi main stage.',
            'bid_price' => 6000000,
            'status' => 'pending',
        ]);

        // 1 escrow-held running contract + 1 released completed contract
        JobContract::create([
            'client_id' => $eoUser->id,
            'creator_id' => $vendor1->id,
            'opportunity_id' => $opp->id,
            'title' => 'Produksi Panggung & Sound Summit',
            'agreed_price' => 15000000,
            'escrow_amount' => 15000000,
            'contract_status' => ContractStatus::Active,
            'work_status' => WorkStatus::InProgress,
            'payment_status' => 'escrow_held',
        ]);

        JobContract::create([
            'client_id' => $eoUser->id,
            'creator_id' => $vendor2->id,
            'title' => 'Dokumentasi Townhall Q1',
            'agreed_price' => 10000000,
            'escrow_amount' => 0,
            'contract_status' => ContractStatus::Active,
            'work_status' => WorkStatus::Completed,
            'payment_status' => 'released',
        ]);

        $res = $this->actingAsApi($eoUser)
            ->getJson('/api/client-dashboard/overview?role_type=creator');

        $res->assertStatus(200);

        $ws = $res->json('data.eo_workspace');
        $this->assertNotNull($ws);

        // Countdown & crew readiness
        $this->assertCount(1, $ws['event_command_list']);
        $cmd = $ws['event_command_list'][0];
        $this->assertSame('Indonesia Tech Summit 2026', $cmd['title']);
        $this->assertSame(5, $cmd['days_remaining']);
        $this->assertSame('H-5', $cmd['countdown_label']);
        $this->assertSame(2, $cmd['crew_filled']);
        $this->assertSame(4, $cmd['crew_total']);
        $this->assertSame(1, $cmd['pending_applicants']);

        // Pending proposals
        $this->assertCount(1, $ws['pending_proposals']);
        $this->assertSame('MC Profesional ID', $ws['pending_proposals'][0]['creator_name']);

        // Escrow & disbursed cashflow
        $this->assertEquals(15000000, $ws['summary']['escrow_held_amount']);
        $this->assertEquals(10000000, $ws['summary']['disbursed_amount']);
        $this->assertSame('Rp 15.000.000', $ws['summary']['escrow_held_formatted']);
        $this->assertSame('Rp 10.000.000', $ws['summary']['disbursed_formatted']);
        $this->assertSame(5, $ws['summary']['next_event_countdown_days']);
        $this->assertSame(1, $ws['summary']['pending_proposals_count']);

        // Agency profile
        $this->assertSame(['Corporate Summit', 'Festival Musik'], $ws['agency_profile']['eo_event_types']);
        $this->assertSame('500 - 2.000 pax', $ws['agency_profile']['eo_audience_scale']);
        $this->assertSame(['Jabodetabek', 'Bandung'], $ws['agency_profile']['eo_service_areas']);
    }

    public function test_eo_agency_profile_endpoint_enforces_rbac_and_persists_deduplicated_data(): void
    {
        $nonEo = User::factory()->create([
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::PHOTOGRAPHER->value,
            'is_creator_approved' => true,
        ]);

        $this->actingAsApi($nonEo)->getJson('/api/eo/agency-profile')->assertStatus(403);
        $this->actingAsApi($nonEo)->putJson('/api/eo/agency-profile', [
            'eo_event_types' => ['Konser'],
        ])->assertStatus(403);

        $eoUser = User::factory()->create([
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::EVENT_ORGANIZER->value,
            'is_creator_approved' => true,
        ]);

        // Over max limit (max:12) should fail validation (422)
        $this->actingAsApi($eoUser)->putJson('/api/eo/agency-profile', [
            'eo_event_types' => array_map(fn ($i) => "Event $i", range(1, 13)),
        ])->assertStatus(422);

        $res = $this->actingAsApi($eoUser)->putJson('/api/eo/agency-profile', [
            'eo_event_types' => ['Corporate & Seminar', 'Festival & Konser', 'Corporate & Seminar'],
            'eo_audience_scale' => '200 - 500 pax',
            'eo_service_areas' => ['Jakarta', 'Surabaya', 'Jakarta'],
        ]);

        $res->assertStatus(200);
        $fresh = $eoUser->fresh();
        $this->assertSame(['Corporate & Seminar', 'Festival & Konser'], $fresh->eo_event_types);
        $this->assertSame('200 - 500 pax', $fresh->eo_audience_scale);
        $this->assertSame(['Jakarta', 'Surabaya'], $fresh->eo_service_areas);

        // GET endpoint returns persisted workspace + agency profile
        $getRes = $this->actingAsApi($eoUser)->getJson('/api/eo/agency-profile');
        $getRes->assertStatus(200);
        $this->assertSame('200 - 500 pax', $getRes->json('data.agency_profile.eo_audience_scale'));
    }

    public function test_creator_service_persists_structured_eo_package_specs(): void
    {
        $eoUser = User::factory()->create([
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::EVENT_ORGANIZER->value,
            'is_creator_approved' => true,
        ]);

        $res = $this->actingAsApi($eoUser)->postJson('/api/creator-services', [
            'title' => 'Paket Full Production Corporate Gathering',
            'description' => 'Konsep acara, stage management, dan tim LO lengkap.',
            'category' => 'creator_package',
            'package_type' => 'eo_paket',
            'price' => 45000000,
            'thumbnail_url' => 'https://cdn.kreavana.com/thumbs/eo-gathering.jpg',
            'package_specs' => json_encode([
                'guest_capacity' => 500,
                'crew_count' => 15,
                'event_duration_hours' => 8,
                'includes_venue' => false,
                'includes_sound_lighting' => true,
                'includes_mc_talent' => true,
            ]),
        ]);

        $res->assertStatus(201);
        $service = CreatorService::find($res->json('data.id'));
        $this->assertNotNull($service);
        $this->assertSame(500, $service->package_specs['guest_capacity']);
        $this->assertSame(15, $service->package_specs['crew_count']);
        $this->assertSame(8, $service->package_specs['event_duration_hours']);
        $this->assertFalse($service->package_specs['includes_venue']);
        $this->assertTrue($service->package_specs['includes_sound_lighting']);
        $this->assertTrue($service->package_specs['includes_mc_talent']);
    }
}
