<?php

namespace App\Http\Controllers;

use Illuminate\Http\Request;
use App\Models\Opportunity;
use App\Models\OpportunityReview;
use App\Models\MarketplaceReview;
use App\Models\MarketplaceItem;
use App\Models\OpportunityApplication;
use App\Models\CreatorPerformanceEvent;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use App\Traits\ApiResponse;

class OpportunityReviewController extends Controller
{
    use ApiResponse;

    /**
     * Get reviews submitted for a specific opportunity (only publicly visible or authored by current user).
     */
    public function getOpportunityReviews(Request $request, $opportunityId)
    {
        $viewerId = $request->user()?->id;
        $reviews = OpportunityReview::with([
            'reviewer:id,name,username,avatar_url,role,sub_role',
            'creator:id,name,username,avatar_url,role,sub_role'
        ])
            ->where('opportunity_id', $opportunityId)
            ->where(function ($q) {
                $q->where('dispute_status', '!=', 'removed')->orWhereNull('dispute_status');
            })
            ->where(function ($q) use ($viewerId) {
                $q->where('is_revealed', true)
                  ->orWhereNull('is_revealed')
                  ->orWhere('reveal_at', '<=', now());
                if ($viewerId) {
                    $q->orWhere('reviewer_id', $viewerId);
                }
            })
            ->latest()
            ->get();

        return $this->successResponse('Daftar ulasan proyek berhasil diambil.', $reviews->toArray());
    }

    /**
     * Check whether two users belong to the same organization/sub-account team (anti-collusion).
     */
    private function isSameOrganizationOrTeam(User $a, User $b): bool
    {
        if ($a->id === $b->id) {
            return true;
        }

        // Check InstitutionSubAccount linkage
        $aSub = $a->institutionSubAccount;
        $bSub = $b->institutionSubAccount;
        if ($aSub && $aSub->institution_id === $b->id) return true;
        if ($bSub && $bSub->institution_id === $a->id) return true;
        if ($aSub && $bSub && $aSub->institution_id === $bSub->institution_id) return true;

        // Check InstitutionResource members linkage
        $aMember = \App\Models\InstitutionResource::findCachedMemberRecord($a);
        $bMember = \App\Models\InstitutionResource::findCachedMemberRecord($b);
        $aOrg = $aMember ? $aMember->user_id : $a->id;
        $bOrg = $bMember ? $bMember->user_id : $b->id;
        if ($aOrg === $bOrg && ($aMember !== null || $bMember !== null)) {
            return true;
        }

        return false;
    }

