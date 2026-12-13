<?php

namespace App\Services;

use App\Models\User;
use Illuminate\Support\Collection;
use Illuminate\Pagination\LengthAwarePaginator;
use App\Enums\CreatorSubRole;
use Carbon\Carbon;

class CreatorRecommendationService
{
    protected CreatorAvailabilityService $availabilityService;

    public function __construct(CreatorAvailabilityService $availabilityService)
    {
        $this->availabilityService = $availabilityService;
    }

    public function getRecommendations(array $filters = [], int $page = 1, int $perPage = 20): LengthAwarePaginator
    {
        $query = User::query()
            ->where('role', \App\Enums\RoleType::Creator)
            ->where('is_creator_approved', true);

        // Eager load creator services, default address, & sample portfolios to avoid N+1
        $query->with([
            'creatorServices' => function ($q) {
                $q->where('status', 'active');
            },
            'addresses' => function ($q) {
                $q->where('is_default', true);
            },
            'portfolioItems' => function ($q) {
                $q->limit(2);
            },
        ]);

        // 1. Service Catalog Filter (Mandatory)
        $query->whereHas('creatorServices', function ($q) use ($filters) {
            $q->where('status', 'active');

            if (!empty($filters['category'])) {
                if (strtolower($filters['category']) === 'event') {
                    $q->whereIn('category', ['Event', 'event', 'eo_event_package']);
                } else {
                    $q->where('category', $filters['category']);
                }
            }
        });

        // 2. Sub-Role Filter (with friendly EO filter aliases)
        if (!empty($filters['sub_role'])) {
            $subRoleFilter = strtolower(trim((string) $filters['sub_role']));
            if ($subRoleFilter === 'corporate') {
                $query->where(function ($q) {
                    $q->where('sub_role', 'corporate')
                      ->orWhereHas('creatorServices', function ($sq) {
                          $sq->where('status', 'active')
                             ->where(function ($kq) {
                                 $kq->whereRaw('LOWER(category) LIKE ?', ['%corporate%'])
                                    ->orWhereRaw('LOWER(title) LIKE ?', ['%corporate%']);
                             });
                      })
                      ->orWhereHas('portfolioItems', function ($pq) {
                          $pq->whereRaw('LOWER(category) LIKE ?', ['%corporate%']);
                      });
                });
            } elseif (in_array($subRoleFilter, ['singer', 'musician'], true)) {
                $query->whereIn('sub_role', ['singer', 'musician']);
            } elseif (in_array($subRoleFilter, ['school', 'institution'], true)) {
                $query->whereIn('sub_role', ['institution', 'school']);
            } elseif (in_array($subRoleFilter, ['komunitas', 'community'], true)) {
                $query->where('sub_role', 'community');
            } else {
                $query->where('sub_role', $filters['sub_role']);
            }
        }

        // 3. Region Filter (parameterized LIKE so 'Jakarta' matches 'Jakarta Selatan')
        if (!empty($filters['region'])) {
            $escapedRegion = str_replace(['\\', '%', '_'], ['\\\\', '\\%', '\\_'], trim((string) $filters['region']));
            $query->whereHas('addresses', function ($q) use ($escapedRegion) {
                $q->where('is_default', true)
                  ->where(function ($aq) use ($escapedRegion) {
                      $aq->where('city', 'like', "%{$escapedRegion}%")
                         ->orWhere('province', 'like', "%{$escapedRegion}%");
                  });
            });
        }

        // Add counts for ranking and total reviews display
        $now = now();
        $query->withCount([
            'marketplaceReviews as total_marketplace_reviews_count',
            'portfolioItems as portfolio_items_count',
            'opportunityReviewsReceived as total_contract_reviews_count' => function ($q) use ($now) {
                $q->where(function ($dq) {
                    $dq->where('dispute_status', '!=', 'removed')->orWhereNull('dispute_status');
                })->where(function ($dir) {
                    $dir->where('review_direction', 'client_to_creator')->orWhereNull('review_direction');
                })->where(function ($rev) use ($now) {
                    $rev->where('is_revealed', true)->orWhereNull('is_revealed')->orWhere('reveal_at', '<=', $now);
                });
            },
            'marketplaceReviews as positive_marketplace_reviews_count' => function ($q) {
                $q->where('marketplace_reviews.rating', '>', 4);
            },
        ]);

        // Completed verified contracts count (elevates creators even when client didn't submit a rating)
        $query->addSelect([
            'completed_contracts_count' => \Illuminate\Support\Facades\DB::table('job_contracts')
                ->selectRaw('count(*)')
                ->whereColumn('job_contracts.creator_id', 'users.id')
                ->where('job_contracts.work_status', 'completed'),
        ]);

        // Total non-cancelled contracts count (for real completion_rate metric)
        $query->addSelect([
            'total_contracts_count' => \Illuminate\Support\Facades\DB::table('job_contracts')
                ->selectRaw('count(*)')
                ->whereColumn('job_contracts.creator_id', 'users.id'),
        ]);

        // Positive Contract Reviews (excludes removed/disputed & unrevealed blind reviews, only client_to_creator)
        $query->addSelect([
            'positive_contract_reviews_count' => \App\Models\OpportunityReview::selectRaw('count(*)')
                ->whereColumn('creator_id', 'users.id')
                ->where('opportunity_reviews.rating', '>', 4)
                ->where(function ($dq) {
                    $dq->where('opportunity_reviews.dispute_status', '!=', 'removed')
                       ->orWhereNull('opportunity_reviews.dispute_status');
                })
                ->where(function ($dir) {
                    $dir->where('opportunity_reviews.review_direction', 'client_to_creator')
                        ->orWhereNull('opportunity_reviews.review_direction');
                })
                ->where(function ($rev) use ($now) {
                    $rev->where('opportunity_reviews.is_revealed', true)
                        ->orWhereNull('opportunity_reviews.is_revealed')
                        ->orWhere('opportunity_reviews.reveal_at', '<=', $now);
                })
                ->whereExists(function ($sq) {
                    $sq->select(\Illuminate\Support\Facades\DB::raw(1))
                       ->from('job_contracts')
                       ->whereColumn('job_contracts.opportunity_id', 'opportunity_reviews.opportunity_id')
                       ->whereColumn('job_contracts.creator_id', 'users.id')
                       ->where('job_contracts.work_status', 'completed');
                }),
        ]);

        // Rating average fallback (only visible, non-removed client_to_creator reviews)
        $query->addSelect([
            'rating' => \App\Models\OpportunityReview::selectRaw('COALESCE(avg(opportunity_reviews.rating), 0)')
                ->whereColumn('creator_id', 'users.id')
                ->where(function ($dq) {
                    $dq->where('opportunity_reviews.dispute_status', '!=', 'removed')
                       ->orWhereNull('opportunity_reviews.dispute_status');
                })
                ->where(function ($dir) {
                    $dir->where('opportunity_reviews.review_direction', 'client_to_creator')
                        ->orWhereNull('opportunity_reviews.review_direction');
                })
                ->where(function ($rev) use ($now) {
                    $rev->where('opportunity_reviews.is_revealed', true)
                        ->orWhereNull('opportunity_reviews.is_revealed')
                        ->orWhere('opportunity_reviews.reveal_at', '<=', $now);
                }),
        ]);

        // Optional filter: Rising Talent (newbies with portfolio who have <= 2 completed contracts)
        if (!empty($filters['rising_only'])) {
            $query->whereHas('portfolioItems')
                ->whereRaw(
                    '(SELECT count(*) FROM job_contracts WHERE job_contracts.creator_id = users.id AND job_contracts.work_status = ?) <= 2',
                    ['completed']
                );
        }

        // Multi-factor deterministic ranking:
        // Preserves primary hierarchy (performance_boost -> marketplace reviews -> contract reviews),
        // while elevating unrated completed contracts, verified creators, and newbie portfolio momentum.
        $recentThreshold = now()->subDays(30)->toDateTimeString();
        if (!empty($filters['rising_only'])) {
            $query->orderByRaw(
                '((SELECT count(*) FROM job_contracts WHERE job_contracts.creator_id = users.id AND job_contracts.work_status = ?) * 3)'
                . ' + (CASE WHEN (SELECT count(*) FROM portfolio_items WHERE portfolio_items.user_id = users.id) >= 5 THEN 5 ELSE (SELECT count(*) FROM portfolio_items WHERE portfolio_items.user_id = users.id) END * 2)'
                . ' + (CASE WHEN users.is_verified = true THEN 3 ELSE 0 END)'
                . ' + (CASE WHEN users.created_at >= ? THEN 2 ELSE 0 END)'
                . ' DESC',
                ['completed', $recentThreshold]
            );
        } else {
            $query->orderBy('users.performance_boost', 'desc')
                  ->orderBy('positive_marketplace_reviews_count', 'desc')
                  ->orderBy('positive_contract_reviews_count', 'desc')
                  ->orderByRaw(
                      '((SELECT count(*) FROM job_contracts WHERE job_contracts.creator_id = users.id AND job_contracts.work_status = ?) * 5)'
                      . ' + (CASE WHEN (SELECT count(*) FROM portfolio_items WHERE portfolio_items.user_id = users.id) >= 5 THEN 5 ELSE (SELECT count(*) FROM portfolio_items WHERE portfolio_items.user_id = users.id) END * 1.5)'
                      . ' + (CASE WHEN users.is_verified = true THEN 2 ELSE 0 END)'
                      . ' + (CASE WHEN (SELECT count(*) FROM job_contracts WHERE job_contracts.creator_id = users.id AND job_contracts.work_status = ?) = 0 AND (SELECT count(*) FROM portfolio_items WHERE portfolio_items.user_id = users.id) >= 1 AND users.created_at >= ? THEN 2 ELSE 0 END)'
                      . ' DESC',
                      ['completed', 'completed', $recentThreshold]
                  );
        }
        $query->orderBy('rating', 'desc')
              ->orderBy('id', 'asc');

        // 4. Availability Filter
        if (!empty($filters['start_date']) && !empty($filters['end_date'])) {
            $startDate = Carbon::parse($filters['start_date']);
            $endDate = Carbon::parse($filters['end_date']);

            // FALSE POSITIVE SAFE PRE-FILTER:
            // Eliminate creators who we can definitively prove are unavailable.
            // A creator is unavailable if their `max_work_capacity` is 0 and they do NOT have 
            // any schedules in the requested date range that sets them to be available.
            // (Note: To be completely false-positive safe, we only exclude if max_capacity = 0 AND no schedules exist).
            $query->where(function ($q) use ($startDate, $endDate) {
                $q->where('max_work_capacity', '>', 0)
                  ->orWhereExists(function ($sq) use ($startDate, $endDate) {
                      $sq->select(\Illuminate\Support\Facades\DB::raw(1))
                         ->from('creator_capacity_schedules')
                         ->whereColumn('creator_capacity_schedules.creator_id', 'users.id')
                         ->whereDate('date', '>=', $startDate->format('Y-m-d'))
                         ->whereDate('date', '<=', $endDate->format('Y-m-d'))
                         ->where('is_unavailable', false);
                  });
            });

            $availableCreators = collect();
            $offset = 0;
            $batchSize = $perPage * 2; // Fetch twice the perPage to reduce query roundtrips
            $targetOffset = ($page - 1) * $perPage;
            $collectedForPreviousPages = 0;

            // Total base creators (ignores availability) - allows metadata to be created without 
            // evaluating availability for the entire database.
            $totalBaseCreators = $query->count();

            while ($availableCreators->count() < $perPage) {
                // Fetch batch
                $batch = (clone $query)->offset($offset)->limit($batchSize)->get();

                if ($batch->isEmpty()) {
                    break;
                }

                foreach ($batch as $creator) {
                    try {
                        $availability = $this->availabilityService->validateDateRangeCapacity($creator, $startDate, $endDate);
                        $isAvailable = $availability['available'] ?? true;
                    } catch (\Exception $e) {
                        $isAvailable = false;
                    }

                    if ($isAvailable) {
                        if ($collectedForPreviousPages < $targetOffset) {
                            $collectedForPreviousPages++;
                        } else {
                            $availableCreators->push($creator);
                            if ($availableCreators->count() >= $perPage) {
                                break;
                            }
                        }
                    }
                }

                $offset += $batchSize;
            }

            return new LengthAwarePaginator(
                $availableCreators,
                $totalBaseCreators,
                $perPage,
                $page
            );
        }

        return $query->paginate($perPage, ['*'], 'page', $page);
    }
}
