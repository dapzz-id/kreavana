<?php

namespace Tests\Feature;

use App\Enums\CreatorSubRole;
use App\Enums\RoleType;
use App\Models\InstitutionSubAccount;
use App\Models\JobContract;
use App\Models\MarketplaceItem;
use App\Models\MarketplaceReview;
use App\Models\Opportunity;
use App\Models\OpportunityReview;
use App\Models\ReferralLog;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Queue;
use Tests\TestCase;

class ReferralAndInstitutionAffiliationTest extends TestCase
{
    use RefreshDatabase;

    private function mockUsersApiRegistration(string $email, string $username, string $name): void
    {
        config([
            'services.users_api.url' => 'http://users-api.test',
            'services.users_api.client_id' => 'kreavana_app',
            'services.users_api.client_secret' => 'test-secret-key',
        ]);

        Http::fake([
            'http://users-api.test/*' => Http::response([
                'status' => true,
                'message' => 'Registered',
                'data' => [
                    'user' => [
                        'username' => $username,
                        'email' => $email,
                        'full_name' => $name,
                        'is_email_verified' => false,
                    ],
                ],
            ], 201),
        ]);
    }

    public function test_register_with_optional_referral_and_institution_code_records_referral_and_links_member(): void
    {
        Queue::fake();

        $referrer = User::factory()->create([
            'name' => 'Raka Senior',
            'username' => 'raka_senior',
            'email' => 'raka@example.com',
            'role' => RoleType::User,
        ]);
        $referrerCode = $referrer->ensureReferralCode();

        $uiCampus = User::factory()->create([
            'name' => 'Universitas Indonesia',
            'username' => 'ui_institution',
            'email' => 'institution@ui.ac.id',
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::INSTITUTION->value,
            'is_creator_approved' => true,
        ]);
        $uiCode = $uiCampus->ensureInstitutionCode();

        $this->assertNotEmpty($referrerCode);
        $this->assertNotEmpty($uiCode);

        $this->mockUsersApiRegistration('budi.mhs@ui.ac.id', 'budi_mhs', 'Budi Mahasiswa');

        $response = $this->postJson('/api/auth/register', [
            'name' => 'Budi Mahasiswa',
            'username' => 'budi_mhs',
            'email' => 'budi.mhs@ui.ac.id',
            'password' => 'StrongPass123!',
            'referral_code' => strtolower($referrerCode),
            'institution_code' => strtolower($uiCode),
        ]);

        $response->assertStatus(201)
            ->assertJsonPath('status', true)
            ->assertJsonPath('data.affiliated_institution_id', $uiCampus->id);

        $newUser = User::where('email', 'budi.mhs@ui.ac.id')->firstOrFail();

        // Remains regular user/client role, linked to institution and referrer
        $this->assertEquals(RoleType::User, $newUser->role);
        $this->assertEquals($referrer->id, $newUser->referred_by_user_id);
        $this->assertEquals($uiCampus->id, $newUser->affiliated_institution_id);
        $this->assertNotEmpty($newUser->referral_code);

        // ReferralLog recorded for admin audit
        $this->assertDatabaseHas('referral_logs', [
            'referrer_id' => $referrer->id,
            'referred_user_id' => $newUser->id,
            'referral_code_used' => $referrerCode,
            'status' => 'recorded',
        ]);
    }

    public function test_register_rejects_invalid_referral_or_institution_code(): void
    {
        Queue::fake();
        $this->mockUsersApiRegistration('invalid.test@example.com', 'invalid_test', 'Invalid Test');

        $badRef = $this->postJson('/api/auth/register', [
            'name' => 'Invalid Ref',
            'username' => 'invalid_ref_user',
            'email' => 'invalid.ref@example.com',
            'password' => 'StrongPass123!',
            'referral_code' => 'KRV-NOTFOUND',
        ]);
        $badRef->assertStatus(422)->assertJsonValidationErrors(['referral_code']);

        $badInst = $this->postJson('/api/auth/register', [
            'name' => 'Invalid Inst',
            'username' => 'invalid_inst_user',
            'email' => 'invalid.inst@example.com',
            'password' => 'StrongPass123!',
            'institution_code' => 'INST-NOTFOUND',
        ]);
        $badInst->assertStatus(422)->assertJsonValidationErrors(['institution_code']);
    }

