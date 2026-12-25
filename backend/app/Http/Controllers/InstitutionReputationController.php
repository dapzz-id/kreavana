<?php

namespace App\Http\Controllers;

use App\Models\InstitutionSubAccount;
use App\Models\JobContract;
use App\Models\MarketplaceReview;
use App\Models\OpportunityReview;
use App\Models\User;
use App\Services\AffiliationRatingService;
use App\Traits\ApiResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class InstitutionReputationController extends Controller
{
    use ApiResponse;

    protected AffiliationRatingService $ratingService;

    public function __construct(AffiliationRatingService $ratingService)
    {
        $this->ratingService = $ratingService;
    }

    /**
     * Public endpoint: get accumulated institution/agency rating and top members.
     * GET /api/institutions/{id}/reputation
     */
    public function show(Request $request, string $id)
    {
        $validated = $request->validate([
            'top_limit' => 'nullable|integer|min:1|max:20',
        ]);

        $institution = User::find($id);
        if (!$institution || !$institution->isOrganizationAccount()) {
            return $this->errorResponse('Akun institusi atau corporate tidak ditemukan.', 404);
        }

        $topLimit = (int) ($validated['top_limit'] ?? 10);
        $summary = $this->ratingService->getReputationSummary($institution, $topLimit);
        $summary['allow_member_unlink'] = (bool) ($institution->allow_member_unlink ?? true);

        return $this->successResponse('Reputasi institusi/corporate berhasil diambil.', $summary);
    }

    /**
     * Public rate-limited lookup for institution/corporate code during registration or profile linking.
     * Returns only non-sensitive public organization name & type (never personal user PII).
     * GET /api/auth/institution-code/lookup?code=...
     */
    public function lookupCode(Request $request)
    {
        $validated = $request->validate([
            'code' => ['required', 'string', 'max:24', 'regex:/^[A-Za-z0-9\-_]+$/'],
        ]);

        $normalized = strtoupper(trim($validated['code']));
        $institution = User::whereRaw('UPPER(institution_code) = ?', [$normalized])->first();

        if (!$institution || !$institution->isOrganizationAccount()) {
            return $this->errorResponse('Kode instansi/institusi atau corporate tidak ditemukan.', 404);
        }

        return $this->successResponse('Kode instansi/corporate valid.', [
            'institution_id' => $institution->id,
            'name' => $institution->name,
            'institution_code' => $institution->institution_code,
            'organization_type' => $this->ratingService->resolveOrganizationType($institution),
            'avatar_url' => $institution->avatar_url,
            'is_verified' => (bool) $institution->is_verified,
        ]);
    }

    /**
     * Authenticated organization endpoint: update default member self-unlink policy.
     * PUT /api/institutions/affiliation-policy
     */
    public function updateAffiliationPolicy(Request $request)
    {
        $user = $request->user();
        if (!$user || !$user->isOrganizationAccount()) {
            return $this->errorResponse('Hanya akun institusi, instansi, atau corporate yang dapat mengatur kebijakan ini.', 403);
        }

        $validated = $request->validate([
            'allow_member_unlink' => ['required', 'boolean'],
        ]);

        $user->update([
            'allow_member_unlink' => (bool) $validated['allow_member_unlink'],
        ]);

        return $this->successResponse('Kebijakan pelepasan tautan anggota berhasil diperbarui.', [
            'allow_member_unlink' => (bool) $user->allow_member_unlink,
        ]);
    }

    /**
     * Authenticated organization endpoint: paginated list of affiliated members and their review stats.
     * GET /api/institutions/affiliates
     */
    public function affiliates(Request $request)
    {
        $user = $request->user();
        if (!$user || !$user->isOrganizationAccount()) {
            return $this->errorResponse('Hanya akun institusi, instansi, atau corporate yang dapat melihat daftar anggota.', 403);
        }

        $validated = $request->validate([
            'per_page' => ['nullable', 'integer', 'min:1', 'max:50'],
            'page' => ['nullable', 'integer', 'min:1'],
        ]);

        $perPage = (int) ($validated['per_page'] ?? 15);
        $paginator = User::where('affiliated_institution_id', $user->id)
            ->orderByDesc('affiliated_at')
            ->paginate($perPage, ['id', 'name', 'username', 'avatar_url', 'role', 'sub_role', 'is_verified', 'is_creator_approved', 'affiliated_at']);

        $memberIds = $paginator->getCollection()->pluck('id')->all();
        $subAccounts = !empty($memberIds)
            ? InstitutionSubAccount::where('institution_id', $user->id)
                ->whereIn('user_id', $memberIds)
                ->where('is_active', true)
                ->get()
                ->keyBy('user_id')
            : collect();

        $oppStats = !empty($memberIds)
            ? OpportunityReview::visiblePublicly()
                ->whereIn('creator_id', $memberIds)
                ->selectRaw('creator_id, COUNT(*) as cnt, SUM(rating) as total_rating')
                ->groupBy('creator_id')
                ->get()
                ->keyBy('creator_id')
            : collect();

        $mktStats = !empty($memberIds)
            ? MarketplaceReview::join('marketplace_items', 'marketplace_items.id', '=', 'marketplace_reviews.marketplace_item_id')
                ->whereIn('marketplace_items.user_id', $memberIds)
                ->selectRaw('marketplace_items.user_id as creator_id, COUNT(*) as cnt, SUM(marketplace_reviews.rating) as total_rating')
                ->groupBy('marketplace_items.user_id')
                ->get()
                ->keyBy('creator_id')
            : collect();

        $completedStats = !empty($memberIds)
            ? JobContract::whereIn('creator_id', $memberIds)
                ->where('contract_status', 'completed')
                ->selectRaw('creator_id, COUNT(*) as total')
                ->groupBy('creator_id')
                ->pluck('total', 'creator_id')
            : collect();

        $items = $paginator->getCollection()->map(function (User $member) use ($subAccounts, $oppStats, $mktStats, $completedStats, $user) {
            $sub = $subAccounts->get($member->id);
            $isSubAccount = $sub !== null || $member->isInstitutionSubAccount();
            $allowSelfUnlink = $isSubAccount
                ? ($sub && $sub->allow_self_unlink !== null ? (bool) $sub->allow_self_unlink : (bool) ($user->allow_member_unlink ?? true))
                : true;

            $opp = $oppStats->get($member->id);
            $mkt = $mktStats->get($member->id);
            $reviewCount = (int) ($opp?->cnt ?? 0) + (int) ($mkt?->cnt ?? 0);
            $reviewSum = (float) ($opp?->total_rating ?? 0) + (float) ($mkt?->total_rating ?? 0);

            return [
                'id' => $member->id,
                'name' => $member->name,
                'username' => $member->username,
                'avatar_url' => $member->avatar_url,
                'role' => $member->role instanceof \BackedEnum ? $member->role->value : (string) $member->role,
                'sub_role' => $member->sub_role instanceof \BackedEnum ? $member->sub_role->value : $member->sub_role,
                'is_verified' => (bool) $member->is_verified,
                'is_creator_approved' => (bool) $member->is_creator_approved,
                'affiliated_at' => $member->affiliated_at?->toISOString(),
                'is_sub_account' => $isSubAccount,
                'allow_self_unlink' => $allowSelfUnlink,
                'allow_self_unlink_override' => $sub ? $sub->allow_self_unlink : null,
                'total_reviews' => $reviewCount,
                'average_rating' => $reviewCount > 0 ? round($reviewSum / $reviewCount, 2) : 0.0,
                'completed_projects' => (int) ($completedStats->get($member->id) ?? 0),
            ];
        })->values();

        return $this->successResponse('Daftar anggota terafiliasi berhasil diambil.', [
            'institution_code' => $user->ensureInstitutionCode(),
            'organization_type' => $this->ratingService->resolveOrganizationType($user),
            'allow_member_unlink' => (bool) ($user->allow_member_unlink ?? true),
            'items' => $items,
            'pagination' => [
                'current_page' => $paginator->currentPage(),
                'last_page' => $paginator->lastPage(),
                'per_page' => $paginator->perPage(),
                'total' => $paginator->total(),
            ],
        ]);
    }

    /**
     * Authenticated organization endpoint: unlink/remove an affiliated member (e.g. resigned employee).
     * DELETE /api/institutions/affiliates/{memberId}
     */
    public function removeAffiliate(Request $request, string $memberId)
    {
        $user = $request->user();
        if (!$user || !$user->isOrganizationAccount()) {
            return $this->errorResponse('Hanya akun institusi, instansi, atau corporate yang dapat melepas anggota.', 403);
        }

        $member = User::where('id', $memberId)
            ->where('affiliated_institution_id', $user->id)
            ->first();

        if (!$member) {
            return $this->errorResponse('Anggota terafiliasi tidak ditemukan pada organisasi Anda.', 404);
        }

        DB::transaction(function () use ($member, $user) {
            $member->update([
                'affiliated_institution_id' => null,
                'affiliated_at' => null,
            ]);

            InstitutionSubAccount::where('user_id', $member->id)
                ->where('institution_id', $user->id)
                ->where('is_active', true)
                ->update([
                    'is_active' => false,
                    'unlinked_at' => now(),
                ]);
        });

        return $this->successResponse('Anggota berhasil dilepas dari organisasi Anda.');
    }

    /**
     * Authenticated organization endpoint: set per-member self-unlink override on an organization-created sub-account.
     * PATCH /api/institutions/affiliates/{memberId}/unlink-policy
     */
    public function updateAffiliateUnlinkPolicy(Request $request, string $memberId)
    {
        $user = $request->user();
        if (!$user || !$user->isOrganizationAccount()) {
            return $this->errorResponse('Hanya akun institusi, instansi, atau corporate yang dapat mengatur kebijakan anggota.', 403);
        }

        $validated = $request->validate([
            'allow_self_unlink' => ['nullable', 'boolean'],
        ]);

        $subAccount = InstitutionSubAccount::where('user_id', $memberId)
            ->where('institution_id', $user->id)
            ->where('is_active', true)
            ->first();

        if (!$subAccount) {
            return $this->errorResponse('Sub-akun buatan organisasi tidak ditemukan. Akun yang mendaftar mandiri selalu dapat melepas tautan.', 404);
        }

        $subAccount->update([
            'allow_self_unlink' => $validated['allow_self_unlink'] ?? null,
        ]);

        return $this->successResponse('Kebijakan pelepasan tautan untuk anggota berhasil diperbarui.', [
            'user_id' => $memberId,
            'allow_self_unlink' => $subAccount->allow_self_unlink,
        ]);
    }
}