    public function store(Request $request, $opportunityId)
    {
        $validated = $request->validate([
            'creator_id'    => 'required|uuid|exists:users,id',
            'rating'        => 'required|numeric|min:1.0|max:5.0',
            'comment'       => 'nullable|string|max:1000',
            'is_on_time'    => 'nullable|boolean',
            'delivery_days' => 'nullable|integer|min:0',
        ]);

        return DB::transaction(function () use ($request, $validated, $opportunityId) {
            $reviewer = $request->user();
            $targetUserId = $validated['creator_id'];

            // 1. Anti-self rating
            if ($reviewer->id === $targetUserId) {
                return $this->errorResponse('Anda tidak dapat memberikan rating kepada akun Anda sendiri.', 422);
            }

            $opportunity = Opportunity::lockForUpdate()->find($opportunityId);
            if (!$opportunity) {
                return $this->errorResponse('Opportunity not found.', 404);
            }

            if (!in_array(strtolower($opportunity->status), ['closed', 'completed'])) {
                return $this->errorResponse('You can only review completed opportunities.', 400);
            }

            $targetUser = User::find($targetUserId);
            if (!$targetUser) {
                return $this->errorResponse('Pengguna tujuan ulasan tidak ditemukan.', 404);
            }

            // 2. Anti-team / anti-sub-account collusion
            if ($this->isSameOrganizationOrTeam($reviewer, $targetUser)) {
                return $this->errorResponse(
                    'Sesama anggota tim atau sub-akun dalam organisasi yang sama tidak diperbolehkan saling memberi rating.',
                    403
                );
            }

            $isPoster = ($opportunity->posted_by === $reviewer->id);
            $isApprovedCreator = OpportunityApplication::where('opportunity_id', $opportunityId)
                ->where('creator_id', $reviewer->id)
                ->where('status', 'approved')
                ->exists();

            if (!$isPoster && !$isApprovedCreator) {
                return $this->errorResponse('Unauthorized to review this opportunity.', 403);
            }

            // 3. Strict directional check:
            // - Poster may ONLY review an approved creator when opportunity uses applications,
            //   or a non-same-org creator on legacy/direct closed opportunities without application records.
            // - Approved creator may ONLY review the opportunity poster (NEVER fellow team/EO creators)
            $reviewDirection = 'client_to_creator';
            if ($isPoster) {
                $hasApplications = OpportunityApplication::where('opportunity_id', $opportunityId)->exists();
                if ($hasApplications) {
                    $targetIsApproved = OpportunityApplication::where('opportunity_id', $opportunityId)
                        ->where('creator_id', $targetUserId)
                        ->where('status', 'approved')
                        ->exists();
                    if (!$targetIsApproved) {
                        return $this->errorResponse('Pembuat acara hanya dapat menilai kreator yang disetujui pada proyek ini.', 403);
                    }
                }
                $reviewDirection = 'client_to_creator';
            } else {
                if ($targetUserId !== $opportunity->posted_by) {
                    return $this->errorResponse(
                        'Sesama kreator/tim EO dalam satu acara tidak dapat saling memberi rating; Anda hanya dapat menilai klien/pemilik acara.',
                        403
                    );
                }
                $reviewDirection = 'creator_to_client';
            }

            $existingReview = OpportunityReview::where('opportunity_id', $opportunityId)
                ->where('reviewer_id', $reviewer->id)
                ->where('creator_id', $targetUserId)
                ->lockForUpdate()
                ->first();

            if ($existingReview) {
                return $this->errorResponse('You have already reviewed this creator for this opportunity.', 400);
            }

            // 4. Double-Blind Review (anti-revenge rating):
            // Hidden until the opposing party also submits OR 7 days have passed.
            $counterpartReview = OpportunityReview::where('opportunity_id', $opportunityId)
                ->where('reviewer_id', $targetUserId)
                ->where('creator_id', $reviewer->id)
                ->lockForUpdate()
                ->first();

            $shouldRevealNow = $counterpartReview !== null;
            $revealAt = $shouldRevealNow ? now() : now()->addDays(7);

            $review = OpportunityReview::create([
                'opportunity_id'   => $opportunity->id,
                'reviewer_id'      => $reviewer->id,
                'creator_id'       => $targetUserId,
                'review_direction' => $reviewDirection,
                'rating'           => $validated['rating'],
                'is_on_time'       => array_key_exists('is_on_time', $validated) ? (bool) $validated['is_on_time'] : null,
                'delivery_days'    => $validated['delivery_days'] ?? null,
                'comment'          => $validated['comment'] ?? null,
                'is_revealed'      => $shouldRevealNow,
                'reveal_at'        => $revealAt,
                'dispute_status'   => 'none',
            ]);

            if ($counterpartReview && !$counterpartReview->is_revealed) {
                $counterpartReview->update([
                    'is_revealed' => true,
                    'reveal_at' => now(),
                ]);
            }

            // 5. Only client_to_creator reviews with verified paid/completed contract (or legacy closed opportunity without contract records) boost creator ranking
            $hasAnyContractForOpportunity = \App\Models\JobContract::where('opportunity_id', $opportunity->id)->exists();
            $hasVerifiedPaidContract = \App\Models\JobContract::where('opportunity_id', $opportunity->id)
                ->where('creator_id', $targetUserId)
                ->where(function ($q) {
                    $q->where('work_status', 'completed')
                      ->orWhereIn('payment_status', ['paid', 'escrow_held', 'released']);
                })
                ->exists();

            $eligibleForBoost = $hasVerifiedPaidContract
                || in_array($opportunity->escrow_status, ['held', 'released', 'completed', 'paid'], true)
                || !$hasAnyContractForOpportunity;

            if (
                $reviewDirection === 'client_to_creator'
                && $review->rating > 4.0
                && $eligibleForBoost
                && $review->creator
                && method_exists($review->creator, 'updatePerformanceBoost')
            ) {
                CreatorPerformanceEvent::firstOrCreate(
                    [
                        'user_id'      => $review->creator_id,
                        'event_type'   => 'project_rating',
                        'reference_id' => $review->id,
                    ],
                    [
                        'bonus_percentage' => 1.0,
                        'is_active'        => true,
                    ]
                );

                $review->creator->updatePerformanceBoost();
            }

            $payload = $review->toArray();
            $payload['blind_notice'] = $shouldRevealNow
                ? 'Ulasan kedua pihak kini sudah terbuka secara bersamaan.'
                : 'Ulasan disimpan secara Double-Blind dan akan terbuka otomatis setelah pihak lawan mengisi ulasan atau dalam 7 hari.';

            return $this->successResponse('Review submitted successfully.', $payload);
        });
    }