    public function test_institution_and_agency_accumulate_member_ratings_and_rank_top_members(): void
    {
        // 1. Institution (Universitas Indonesia)
        $ui = User::factory()->create([
            'name' => 'Universitas Indonesia',
            'username' => 'ui_institution',
            'email' => 'institution@ui.ac.id',
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::INSTITUTION->value,
            'is_creator_approved' => true,
        ]);

        // 2. Government Agency (Instansi)
        $kominfo = User::factory()->create([
            'name' => 'Dinas Kominfo Daerah',
            'username' => 'instansi_kominfo',
            'email' => 'instansi@kominfo.go.id',
            'role' => RoleType::User,
            'sub_role' => 'government',
        ]);
        $this->assertTrue($kominfo->isGovernment());
        $this->assertTrue($kominfo->isOrganizationAccount());
        $this->assertNotEmpty($kominfo->ensureInstitutionCode());

        // Client giving reviews
        $client = User::factory()->create(['role' => RoleType::User]);
        $opp = Opportunity::create([
            'title' => 'Produksi Video Profil Kampus',
            'description' => 'Proyek dokumentasi',
            'posted_by' => $client->id,
            'sub_role_slug' => 'videografer',
            'status' => 'open',
        ]);
        $opp2 = Opportunity::create([
            'title' => 'Liputan Wisuda Universitas',
            'description' => 'Proyek fotografi',
            'posted_by' => $client->id,
            'sub_role_slug' => 'fotografer',
            'status' => 'open',
        ]);

        // Two students linked to UI
        $topStudent = User::factory()->create([
            'name' => 'Alya Terbaik',
            'username' => 'alya_top',
            'role' => RoleType::Creator,
            'sub_role' => 'fotografer',
            'is_creator_approved' => true,
            'affiliated_institution_id' => $ui->id,
            'affiliated_at' => now(),
        ]);

        $secondStudent = User::factory()->create([
            'name' => 'Dimas Berkembang',
            'username' => 'dimas_dev',
            'role' => RoleType::Creator,
            'sub_role' => 'editor',
            'is_creator_approved' => true,
            'affiliated_institution_id' => $ui->id,
            'affiliated_at' => now(),
        ]);

        // Alya gets 2 five-star opportunity reviews + 1 five-star marketplace review (avg 5.0, 3 reviews)
        OpportunityReview::create([
            'opportunity_id' => $opp->id,
            'reviewer_id' => $client->id,
            'creator_id' => $topStudent->id,
            'rating' => 5.0,
            'comment' => 'Luar biasa!',
            'is_revealed' => true,
        ]);
        OpportunityReview::create([
            'opportunity_id' => $opp2->id,
            'reviewer_id' => $client->id,
            'creator_id' => $topStudent->id,
            'rating' => 5.0,
            'comment' => 'Sangat profesional!',
            'is_revealed' => true,
        ]);

        $marketItem = MarketplaceItem::create([
            'user_id' => $topStudent->id,
            'title' => 'Preset Warna Sinematik',
            'description' => 'Preset LUT profesional',
            'category' => 'preset',
            'price' => 150000,
            'status' => 'published',
        ]);
        MarketplaceReview::create([
            'marketplace_item_id' => $marketItem->id,
            'user_id' => $client->id,
            'rating' => 5,
            'comment' => 'Keren banget!',
        ]);

        // Dimas gets 1 four-star opportunity review (avg 4.0, 1 review)
        OpportunityReview::create([
            'opportunity_id' => $opp->id,
            'reviewer_id' => $client->id,
            'creator_id' => $secondStudent->id,
            'rating' => 4.0,
            'comment' => 'Bagus dan rapi.',
            'is_revealed' => true,
        ]);

        // Expected overall UI average: (5 + 5 + 5 + 4) / 4 = 4.75
        $res = $this->getJson("/api/institutions/{$ui->id}/reputation");
        $res->assertStatus(200)
            ->assertJsonPath('status', true)
            ->assertJsonPath('data.total_members', 2)
            ->assertJsonPath('data.rated_members_count', 2)
            ->assertJsonPath('data.total_reviews', 4)
            ->assertJsonPath('data.average_rating', 4.75)
            ->assertJsonPath('data.rating_distribution.5', 3)
            ->assertJsonPath('data.rating_distribution.4', 1)
            ->assertJsonPath('data.top_members.0.id', $topStudent->id)
            ->assertJsonPath('data.top_members.0.rank', 1)
            ->assertJsonPath('data.top_members.1.id', $secondStudent->id)
            ->assertJsonPath('data.top_members.1.rank', 2);

        // Agency (Instansi) member rating aggregation also works
        $agencyMember = User::factory()->create([
            'name' => 'Rina Instansi',
            'role' => RoleType::Creator,
            'is_creator_approved' => true,
            'affiliated_institution_id' => $kominfo->id,
            'affiliated_at' => now(),
        ]);
        OpportunityReview::create([
            'opportunity_id' => $opp->id,
            'reviewer_id' => $client->id,
            'creator_id' => $agencyMember->id,
            'rating' => 4.5,
            'comment' => 'Sangat membantu instansi.',
            'is_revealed' => true,
        ]);

        $agencyRes = $this->getJson("/api/institutions/{$kominfo->id}/reputation");
        $agencyRes->assertStatus(200)
            ->assertJsonPath('data.organization_type', 'government')
            ->assertJsonPath('data.total_members', 1)
            ->assertJsonPath('data.total_reviews', 1)
            ->assertJsonPath('data.average_rating', 4.5)
            ->assertJsonPath('data.top_members.0.id', $agencyMember->id);
    }

