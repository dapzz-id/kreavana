<?php

namespace Tests\Feature;

use App\Enums\RoleType;
use App\Models\CreatorApplication;
use App\Models\CreatorPerformanceEvent;
use App\Models\CreatorService;
use App\Models\InstitutionSubAccount;
use App\Models\JobContract;
use App\Models\Opportunity;
use App\Models\OpportunityApplication;
use App\Models\OpportunityReview;
use App\Models\PortfolioItem;
use App\Models\User;
use App\Services\IdentityBlacklistService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class SchoolDemoImprovementsTest extends TestCase
{
    use RefreshDatabase;

    private function createActiveService(User $creator): void
    {
        CreatorService::create([
            'creator_id' => $creator->id,
            'title' => 'Jasa Event ' . $creator->name,
            'description' => 'Layanan profesional',
            'price' => 500000,
            'category' => 'photography',
            'status' => 'active',
        ]);
    }

    /** #1: Map locations hide expired events & command closes past opportunities */
    public function test_map_excludes_expired_events_and_command_closes_them(): void
    {
        $poster = User::factory()->create(['role' => RoleType::User, 'is_verified' => true]);

        $expiredOpp = Opportunity::factory()->create([
            'posted_by' => $poster->id,
            'title' => 'Event Kadaluarsa',
            'status' => 'open',
            'latitude' => -6.2,
            'longitude' => 106.8,
            'event_date' => now()->subDays(3)->toDateString(),
            'event_end_date' => now()->subDays(2)->toDateString(),
        ]);

        $activeOpp = Opportunity::factory()->create([
            'posted_by' => $poster->id,
            'title' => 'Event Aktif',
            'status' => 'open',
            'latitude' => -6.21,
            'longitude' => 106.81,
            'event_date' => now()->addDays(5)->toDateString(),
            'event_end_date' => now()->addDays(6)->toDateString(),
        ]);

        $res = $this->getJson('/api/opportunities/map');
        $res->assertStatus(200);
        $ids = collect($res->json('data'))->pluck('id')->all();

        $this->assertContains($activeOpp->id, $ids);
        $this->assertNotContains($expiredOpp->id, $ids);

        $this->artisan('opportunities:expire-past')->assertExitCode(0);
        $this->assertEquals('closed', $expiredOpp->fresh()->status);
        $this->assertEquals('open', $activeOpp->fresh()->status);
    }

    /** #2 & #11: Newbie with portfolio & unrated completed contracts rise in recommendations */
    public function test_newbie_portfolio_and_unrated_completed_contracts_raise_recommendation_rank(): void
    {
        $idleNewbie = User::factory()->create([
            'role' => RoleType::Creator,
            'is_creator_approved' => true,
            'is_verified' => false,
            'performance_boost' => 0.0,
        ]);
        $this->createActiveService($idleNewbie);

        $portfolioNewbie = User::factory()->create([
            'role' => RoleType::Creator,
            'is_creator_approved' => true,
            'is_verified' => true,
            'performance_boost' => 0.0,
        ]);
        $this->createActiveService($portfolioNewbie);
        PortfolioItem::create([
            'user_id' => $portfolioNewbie->id,
            'title' => 'Karya Perdana',
            'category' => 'photography',
            'media_url' => 'https://example.com/karya.jpg',
        ]);

        $unratedCompleter = User::factory()->create([
            'role' => RoleType::Creator,
            'is_creator_approved' => true,
            'is_verified' => true,
            'performance_boost' => 0.0,
        ]);
        $this->createActiveService($unratedCompleter);
        $client = User::factory()->create(['role' => RoleType::User]);
        $opp = Opportunity::factory()->create(['posted_by' => $client->id, 'status' => 'closed']);
        JobContract::create([
            'creator_id' => $unratedCompleter->id,
            'client_id' => $client->id,
            'opportunity_id' => $opp->id,
            'title' => 'Kontrak Tanpa Rating',
            'agreed_price' => 1500000,
            'work_status' => 'completed',
            'contract_status' => 'approved',
        ]);

        $res = $this->getJson('/api/creators/recommendations');
        $res->assertStatus(200);
        $ids = collect($res->json('data'))->pluck('id')->all();

        // unratedCompleter ranks above portfolioNewbie, who ranks above idleNewbie
        $this->assertLessThan(array_search($portfolioNewbie->id, $ids), array_search($unratedCompleter->id, $ids));
        $this->assertLessThan(array_search($idleNewbie->id, $ids), array_search($portfolioNewbie->id, $ids));

        // rising_only filter includes portfolioNewbie and excludes idleNewbie (0 portfolio)
        $risingRes = $this->getJson('/api/creators/recommendations?rising_only=1');
        $risingRes->assertStatus(200);
        $risingIds = collect($risingRes->json('data'))->pluck('id')->all();
        $this->assertContains($portfolioNewbie->id, $risingIds);
        $this->assertNotContains($idleNewbie->id, $risingIds);
    }

    /** #3: 2-Step Company Verification requires 2FA first, then NIB + Legal Doc + Admin review */
    public function test_company_two_step_verification_enforces_2fa_and_admin_review(): void
    {
        $company = User::factory()->create([
            'role' => RoleType::User,
            'sub_role' => 'corporate',
            'two_factor_enabled' => false,
            'email_verified_at' => now(),
        ]);

        // Step 2 blocked when Step 1 (2FA) is not active
        $failRes = $this->actingAsApi($company)->postJson('/api/verification/company/submit', [
            'nib_number' => '1234567890123',
            'company_legal_doc_url' => 'https://cdn.kreavana.com/docs/nib.pdf',
        ]);
        $failRes->assertStatus(422);

        // Enable 2FA (Step 1 complete) -> Step 2 succeeds
        $company->update(['two_factor_enabled' => true]);
        $okRes = $this->actingAsApi($company)->postJson('/api/verification/company/submit', [
            'nib_number' => '1234567890123',
            'company_npwp' => '123456789012345',
            'company_legal_doc_url' => 'https://cdn.kreavana.com/docs/nib.pdf',
        ]);
        $okRes->assertStatus(200);
        $this->assertEquals('pending', $company->fresh()->company_legal_status);

        // Admin approves Step 2
        $admin = User::factory()->create(['role' => RoleType::Admin]);
        $approveRes = $this->actingAsApi($admin)->postJson("/api/admin/verification/company/{$company->id}/review", [
            'decision' => 'approved',
        ]);
        $approveRes->assertStatus(200);
        $this->assertEquals('approved', $company->fresh()->company_legal_status);

        $statusRes = $this->actingAsApi($company->fresh())->getJson('/api/verification/company/status');
        $statusRes->assertStatus(200);
        $this->assertTrue($statusRes->json('data.is_fully_verified'));
    }

    /** #4: Inter-Institution collaboration & cross-applying */
    public function test_institution_can_apply_to_another_institution_and_create_collaboration(): void
    {
        $instA = User::factory()->create([
            'role' => RoleType::User,
            'sub_role' => 'institution',
            'is_verified' => true,
        ]);
        $instB = User::factory()->create([
            'role' => RoleType::User,
            'sub_role' => 'institution',
            'is_verified' => true,
        ]);

        $opp = Opportunity::factory()->create([
            'posted_by' => $instA->id,
            'status' => 'open',
            'sub_role_slug' => 'institution',
        ]);

        // Self-apply rejected
        $selfRes = $this->actingAsApi($instA)->postJson("/api/opportunities/{$opp->id}/applications", [
            'pitch_message' => 'Kolaborasi antar institusi sendiri tidak boleh dilakukan ya.',
            'sub_role_slug' => 'institution',
        ]);
        $selfRes->assertStatus(422);

        // Institution B applies to Institution A's opportunity -> succeeds
        $applyRes = $this->actingAsApi($instB)->postJson("/api/opportunities/{$opp->id}/applications", [
            'pitch_message' => 'SMK Kami ingin berkolaborasi dalam penyelenggaraan festival vokasi bersama.',
            'sub_role_slug' => 'institution',
        ]);
        $applyRes->assertSuccessful();

        // Institution B can also create a collaboration post
        $collabRes = $this->actingAsApi($instB)->postJson('/api/collaborations', [
            'project_title' => 'Festival Kreatif Antar SMK',
            'description' => 'Kolaborasi lintas sekolah untuk pameran karya digital siswa.',
            'project_location' => 'Bekasi',
        ]);
        $collabRes->assertSuccessful();
    }

    /** #5 & #6: Anti-self/team EO rating, Double-Blind reveal, and Review Dispute moderation */
    public function test_review_integrity_anti_team_double_blind_and_dispute_moderation(): void
    {
        $client = User::factory()->create(['role' => RoleType::User]);
        $eoA = User::factory()->create(['role' => RoleType::Creator, 'is_creator_approved' => true]);
        $eoB = User::factory()->create(['role' => RoleType::Creator, 'is_creator_approved' => true]);
        $subAccount = User::factory()->create(['role' => RoleType::Creator, 'is_creator_approved' => true]);

        InstitutionSubAccount::create([
            'institution_id' => $client->id,
            'user_id' => $subAccount->id,
            'password_hash' => bcrypt('Secret123!'),
            'is_active' => true,
        ]);

        $opp = Opportunity::factory()->create([
            'posted_by' => $client->id,
            'status' => 'closed',
        ]);

        OpportunityApplication::create([
            'opportunity_id' => $opp->id,
            'creator_id' => $eoA->id,
            'sub_role_slug' => 'event_organizer',
            'pitch_message' => 'Siap handle event.',
            'status' => 'approved',
        ]);
        OpportunityApplication::create([
            'opportunity_id' => $opp->id,
            'creator_id' => $eoB->id,
            'sub_role_slug' => 'event_organizer',
            'pitch_message' => 'Siap bantu tim EO.',
            'status' => 'approved',
        ]);
        OpportunityApplication::create([
            'opportunity_id' => $opp->id,
            'creator_id' => $subAccount->id,
            'sub_role_slug' => 'event_organizer',
            'pitch_message' => 'Sub akun internal.',
            'status' => 'approved',
        ]);

        // Self-rating blocked (422)
        $this->actingAsApi($client)->postJson("/api/opportunities/{$opp->id}/reviews", [
            'creator_id' => $client->id,
            'rating' => 5.0,
        ])->assertStatus(422);

        // Same-org / sub-account collusion blocked (403)
        $this->actingAsApi($client)->postJson("/api/opportunities/{$opp->id}/reviews", [
            'creator_id' => $subAccount->id,
            'rating' => 5.0,
        ])->assertStatus(403);

        // Fellow EO team member rating another EO creator blocked (403)
        $this->actingAsApi($eoA)->postJson("/api/opportunities/{$opp->id}/reviews", [
            'creator_id' => $eoB->id,
            'rating' => 5.0,
        ])->assertStatus(403);

        // Client rates EO A -> Double-Blind (is_revealed = false initially)
        $r1 = $this->actingAsApi($client)->postJson("/api/opportunities/{$opp->id}/reviews", [
            'creator_id' => $eoA->id,
            'rating' => 2.0,
            'comment' => 'EO terlambat datang.',
        ]);
        $r1->assertStatus(200);
        $reviewId1 = $r1->json('data.id');
        $this->assertFalse((bool) OpportunityReview::find($reviewId1)->is_revealed);

        // EO A rates Client back (revenge rating) -> both revealed immediately
        $r2 = $this->actingAsApi($eoA)->postJson("/api/opportunities/{$opp->id}/reviews", [
            'creator_id' => $client->id,
            'rating' => 1.0,
            'comment' => 'Rating balas dendam ke klien.',
        ]);
        $r2->assertStatus(200);
        $revengeReviewId = $r2->json('data.id');
        $this->assertTrue((bool) OpportunityReview::find($reviewId1)->is_revealed);
        $this->assertTrue((bool) OpportunityReview::find($revengeReviewId)->is_revealed);

        // Client disputes the revenge review
        $this->actingAsApi($client)->postJson("/api/reviews/{$revengeReviewId}/dispute", [
            'reason' => 'EO memberikan rating balas dendam meskipun pembayaran klien tepat waktu.',
        ])->assertStatus(200);
        $this->assertEquals('pending', OpportunityReview::find($revengeReviewId)->dispute_status);

        // Admin moderates & removes revenge review
        $admin = User::factory()->create(['role' => RoleType::Admin]);
        $this->actingAsApi($admin)->postJson("/api/admin/reviews/{$revengeReviewId}/moderate", [
            'decision' => 'removed',
            'moderation_note' => 'Terbukti rating balas dendam.',
        ])->assertStatus(200);
        $this->assertEquals('removed', OpportunityReview::find($revengeReviewId)->dispute_status);
    }

    /** #9: Anti-fake document fraud flagging permanently blacklists NIK & suspends user */
    public function test_admin_flag_fraud_blacklists_nik_and_blocks_reapplication(): void
    {
        $fakeNik = '3275011234560009';
        $badUser = User::factory()->create(['role' => RoleType::User]);
        $app = CreatorApplication::create([
            'user_id' => $badUser->id,
            'type' => 'client_verification',
            'sub_role_slug' => 'client',
            'skill_description' => 'Verifikasi identitas klien',
            'nik' => $fakeNik,
            'full_name_ktp' => 'Pemalsu Dokumen',
            'ktp_photo_url' => 'https://example.com/fake-ktp.jpg',
            'status' => 'pending',
        ]);

        $admin = User::factory()->create(['role' => RoleType::Admin]);
        $flagRes = $this->actingAsApi($admin)->postJson("/api/admin/applications/{$app->id}/flag-fraud", [
            'reason' => 'Foto KTP hasil editan dan NIK fiktif terverifikasi.',
            'suspend_user' => true,
        ]);
        $flagRes->assertStatus(200);

        $this->assertTrue(IdentityBlacklistService::isBlacklisted('nik', $fakeNik));
        $this->assertEquals('rejected', $app->fresh()->status);
        $this->assertTrue((bool) $badUser->fresh()->is_suspended);

        // Another account attempting to reuse the blacklisted NIK is rejected (403)
        $anotherUser = User::factory()->create(['role' => RoleType::User]);
        $retryRes = $this->actingAsApi($anotherUser)->postJson('/api/verification/client', [
            'nik' => $fakeNik,
            'full_name_ktp' => 'Akun Baru NIK Sama',
            'ktp_photo_url' => 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
            'selfie_photo_url' => 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
        ]);
        $retryRes->assertStatus(403);
    }

    /** #10: Auto-credit unrated completed contracts after 7 days with zero disputes */
    public function test_unrated_completed_contract_gets_auto_credit_after_7_days(): void
    {
        $client = User::factory()->create(['role' => RoleType::User]);
        $creator = User::factory()->create([
            'role' => RoleType::Creator,
            'is_creator_approved' => true,
            'performance_boost' => 0.0,
        ]);
        $opp = Opportunity::factory()->create([
            'posted_by' => $client->id,
            'status' => 'closed',
        ]);

        $contract = JobContract::create([
            'creator_id' => $creator->id,
            'client_id' => $client->id,
            'opportunity_id' => $opp->id,
            'title' => 'Event Selesai Tanpa Ulasan',
            'agreed_price' => 2000000,
            'work_status' => 'completed',
            'contract_status' => 'approved',
        ]);
        // Backdate updated_at to 8 days ago
        \Illuminate\Support\Facades\DB::table('job_contracts')
            ->where('id', $contract->id)
            ->update(['updated_at' => now()->subDays(8)]);

        $this->artisan('reviews:auto-credit-unrated')->assertExitCode(0);

        $this->assertDatabaseHas('creator_performance_events', [
            'user_id' => $creator->id,
            'event_type' => 'verified_unrated_completion',
            'reference_id' => $contract->id,
            'bonus_percentage' => 0.5,
        ]);
        $this->assertGreaterThan(0.0, (float) $creator->fresh()->performance_boost);
    }
}
