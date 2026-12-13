<?php

namespace App\Services;

use App\Models\JobContract;
use App\Models\MarketplaceItem;
use App\Models\MarketplaceReview;
use App\Models\OpportunityReview;
use App\Models\User;
use Illuminate\Support\Facades\DB;

class AffiliationRatingService
{
    /**
     * Compute aggregate rating & top creators/members for an institution or agency (instansi).
     *
     * Aggregates all publicly visible OpportunityReview ratings AND MarketplaceReview ratings
     * earned by users linked via `users.affiliated_institution_id = $institution->id`.
     */
    public function getReputationSummary(User $institution, int $topLimit = 5): array
    {
        $topLimit = max(1, min(20, $topLimit));

        $memberIds = User::where('affiliated_institution_id', $institution->id)
            ->pluck('id')
            ->all();

        $totalMembers = count($memberIds);

        $emptyDistribution = [
            '5' => 0,
            '4' => 0,
            '3' => 0,
            '2' => 0,
            '1' => 0,
        ];

        if ($totalMembers === 0) {
            return [
                'institution_id' => $institution->id,
                'institution_name' => $institution->name,
                'institution_code' => $institution->ensureInstitutionCode(),
                'organization_type' => $this->resolveOrganizationType($institution),
                'average_rating' => 0.0,
                'total_reviews' => 0,
                'total_members' => 0,
                'rated_members_count' => 0,
                'completed_projects_count' => 0,
                'rating_distribution' => $emptyDistribution,
                'top_members' => [],
            ];
        }

        // 1. Aggregate OpportunityReview (project/event reviews earned by affiliated members)
        $oppReviews = OpportunityReview::query()
            ->visiblePublicly()
            ->whereIn('creator_id', $memberIds)
            ->select(['creator_id', 'rating'])
            ->get();

        // 2. Aggregate MarketplaceReview (reviews on marketplace items created by affiliated members)
        $marketReviews = MarketplaceReview::query()
            ->join('marketplace_items', 'marketplace_items.id', '=', 'marketplace_reviews.marketplace_item_id')
            ->whereIn('marketplace_items.user_id', $memberIds)
            ->select([
                'marketplace_items.user_id as creator_id',
                'marketplace_reviews.rating as rating',
            ])
            ->get();

        // 3. Completed projects count per member
        $completedByMember = JobContract::query()
            ->whereIn('creator_id', $memberIds)
            ->where('contract_status', 'completed')
            ->select('creator_id', DB::raw('COUNT(*) as total'))
            ->groupBy('creator_id')
            ->pluck('total', 'creator_id')
            ->map(fn ($v) => (int) $v)
            ->all();

        $totalCompletedProjects = array_sum($completedByMember);

        $distribution = $emptyDistribution;
        $memberStats = [];
        $sumAllRatings = 0.0;
        $totalReviews = 0;

        $accumulate = function (string $memberId, float $rating) use (
            &$distribution,
            &$memberStats,
            &$sumAllRatings,
            &$totalReviews
        ): void {
            if ($rating <= 0) {
                return;
            }
            $clamped = max(1.0, min(5.0, $rating));
            $bucket = (string) max(1, min(5, (int) round($clamped)));
            $distribution[$bucket] = ($distribution[$bucket] ?? 0) + 1;

            if (!isset($memberStats[$memberId])) {
                $memberStats[$memberId] = ['sum' => 0.0, 'count' => 0];
            }
            $memberStats[$memberId]['sum'] += $clamped;
            $memberStats[$memberId]['count'] += 1;

            $sumAllRatings += $clamped;
            $totalReviews += 1;
        };

        foreach ($oppReviews as $rev) {
            $accumulate((string) $rev->creator_id, (float) $rev->rating);
        }
        foreach ($marketReviews as $rev) {
            $accumulate((string) $rev->creator_id, (float) $rev->rating);
        }

        $overallAvg = $totalReviews > 0 ? round($sumAllRatings / $totalReviews, 2) : 0.0;
        $ratedMembersCount = count($memberStats);

        // Fetch member details for ranking top performers (prefer rated members; if none rated yet, show top by completed projects)
        $rankedIds = array_keys($memberStats);
        if (empty($rankedIds)) {
            $rankedIds = array_slice($memberIds, 0, $topLimit);
        }

        $membersById = User::whereIn('id', $rankedIds)
            ->get(['id', 'name', 'username', 'avatar_url', 'role', 'sub_role', 'is_verified', 'is_creator_approved'])
            ->keyBy('id');

        // Bayesian weighted score: (v/(v+m))*R + (m/(v+m))*C so 5.0 with 20 reviews outranks 5.0 with 1 review
        $priorWeight = 3.0;
        $priorMean = $overallAvg > 0 ? $overallAvg : 4.0;

        $rankedList = [];
        foreach ($membersById as $memberId => $member) {
            $stat = $memberStats[$memberId] ?? ['sum' => 0.0, 'count' => 0];
            $count = (int) $stat['count'];
            $avg = $count > 0 ? round($stat['sum'] / $count, 2) : 0.0;
            $completed = $completedByMember[$memberId] ?? 0;

            $weightedScore = $count > 0
                ? (($count / ($count + $priorWeight)) * $avg) + (($priorWeight / ($count + $priorWeight)) * $priorMean)
                : 0.0;

            $rankedList[] = [
                'id' => $member->id,
                'name' => $member->name,
                'username' => $member->username,
                'avatar_url' => $member->avatar_url,
                'role' => $member->role instanceof \BackedEnum ? $member->role->value : (string) $member->role,
                'sub_role' => $member->sub_role instanceof \BackedEnum ? $member->sub_role->value : $member->sub_role,
                'sub_role_label' => $member->sub_role_label,
                'is_verified' => (bool) $member->is_verified,
                'is_creator_approved' => (bool) $member->is_creator_approved,
                'average_rating' => $avg,
                'total_reviews' => $count,
                'completed_projects' => $completed,
                '_weighted_score' => $weightedScore,
            ];
        }

        usort($rankedList, function (array $a, array $b) {
            if ($b['_weighted_score'] !== $a['_weighted_score']) {
                return $b['_weighted_score'] <=> $a['_weighted_score'];
            }
            if ($b['average_rating'] !== $a['average_rating']) {
                return $b['average_rating'] <=> $a['average_rating'];
            }
            if ($b['total_reviews'] !== $a['total_reviews']) {
                return $b['total_reviews'] <=> $a['total_reviews'];
            }
            return $b['completed_projects'] <=> $a['completed_projects'];
        });

        $topMembers = array_map(function (array $item, int $index) {
            unset($item['_weighted_score']);
            $item['rank'] = $index + 1;
            return $item;
        }, array_slice($rankedList, 0, $topLimit), array_keys(array_slice($rankedList, 0, $topLimit)));

        return [
            'institution_id' => $institution->id,
            'institution_name' => $institution->name,
            'institution_code' => $institution->ensureInstitutionCode(),
            'organization_type' => $this->resolveOrganizationType($institution),
            'average_rating' => $overallAvg,
            'total_reviews' => $totalReviews,
            'total_members' => $totalMembers,
            'rated_members_count' => $ratedMembersCount,
            'completed_projects_count' => $totalCompletedProjects,
            'rating_distribution' => $distribution,
            'top_members' => $topMembers,
        ];
    }

    /**
     * Resolve human-readable organization type label.
     */
    public function resolveOrganizationType(User $user): string
    {
        if ($user->isInstitution()) {
            return 'institution';
        }
        if ($user->isGovernment()) {
            return 'government';
        }
        if ($user->isCorporate()) {
            return 'corporate';
        }
        return 'organization';
    }
}