    public function test_admin_referrals_endpoint_enforces_strict_rbac_and_returns_paginated_logs(): void
    {
        $admin = User::factory()->create(['role' => RoleType::Admin]);
        $regularUser = User::factory()->create(['role' => RoleType::User]);
        $referred = User::factory()->create(['role' => RoleType::User]);

        $refCode = $regularUser->ensureReferralCode();
        ReferralLog::create([
            'referrer_id' => $regularUser->id,
            'referred_user_id' => $referred->id,
            'referral_code_used' => $refCode,
            'status' => 'recorded',
        ]);

        // Guest rejected (401)
        $this->getJson('/api/admin/referrals')->assertStatus(401);

        // Non-admin rejected (403)
        $userToken = auth('api')->login($regularUser);
        $this->withHeader('Authorization', 'Bearer ' . $userToken)
            ->getJson('/api/admin/referrals')
            ->assertStatus(403);

        // Admin allowed (200) with real database records
        $adminToken = auth('api')->login($admin);
        $res = $this->withHeader('Authorization', 'Bearer ' . $adminToken)
            ->getJson('/api/admin/referrals');

        $res->assertStatus(200)
            ->assertJsonPath('status', true)
            ->assertJsonPath('data.summary.total_referrals', 1)
            ->assertJsonPath('data.summary.unique_referrers', 1)
            ->assertJsonPath('data.items.0.referral_code_used', $refCode)
            ->assertJsonPath('data.items.0.referrer.id', $regularUser->id)
            ->assertJsonPath('data.items.0.referred_user.id', $referred->id);
    }