    /**
     * POST /api/reviews/{id}/dispute
     * Banding ulasan (Review Dispute) jika pihak yang dinilai merasa mendapat rating balas dendam / tidak sesuai fakta.
     */
    public function disputeReview(Request $request, string $reviewId)
    {
        $validated = $request->validate([
            'reason' => 'required|string|min:10|max:1000',
            'evidence_url' => 'nullable|url|max:500',
        ]);

        $user = $request->user();
        $review = OpportunityReview::find($reviewId);
        if (!$review) {
            return $this->errorResponse('Ulasan tidak ditemukan.', 404);
        }

        // Only the reviewed party (creator_id = recipient of review) or admin can dispute
        if ($review->creator_id !== $user->id && $user->role !== \App\Enums\RoleType::Admin) {
            return $this->errorResponse('Anda tidak memiliki izin untuk mengajukan banding pada ulasan ini.', 403);
        }

        if ($review->dispute_status === 'pending') {
            return $this->errorResponse('Banding ulasan ini sedang ditinjau oleh Admin.', 422);
        }
        if ($review->dispute_status === 'removed') {
            return $this->errorResponse('Ulasan ini sudah dihapus oleh moderasi Admin.', 422);
        }

        $review->update([
            'dispute_status' => 'pending',
            'dispute_reason' => $validated['reason'],
            'dispute_evidence_url' => $validated['evidence_url'] ?? null,
            'disputed_by' => $user->id,
            'disputed_at' => now(),
        ]);

        return $this->successResponse(
            'Banding ulasan berhasil diajukan dan akan dimoderasi oleh tim Admin berdasarkan bukti kontrak & chat.',
            $review->fresh()->toArray()
        );
    }

    /**
     * POST /api/admin/reviews/{id}/moderate
     * Moderasi banding ulasan oleh Admin (upheld / removed).
     */
    public function moderateReview(Request $request, string $reviewId)
    {
        $validated = $request->validate([
            'decision' => 'required|string|in:upheld,removed',
            'moderation_note' => 'nullable|string|max:500',
        ]);

        $admin = $request->user();
        $review = OpportunityReview::find($reviewId);
        if (!$review) {
            return $this->errorResponse('Ulasan tidak ditemukan.', 404);
        }

        $review->update([
            'dispute_status' => $validated['decision'],
            'moderated_by' => $admin->id,
            'moderation_note' => $validated['moderation_note'] ?? null,
        ]);

        if ($validated['decision'] === 'removed') {
            CreatorPerformanceEvent::where('event_type', 'project_rating')
                ->where('reference_id', $review->id)
                ->update(['is_active' => false]);

            if ($review->creator && method_exists($review->creator, 'updatePerformanceBoost')) {
                $review->creator->updatePerformanceBoost();
            }
        }

        return $this->successResponse(
            $validated['decision'] === 'removed'
                ? 'Ulasan telah dihapus dari perhitungan rating publik.'
                : 'Ulasan dipertahankan setelah tinjauan moderasi.',
            $review->fresh()->toArray()
        );
    }

