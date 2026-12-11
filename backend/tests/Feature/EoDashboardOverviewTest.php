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
use App\Models\User;
use App\Models\UserAddress;
use App\Models\UserFollow;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;
use Tymon\JWTAuth\Facades\JWTAuth;

class EoDashboardOverviewTest extends TestCase
{
    use RefreshDatabase;

    private function authHeadersFor(User $user): array
    {
        $token = JWTAuth::fromUser($user);

        return [
            'Authorization' => "Bearer {$token}",
        ];
    }

    public function test_eo_summary_returns_zero_metrics_when_database_empty(): void
    {
        $eoUser = User::factory()->create([
            'name' => 'EO Kosong',
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::EVENT_ORGANIZER->value,
            'is_creator_approved' => true,
        ]);

        $response = $this->withHeaders($this->authHeadersFor($eoUser))
            ->getJson('/api/client-dashboard/overview?role_type=creator');

        $response->assertStatus(200);
        $summary = $response->json('data.summary');

        $this->assertSame(0, $summary['total_events']);
        $this->assertSame(0, $summary['active_events']);
        $this->assertSame(0, $summary['vendor_partners_count']);
        $this->assertSame(0, $summary['managed_budget_raw']);
        $this->assertSame('Rp 0', $summary['managed_budget']);
    }

    public function test_eo_summary_aggregates_real_database_events_partners_and_budget(): void
    {
        $eoUser = User::factory()->create([
            'name' => 'Kreavana Events',
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::EVENT_ORGANIZER->value,
            'is_creator_approved' => true,
        ]);

        $vendorPhotographer = User::factory()->create([
            'name' => 'Lensa Pro Studio',
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::PHOTOGRAPHER->value,
            'is_creator_approved' => true,
        ]);

        $vendorMc = User::factory()->create([
            'name' => 'MC Jakarta',
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::MC->value,
            'is_creator_approved' => true,
        ]);

        $followedVendor = User::factory()->create([
            'name' => 'Vendor Sound System',
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::VENDOR->value,
            'is_creator_approved' => true,
        ]);

        // 2 opportunities posted by EO (1 open, 1 closed)
        $openOpp = Opportunity::factory()->open()->forUser($eoUser->id)->create([
            'sub_role_slug' => 'event_organizer',
        ]);
        Opportunity::factory()->closed()->forUser($eoUser->id)->create([
            'sub_role_slug' => 'event_organizer',
        ]);

        // Approved applicant on EO opportunity
        OpportunityApplication::create([
            'opportunity_id' => $openOpp->id,
            'creator_id' => $vendorPhotographer->id,
            'sub_role_slug' => 'photographer',
            'pitch_message' => 'Siap dokumentasi.',
            'bid_price' => 5000000,
            'status' => 'approved',
        ]);

        // Standalone active contract with MC + cancelled contract ignored in active & budget
        JobContract::create([
            'client_id' => $eoUser->id,
            'creator_id' => $vendorMc->id,
            'title' => 'MC Konferensi',
            'agreed_price' => 12500000,
            'escrow_amount' => 12500000,
            'contract_status' => ContractStatus::Active,
            'work_status' => WorkStatus::InProgress,
        ]);

        JobContract::create([
            'client_id' => $eoUser->id,
            'creator_id' => $vendorPhotographer->id,
            'title' => 'Dibatalkan',
            'agreed_price' => 99999999,
            'contract_status' => ContractStatus::Cancelled,
            'work_status' => WorkStatus::Pending,
        ]);

        // Followed partner vendor
        UserFollow::create([
            'follower_id' => $eoUser->id,
            'following_id' => $followedVendor->id,
            'created_at' => now(),
        ]);

        $response = $this->withHeaders($this->authHeadersFor($eoUser))
            ->getJson('/api/client-dashboard/overview?role_type=creator');

        $response->assertStatus(200);
        $summary = $response->json('data.summary');

        // 2 opps + 2 standalone contracts (since both contracts have null opportunity_id)
        $this->assertSame(4, $summary['total_events']);
        // 1 open opp + 1 active non-cancelled contract
        $this->assertSame(2, $summary['active_events']);
        // 3 unique partners: photographer, mc, followed sound vendor
        $this->assertSame(3, $summary['vendor_partners_count']);
        // Only active/non-cancelled contract budget counts
        $this->assertSame(12500000, $summary['managed_budget_raw']);
        $this->assertSame('Rp 12.500.000', $summary['managed_budget']);
    }

    public function test_recommendations_endpoint_supports_eo_categories_region_and_enriched_fields(): void
    {
        $photoCreator = User::factory()->create([
            'name' => 'Studio Lensa Nusantara',
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::PHOTOGRAPHER->value,
            'is_creator_approved' => true,
        ]);
        CreatorService::create([
            'creator_id' => $photoCreator->id,
            'title' => 'Paket Foto Corporate Summit',
            'description' => 'Dokumentasi event korporat',
            'category' => 'Corporate',
            'price' => 3500000,
            'status' => 'active',
        ]);
        UserAddress::create([
            'user_id' => $photoCreator->id,
            'label' => 'Studio',
            'recipient_name' => $photoCreator->name,
            'phone' => '081200000001',
            'address' => 'Jl. Sudirman',
            'city' => 'Jakarta Selatan',
            'province' => 'DKI Jakarta',
            'postal_code' => '12190',
            'is_default' => true,
        ]);

        $schoolCreator = User::factory()->create([
            'name' => 'SMK Multimedia Vokasi',
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::INSTITUTION->value,
            'is_creator_approved' => true,
        ]);
        CreatorService::create([
            'creator_id' => $schoolCreator->id,
            'title' => 'Tim Produksi Event Sekolah',
            'description' => 'Produksi event edukasi',
            'category' => 'Pendidikan',
            'price' => 2000000,
            'status' => 'active',
        ]);

        // Filter by region substring 'Jakarta' matches 'Jakarta Selatan'
        $respRegion = $this->getJson('/api/creators/recommendations?region=Jakarta');
        $respRegion->assertStatus(200);
        $dataRegion = $respRegion->json('data');
        $this->assertCount(1, $dataRegion);
        $this->assertSame('Studio Lensa Nusantara', $dataRegion[0]['name']);
        $this->assertSame('Jakarta Selatan', $dataRegion[0]['location']);
        $this->assertSame('Rp 3.500.000', $dataRegion[0]['starting_price']);
        $this->assertTrue($dataRegion[0]['is_verified']);

        // Alias 'school' matches 'institution'
        $respSchool = $this->getJson('/api/creators/recommendations?sub_role=school');
        $respSchool->assertStatus(200);
        $this->assertCount(1, $respSchool->json('data'));
        $this->assertSame('SMK Multimedia Vokasi', $respSchool->json('data.0.name'));

        // Alias 'corporate' matches service category 'Corporate'
        $respCorp = $this->getJson('/api/creators/recommendations?sub_role=corporate');
        $respCorp->assertStatus(200);
        $this->assertCount(1, $respCorp->json('data'));
        $this->assertSame('Studio Lensa Nusantara', $respCorp->json('data.0.name'));
    }
}