    public function test_institution_code_lookup_returns_only_public_organization_info(): void
    {
        $ui = User::factory()->create([
            'name' => 'Universitas Indonesia',
            'username' => 'ui_official',
            'email' => 'institution@ui.ac.id',
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::INSTITUTION->value,
        ]);
        $code = $ui->ensureInstitutionCode();

        $res = $this->getJson('/api/auth/institution-code/lookup?code=' . urlencode($code));
        $res->assertStatus(200)
            ->assertJsonPath('status', true)
            ->assertJsonPath('data.name', 'Universitas Indonesia')
            ->assertJsonMissing(['email' => 'institution@ui.ac.id']);

        $this->getJson('/api/auth/institution-code/lookup?code=INVALID999')
            ->assertStatus(404);
    }

    public function test_corporate_gets_corp_code_aggregates_member_reviews_and_allows_user_link_unlink(): void
    {
        $corp = User::factory()->create([
            'name' => 'PT Kreavana Nusantara',
            'username' => 'pt_kreavana',
            'email' => 'corporate@kreavana.test',
            'role' => RoleType::User,
            'sub_role' => 'corporate',
        ]);

        $code = $corp->ensureInstitutionCode();
        $this->assertNotNull($code);
        $this->assertStringStartsWith('CORP-', $code);

        $this->getJson('/api/auth/institution-code/lookup?code=' . urlencode($code))
            ->assertStatus(200)
            ->assertJsonPath('data.organization_type', 'corporate')
            ->assertJsonPath('data.institution_code', $code);

        $employee = User::factory()->create([
            'role' => RoleType::Creator,
            'is_creator_approved' => true,
        ]);
        $client = User::factory()->create(['role' => RoleType::User]);

        $empToken = auth('api')->login($employee);
        $this->withHeader('Authorization', 'Bearer ' . $empToken)
            ->postJson('/api/profile/affiliation/link', ['institution_code' => $code])
            ->assertStatus(200)
            ->assertJsonPath('data.affiliated_institution.id', $corp->id)
            ->assertJsonPath('data.affiliation_unlink_policy.can_unlink', true)
            ->assertJsonPath('data.affiliation_unlink_policy.is_sub_account', false);

        $opp = Opportunity::create([
            'posted_by' => $client->id,
            'title' => 'Kampanye Produk Corporate',
            'description' => 'Produksi video profil corporate',
            'sub_role_slug' => 'videografer',
            'budget_range' => 'Rp 5.000.000',
            'status' => 'open',
        ]);
        $contract = JobContract::create([
            'opportunity_id' => $opp->id,
            'client_id' => $client->id,
            'creator_id' => $employee->id,
            'title' => 'Kontrak Corporate',
            'agreed_budget' => 5000000,
            'contract_status' => 'completed',
        ]);
        OpportunityReview::create([
            'opportunity_id' => $opp->id,
            'contract_id' => $contract->id,
            'reviewer_id' => $client->id,
            'creator_id' => $employee->id,
            'rating' => 5,
            'comment' => 'Hasil kerja sangat memuaskan',
            'is_hidden' => false,
        ]);

        // Review karyawan langsung terakumulasi ke reputasi corporate
        $this->getJson('/api/institutions/' . $corp->id . '/reputation')
            ->assertStatus(200)
            ->assertJsonPath('data.organization_type', 'corporate')
            ->assertJsonPath('data.total_members', 1)
            ->assertJsonPath('data.total_reviews', 1)
            ->assertJsonPath('data.average_rating', 5);

        // Karyawan resign -> self-unlink berhasil & tidak lagi terhitung di corporate
        $this->withHeader('Authorization', 'Bearer ' . $empToken)
            ->postJson('/api/profile/affiliation/unlink')
            ->assertStatus(200)
            ->assertJsonPath('data.affiliated_institution_id', null);

        $this->getJson('/api/institutions/' . $corp->id . '/reputation')
            ->assertStatus(200)
            ->assertJsonPath('data.total_members', 0)
            ->assertJsonPath('data.total_reviews', 0);
    }