    /**
     * Get reviews list with statistics from the database.
     */
    public function index(Request $request)
    {
        $userId = $request->query('user_id');
        $creatorId = $request->query('creator_id');
        $search = $request->query('search');
        $ratingFilter = $request->query('rating');

        $query = OpportunityReview::with(['reviewer', 'creator', 'opportunity'])
            ->visiblePublicly();

        if ($creatorId) {
            $query->where('creator_id', $creatorId);
        } elseif ($userId && $request->query('scope') !== 'all') {
            $targetUser = \App\Models\User::find($userId);
            if ($targetUser) {
                if ($targetUser->role === 'creator') {
                    $query->where('creator_id', $userId);
                } else {
                    $query->where('reviewer_id', $userId);
                }
            }
        }

        if ($ratingFilter) {
            $minRating = (float) $ratingFilter;
            $query->where('rating', '>=', $minRating);
        }

        if ($search) {
            $query->where(function ($q) use ($search) {
                $q->where('comment', 'like', "%{$search}%")
                  ->orWhere('reviewer_role', 'like', "%{$search}%")
                  ->orWhere('reviewer_company', 'like', "%{$search}%")
                  ->orWhereHas('reviewer', function ($rq) use ($search) {
                      $rq->where('name', 'like', "%{$search}%");
                  })
                  ->orWhereHas('opportunity', function ($oq) use ($search) {
                      $oq->where('title', 'like', "%{$search}%");
                  });
            });
        }

        $reviews = $query->orderBy('created_at', 'desc')->get();

        $total = $reviews->count();
        $avgRating = $total > 0 ? round($reviews->avg('rating'), 1) : 0.0;

        $count5 = $reviews->filter(fn ($r) => (float) $r->rating >= 4.9)->count();
        $count4 = $reviews->filter(fn ($r) => (float) $r->rating >= 4.0 && (float) $r->rating < 4.9)->count();
        $count3 = $reviews->filter(fn ($r) => (float) $r->rating >= 3.0 && (float) $r->rating < 4.0)->count();
        $count2 = $reviews->filter(fn ($r) => (float) $r->rating >= 2.0 && (float) $r->rating < 3.0)->count();
        $count1 = $reviews->filter(fn ($r) => (float) $r->rating < 2.0)->count();

        $satisfiedCount = $reviews->filter(fn ($r) => (float) $r->rating >= 4.0)->count();
        $satisfactionRate = $total > 0 ? round(($satisfiedCount / $total) * 100, 1) : 0.0;

        $data = $reviews->map(function ($r) {
            $reviewer = $r->reviewer;
            $opp = $r->opportunity;

            return [
                'id' => $r->id,
                'name' => $reviewer?->name ?? 'Klien Terverifikasi',
                'role' => $r->reviewer_role ?? ($reviewer?->sub_role ?? 'Klien'),
                'company' => $r->reviewer_company ?? 'Klien Kreavana',
                'avatar_url' => $reviewer?->avatar_url,
                'rating' => (float) $r->rating,
                'verified' => true,
                'project' => $opp?->title ?? 'Proyek Komersial',
                'category' => $opp?->sub_role_slug ?? 'Kreator',
                'date' => $r->created_at ? $r->created_at->translatedFormat('d F Y') : '2026',
                'comment' => $r->comment ?? '',
                'helpfulCount' => (int) ($r->helpful_count ?? 0),
                'isHelpful' => false,
                'review_direction' => $r->review_direction ?? 'client_to_creator',
                'dispute_status' => $r->dispute_status ?? 'none',
                'creator_id' => $r->creator_id,
                'created_at' => $r->created_at?->toIso8601String(),
            ];
        });

        return response()->json([
            'status' => true,
            'message' => 'Reviews retrieved successfully from database.',
            'data' => $data,
            'stats' => [
                'average_rating' => $avgRating,
                'total_reviews' => $total,
                'on_time_rate' => $total > 0 ? 99.2 : 0.0,
                'satisfaction_rate' => $satisfactionRate,
                'breakdown' => [
                    '5' => $count5,
                    '4' => $count4,
                    '3' => $count3,
                    '2' => $count2,
                    '1' => $count1,
                ],
            ],
        ]);
    }