    public function test_corporate_created_sub_account_unlink_depends_on_organization_policy(): void
    {
        $corp = User::factory()->create([
            'name' => 'PT Ketat Mandiri',
            'username' => 'pt_ketat',
            'email' => 'corporate@ketat.test',
            'role' => RoleType::User,
            'sub_role' => 'corporate',
            'allow_member_unlink' => false,
        ]);
        $corpToken = auth('api')->login($corp);

        $subUser = User::factory()->create([
            'role' => RoleType::User,
            'sub_role' => 'institution',
            'affiliated_institution_id' => $corp->id,
            'affiliated_at' => now(),
        ]);

        InstitutionSubAccount::create([
            'user_id' => $subUser->id,
            'institution_id' => $corp->id,
            'password_hash' => bcrypt('SecretPass123!'),
            'is_active' => true,
        ]);

        $subToken = auth('api')->login($subUser);

        // 1. Kebijakan corporate allow_member_unlink = false -> sub-account ditolak 403 saat self-unlink
        $this->withHeader('Authorization', 'Bearer ' . $subToken)
            ->postJson('/api/profile/affiliation/unlink')
            ->assertStatus(403)
            ->assertJsonPath('data.affiliation_unlink_policy.is_sub_account', true)
            ->assertJsonPath('data.affiliation_unlink_policy.can_unlink', false);

        // 2. Corporate memberi izin khusus per anggota (allow_self_unlink = true) -> sub-account boleh unlink
        $this->withHeader('Authorization', 'Bearer ' . $corpToken)
            ->patchJson('/api/institutions/affiliates/' . $subUser->id . '/unlink-policy', [
                'allow_self_unlink' => true,
            ])
            ->assertStatus(200)
            ->assertJsonPath('data.allow_self_unlink', true);

        $this->withHeader('Authorization', 'Bearer ' . $subToken)
            ->postJson('/api/profile/affiliation/unlink')
            ->assertStatus(200)
            ->assertJsonPath('data.affiliated_institution_id', null);

        $this->assertDatabaseHas('institution_sub_accounts', [
            'user_id' => $subUser->id,
            'is_active' => false,
        ]);
    }

    public function test_organization_affiliates_management_and_idor_protection(): void
    {
        $corpA = User::factory()->create([
            'name' => 'PT Alpha',
            'role' => RoleType::User,
            'sub_role' => 'corporate',
            'allow_member_unlink' => false,
        ]);
        $corpB = User::factory()->create([
            'name' => 'PT Beta',
            'role' => RoleType::User,
            'sub_role' => 'corporate',
        ]);
        $memberA = User::factory()->create([
            'role' => RoleType::User,
            'affiliated_institution_id' => $corpA->id,
            'affiliated_at' => now(),
        ]);

        $tokenA = auth('api')->login($corpA);
        auth('api')->forgetUser();

        // List paginated affiliates milik Corp A
        $this->withHeader('Authorization', 'Bearer ' . $tokenA)
            ->getJson('/api/institutions/affiliates')
            ->assertStatus(200)
            ->assertJsonPath('data.pagination.total', 1)
            ->assertJsonPath('data.items.0.id', $memberA->id);

        // IDOR check: Corp B tidak boleh melepas anggota milik Corp A
        $tokenB = auth('api')->login($corpB);
        auth('api')->forgetUser();
        $this->withHeader('Authorization', 'Bearer ' . $tokenB)
            ->deleteJson('/api/institutions/affiliates/' . $memberA->id)
            ->assertStatus(404);

        // Corp A dapat mengubah kebijakan globalnya & melepas anggota yang resign
        auth('api')->forgetUser();
        $this->withHeader('Authorization', 'Bearer ' . $tokenA)
            ->putJson('/api/institutions/affiliation-policy', ['allow_member_unlink' => true])
            ->assertStatus(200)
            ->assertJsonPath('data.allow_member_unlink', true);

        $this->withHeader('Authorization', 'Bearer ' . $tokenA)
            ->deleteJson('/api/institutions/affiliates/' . $memberA->id)
            ->assertStatus(200);

        $this->assertNull($memberA->fresh()->affiliated_institution_id);
    }
}