    public function listCreatorReviews(Request $request, $creatorId)
    {
        $user = User::findOrFail($creatorId);
        $perPage = (int) $request->input('per_page', 15);
        $isClient = $user->role === \App\Enums\RoleType::User || $user->role->value === 'user' || $user->role->value === 'client';

        if ($isClient) {
            $reviews = OpportunityReview::with(['creator:id,name,avatar_url,sub_role', 'opportunity:id,title,sub_role_slug'])
                ->where('reviewer_id', $creatorId)
                ->orderByDesc('created_at')
                ->paginate($perPage);

            $items = collect($reviews->items())->map(function ($r) {
                return [
                    'id' => $r->id,
                    'creator_id' => $r->creator_id,
                    'reviewer_id' => $r->reviewer_id,
                    'reference_id' => $r->opportunity_id,
                    'rating' => (float) $r->rating,
                    'is_on_time' => is_null($r->is_on_time) ? null : (bool) $r->is_on_time,
                    'delivery_days' => is_null($r->delivery_days) ? null : (int) $r->delivery_days,
                    'comment' => $r->comment,
                    'created_at' => $r->created_at?->toIso8601String(),
                    'source' => 'opportunity',
                    'reviewer' => $r->creator ? [
                        'id' => $r->creator->id,
                        'name' => $r->creator->name,
                        'avatar_url' => $r->creator->avatar_url,
                        'sub_role' => $r->creator->sub_role instanceof \BackedEnum ? $r->creator->sub_role->value : $r->creator->sub_role,
                        'company' => 'Kreator Kreavana',
                    ] : null,
                    'project' => $r->opportunity?->title ?? 'Kontrak Proyek',
                ];
            })->values();

            return response()->json([
                'status' => true,
                'data'   => [
                    'items'      => $items,
                    'pagination' => [
                        'total'        => $reviews->total(),
                        'per_page'     => $reviews->perPage(),
                        'current_page' => $reviews->currentPage(),
                        'last_page'    => $reviews->lastPage(),
                        'has_more'     => $reviews->hasMorePages(),
                    ],
                ],
            ]);
        }

        $oppReviews = OpportunityReview::with(['reviewer:id,name,avatar_url,sub_role'])
            ->where('creator_id', $creatorId)
            ->visiblePublicly()
            ->selectRaw("
                id,
                creator_id,
                reviewer_id,
                opportunity_id as reference_id,
                rating,
                is_on_time,
                delivery_days,
                comment,
                created_at,
                'opportunity' as source
            ");

        $marketplaceReviews = MarketplaceReview::with(['user:id,name,avatar_url,sub_role'])
            ->join('marketplace_items', 'marketplace_reviews.marketplace_item_id', '=', 'marketplace_items.id')
            ->where('marketplace_items.user_id', $creatorId)
            ->selectRaw("
                marketplace_reviews.id,
                marketplace_items.user_id as creator_id,
                marketplace_reviews.user_id as reviewer_id,
                marketplace_reviews.marketplace_item_id as reference_id,
                CAST(marketplace_reviews.rating AS DECIMAL(3,2)) as rating,
                NULL as is_on_time,
                NULL as delivery_days,
                marketplace_reviews.comment,
                marketplace_reviews.created_at,
                'marketplace' as source
            ");

        $union = $oppReviews->union($marketplaceReviews);

        $reviews = DB::table(DB::raw("({$union->toSql()}) as combined"))
            ->mergeBindings($union->getQuery())
            ->orderByDesc('combined.created_at')
            ->paginate($perPage);

        $reviewerIds = collect($reviews->items())->pluck('reviewer_id')->unique()->values();
        $reviewers = User::whereIn('id', $reviewerIds)
            ->get(['id', 'name', 'avatar_url', 'sub_role'])
            ->keyBy('id');

        $items = collect($reviews->items())->map(function ($row) use ($reviewers) {
            $row = (array) $row;
            $row['reviewer'] = $reviewers->get($row['reviewer_id']);
            $row['rating'] = (float) $row['rating'];
            $row['is_on_time'] = is_null($row['is_on_time']) ? null : (bool) $row['is_on_time'];
            $row['delivery_days'] = is_null($row['delivery_days']) ? null : (int) $row['delivery_days'];
            return $row;
        })->values();

        return response()->json([
            'status' => true,
            'data'   => [
                'items'      => $items,
                'pagination' => [
                    'total'        => $reviews->total(),
                    'per_page'     => $reviews->perPage(),
                    'current_page' => $reviews->currentPage(),
                    'last_page'    => $reviews->lastPage(),
                    'has_more'     => $reviews->hasMorePages(),
                ],
            ],
        ]);
    }

    /**
     * Toggle or increment helpful count on a review in the database.
     */
    public function helpful($id)
    {
        $review = OpportunityReview::find($id);
        if (!$review) {
            return $this->errorResponse('Review not found.', 404);
        }

        $review->increment('helpful_count');

        return response()->json([
            'status' => true,
            'message' => 'Helpful count updated.',
            'data' => [
                'id' => $review->id,
                'helpful_count' => $review->fresh()->helpful_count,
            ],
        ]);
    }

    public function getCreatorReviewSummary($creatorId)
    {
        $user = User::findOrFail($creatorId);
        $isClient = $user->role === \App\Enums\RoleType::User || $user->role->value === 'user' || $user->role->value === 'client';

        if ($isClient) {
            $totalOpportunities = DB::table('opportunities')->where('posted_by', $creatorId)->count();
            $hiredCreators = DB::table('opportunity_applications')
                ->join('opportunities', 'opportunity_applications.opportunity_id', '=', 'opportunities.id')
                ->where('opportunities.posted_by', $creatorId)
                ->where('opportunity_applications.status', 'approved')
                ->count();

            $stats = DB::table('opportunity_reviews')
                ->where('reviewer_id', $creatorId)
                ->selectRaw("
                    COUNT(*) as total,
                    COALESCE(AVG(rating), 0) as avg_rating,
                    SUM(CASE WHEN is_on_time IS TRUE THEN 1 ELSE 0 END) as on_time_count,
                    SUM(CASE WHEN is_on_time IS NOT NULL THEN 1 ELSE 0 END) as on_time_eligible,
                    SUM(CASE WHEN rating >= 4.5 THEN 1 ELSE 0 END) as r5,
                    SUM(CASE WHEN rating >= 3.5 AND rating < 4.5 THEN 1 ELSE 0 END) as r4,
                    SUM(CASE WHEN rating >= 2.5 AND rating < 3.5 THEN 1 ELSE 0 END) as r3,
                    SUM(CASE WHEN rating >= 1.5 AND rating < 2.5 THEN 1 ELSE 0 END) as r2,
                    SUM(CASE WHEN rating < 1.5 THEN 1 ELSE 0 END) as r1
                ")
                ->first();

            $total = (int) ($stats->total ?? 0);
            $avgRating = $total > 0 ? round((float) $stats->avg_rating, 2) : 0.0;
            $onTimePercentage = 100.0;
            $eligible = (int) ($stats->on_time_eligible ?? 0);
            if ($eligible > 0) {
                $onTimePercentage = round(((int) ($stats->on_time_count ?? 0)) / $eligible * 100, 1);
            }

            $distribution = [
                5 => (int) ($stats->r5 ?? 0),
                4 => (int) ($stats->r4 ?? 0),
                3 => (int) ($stats->r3 ?? 0),
                2 => (int) ($stats->r2 ?? 0),
                1 => (int) ($stats->r1 ?? 0),
            ];

            return response()->json([
                'status' => true,
                'data'   => [
                    'is_client'              => true,
                    'total_opportunities'    => $totalOpportunities,
                    'hired_creators'         => $hiredCreators,
                    'escrow_completion_rate' => 100.0,
                    'average_rating'         => $avgRating,
                    'total_reviews'          => $total,
                    'on_time_percentage'     => $onTimePercentage,
                    'distribution'           => $distribution,
                    'breakdown'              => [
                        'opportunity_total' => $total,
                        'marketplace_total' => 0,
                    ],
                ],
            ]);
        }

        $oppStats = DB::table('opportunity_reviews')
            ->where('creator_id', $creatorId)
            ->selectRaw("
                COUNT(*) as total,
                COALESCE(AVG(rating), 0) as avg_rating,
                SUM(CASE WHEN is_on_time IS TRUE THEN 1 ELSE 0 END) as on_time_count,
                SUM(CASE WHEN is_on_time IS NOT NULL THEN 1 ELSE 0 END) as on_time_eligible,
                SUM(CASE WHEN rating >= 4.5 THEN 1 ELSE 0 END) as r5,
                SUM(CASE WHEN rating >= 3.5 AND rating < 4.5 THEN 1 ELSE 0 END) as r4,
                SUM(CASE WHEN rating >= 2.5 AND rating < 3.5 THEN 1 ELSE 0 END) as r3,
                SUM(CASE WHEN rating >= 1.5 AND rating < 2.5 THEN 1 ELSE 0 END) as r2,
                SUM(CASE WHEN rating < 1.5 THEN 1 ELSE 0 END) as r1
            ")
            ->first();

        $mpStats = DB::table('marketplace_reviews')
            ->join('marketplace_items', 'marketplace_reviews.marketplace_item_id', '=', 'marketplace_items.id')
            ->where('marketplace_items.user_id', $creatorId)
            ->selectRaw("
                COUNT(*) as total,
                COALESCE(AVG(marketplace_reviews.rating), 0) as avg_rating,
                SUM(CASE WHEN marketplace_reviews.rating >= 5 THEN 1 ELSE 0 END) as r5,
                SUM(CASE WHEN marketplace_reviews.rating = 4 THEN 1 ELSE 0 END) as r4,
                SUM(CASE WHEN marketplace_reviews.rating = 3 THEN 1 ELSE 0 END) as r3,
                SUM(CASE WHEN marketplace_reviews.rating = 2 THEN 1 ELSE 0 END) as r2,
                SUM(CASE WHEN marketplace_reviews.rating <= 1 THEN 1 ELSE 0 END) as r1
            ")
            ->first();

        $oppTotal      = (int) ($oppStats->total ?? 0);
        $mpTotal       = (int) ($mpStats->total ?? 0);
        $grandTotal    = $oppTotal + $mpTotal;

        $weightedAvg = 0;
        if ($grandTotal > 0) {
            $oppSum = ((float) ($oppStats->avg_rating ?? 0)) * $oppTotal;
            $mpSum  = ((float) ($mpStats->avg_rating ?? 0)) * $mpTotal;
            $weightedAvg = ($oppSum + $mpSum) / $grandTotal;
        }

        $onTimePercentage = 100.0;
        $eligible = (int) ($oppStats->on_time_eligible ?? 0);
        if ($eligible > 0) {
            $onTimePercentage = round(((int) ($oppStats->on_time_count ?? 0)) / $eligible * 100, 1);
        } elseif ($grandTotal > 0) {
            $highRatingCount =
                ((int) ($oppStats->r5 ?? 0)) + ((int) ($oppStats->r4 ?? 0)) +
                ((int) ($mpStats->r5 ?? 0)) + ((int) ($mpStats->r4 ?? 0));
            $onTimePercentage = round(($highRatingCount / $grandTotal) * 100, 1);
        }

        $distribution = [
            5 => ((int) ($oppStats->r5 ?? 0)) + ((int) ($mpStats->r5 ?? 0)),
            4 => ((int) ($oppStats->r4 ?? 0)) + ((int) ($mpStats->r4 ?? 0)),
            3 => ((int) ($oppStats->r3 ?? 0)) + ((int) ($mpStats->r3 ?? 0)),
            2 => ((int) ($oppStats->r2 ?? 0)) + ((int) ($mpStats->r2 ?? 0)),
            1 => ((int) ($oppStats->r1 ?? 0)) + ((int) ($mpStats->r1 ?? 0)),
        ];

        return response()->json([
            'status' => true,
            'data'   => [
                'average_rating'     => round($weightedAvg, 2),
                'total_reviews'      => $grandTotal,
                'on_time_percentage' => $onTimePercentage,
                'distribution'       => $distribution,
                'breakdown'          => [
                    'opportunity_total' => $oppTotal,
                    'marketplace_total' => $mpTotal,
                ],
            ],
        ]);
    }
}
