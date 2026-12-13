<?php

namespace App\Services;

use App\Enums\CreatorSubRole;
use App\Models\CreatorCapacitySchedule;
use App\Models\CreatorService;
use App\Models\JobContract;
use App\Models\OpportunityApplication;
use App\Models\OpportunityReview;
use App\Models\PortfolioItem;
use App\Models\User;
use App\Models\WalletTransaction;
use Carbon\Carbon;

class PhotographerDashboardService
{
    public function isPhotographer(?User $user): bool
    {
        if (!$user) {
            return false;
        }

        $rawSubRole = $user->sub_role;
        $slug = $rawSubRole instanceof CreatorSubRole
            ? $rawSubRole->value
            : strtolower(trim((string) $rawSubRole));

        return in_array($slug, ['photographer', 'fotografer', 'fotografi', 'foto'], true);
    }

    /**
     * Compute 100% real database-backed dashboard workspace metrics for a Photographer.
     *
     * @return array<string, mixed>
     */
    public function getWorkspaceForUser(User $user): array
    {
        $userId = (string) $user->id;
        $now = Carbon::now();

        $contracts = JobContract::with('client:id,name,username,avatar_url')
            ->where('creator_id', $userId)
            ->orderBy('scheduled_start_date', 'asc')
            ->get();

        $activeWorkStatuses = ['pending', 'scheduled', 'in_progress', 'submitted', 'review', 'revision'];
        $editingStatuses = ['in_progress', 'submitted', 'review', 'revision'];

        $upcomingContracts = $contracts->filter(function (JobContract $c) use ($activeWorkStatuses) {
            $cs = $c->contract_status instanceof \BackedEnum ? $c->contract_status->value : strtolower((string) $c->contract_status);
            $ws = $c->work_status instanceof \BackedEnum ? $c->work_status->value : strtolower((string) $c->work_status);
            return !in_array($cs, ['cancelled', 'rejected'], true) && in_array($ws, $activeWorkStatuses, true);
        });

        $completedContractsCount = $contracts->filter(function (JobContract $c) {
            $ws = $c->work_status instanceof \BackedEnum ? $c->work_status->value : strtolower((string) $c->work_status);
            return $ws === 'completed';
        })->count();

        $escrowHeldAmount = (float) $upcomingContracts->sum(function (JobContract $c) {
            return (float) ($c->escrow_amount ?? 0);
        });

        // Monthly income from completed wallet payouts / job payments in current month
        $monthlyIncome = (float) WalletTransaction::where('user_id', $userId)
            ->where('type', 'credit')
            ->where('created_at', '>=', $now->copy()->startOfMonth())
            ->sum('amount');

        if ($monthlyIncome <= 0) {
            $monthlyIncome = (float) $contracts->filter(function (JobContract $c) use ($now) {
                $ws = $c->work_status instanceof \BackedEnum ? $c->work_status->value : strtolower((string) $c->work_status);
                return $ws === 'completed' && $c->updated_at && $c->updated_at->gte($now->copy()->startOfMonth());
            })->sum('agreed_price');
        }

        // Approved opportunity applications for post-production pipeline
        $approvedApps = OpportunityApplication::with('opportunity:id,title,location,event_date,status')
            ->where('creator_id', $userId)
            ->where('status', 'approved')
            ->latest()
            ->get();

        $postProductionQueue = [];
        foreach ($approvedApps as $app) {
            $ws = strtolower((string) ($app->worker_status ?? 'assigned'));
            if ($ws === 'completed') {
                continue;
            }
            $progress = (int) ($app->worker_progress ?? 0);
            $deliverables = is_array($app->submitted_deliverables) ? $app->submitted_deliverables : [];

            $stageLabel = match (true) {
                $ws === 'submitted' => 'Menunggu ACC Klien',
                $progress >= 75 || !empty($deliverables) => 'Siap Kirim Hasil',
                $progress >= 30 || $ws === 'in_progress' => 'Editing & Retouching',
                default => 'Seleksi RAW / Persiapan',
            };

            $postProductionQueue[] = [
                'application_id' => (string) $app->id,
                'opportunity_id' => (string) $app->opportunity_id,
                'title' => (string) ($app->opportunity?->title ?? 'Sesi Pemotretan'),
                'location' => (string) ($app->opportunity?->location ?? ''),
                'event_date' => $app->opportunity?->event_date ? (string) $app->opportunity->event_date : null,
                'worker_status' => $ws,
                'worker_progress' => max(0, min(100, $progress)),
                'stage_label' => $stageLabel,
                'deliverables_count' => count($deliverables),
                'payment_status' => (string) ($app->payment_status ?? 'unpaid'),
            ];
        }

        // Fallback to contracts in editing status not already represented by opportunity_applications
        $coveredOppIds = collect($postProductionQueue)->pluck('opportunity_id')->filter()->all();
        foreach ($contracts as $c) {
            $ws = $c->work_status instanceof \BackedEnum ? $c->work_status->value : strtolower((string) $c->work_status);
            if (!in_array($ws, $editingStatuses, true)) {
                continue;
            }
            if ($c->opportunity_id && in_array((string) $c->opportunity_id, $coveredOppIds, true)) {
                continue;
            }
            $postProductionQueue[] = [
                'application_id' => null,
                'contract_id' => (string) $c->id,
                'opportunity_id' => $c->opportunity_id ? (string) $c->opportunity_id : null,
                'title' => (string) $c->title,
                'location' => '',
                'event_date' => $c->scheduled_start_date?->toDateString(),
                'worker_status' => $ws,
                'worker_progress' => $ws === 'submitted' || $ws === 'review' ? 90 : 50,
                'stage_label' => $ws === 'submitted' || $ws === 'review' ? 'Menunggu ACC Klien' : 'Editing & Retouching',
                'deliverables_count' => 0,
                'payment_status' => (string) ($c->payment_status ?? 'unpaid'),
            ];
        }

        // Upcoming shoots list
        $upcomingShoots = $upcomingContracts->take(6)->map(function (JobContract $c) {
            $ws = $c->work_status instanceof \BackedEnum ? $c->work_status->value : strtolower((string) $c->work_status);
            $ps = $c->payment_status instanceof \BackedEnum ? $c->payment_status->value : strtolower((string) ($c->payment_status ?? 'unpaid'));
            return [
                'id' => (string) $c->id,
                'opportunity_id' => $c->opportunity_id ? (string) $c->opportunity_id : null,
                'title' => (string) $c->title,
                'client_name' => (string) ($c->client?->name ?? 'Klien Kreavana'),
                'scheduled_start_date' => $c->scheduled_start_date?->toDateString(),
                'scheduled_end_date' => $c->scheduled_end_date?->toDateString(),
                'work_status' => $ws,
                'payment_status' => $ps,
                'escrow_amount' => (float) ($c->escrow_amount ?? 0),
                'agreed_price' => (float) ($c->agreed_price ?? 0),
            ];
        })->values()->all();

        // Weekend availability for next 2 weekends (4 weekend days: Sat/Sun)
        $weekendDays = [];
        $cursor = $now->copy()->startOfDay();
        for ($i = 0; $i < 21 && count($weekendDays) < 4; $i++) {
            $d = $cursor->copy()->addDays($i);
            if ($d->isSaturday() || $d->isSunday()) {
                $weekendDays[] = $d;
            }
        }
        $dateStrings = array_map(fn (Carbon $d) => $d->toDateString(), $weekendDays);
        $schedulesByDate = CreatorCapacitySchedule::where('creator_id', $userId)
            ->whereIn('date', $dateStrings)
            ->get()
            ->keyBy(fn (CreatorCapacitySchedule $s) => $s->date instanceof Carbon ? $s->date->toDateString() : (string) $s->date);

        $defaultMaxCapacity = max(1, (int) ($user->max_work_capacity ?? 1));
        $weekendAvailability = [];
        foreach ($weekendDays as $d) {
            $dateStr = $d->toDateString();
            $schedule = $schedulesByDate->get($dateStr);
            $dayBookings = $upcomingContracts->filter(function (JobContract $c) use ($d) {
                if (!$c->scheduled_start_date) {
                    return false;
                }
                $start = $c->scheduled_start_date->copy()->startOfDay();
                $end = ($c->scheduled_end_date ?? $c->scheduled_start_date)->copy()->endOfDay();
                return $d->between($start, $end);
            })->count();

            $isBlocked = $schedule ? (bool) $schedule->is_unavailable : false;
            $cap = $schedule && $schedule->max_capacity !== null ? (int) $schedule->max_capacity : $defaultMaxCapacity;

            $status = 'available';
            if ($isBlocked) {
                $status = 'blocked';
            } elseif ($dayBookings >= $cap && $cap > 0) {
                $status = 'full';
            } elseif ($dayBookings > 0) {
                $status = 'booked';
            }

            $dayName = $d->isSaturday() ? 'Sabtu' : 'Minggu';
            $weekendAvailability[] = [
                'date' => $dateStr,
                'day_label' => $dayName . ', ' . $d->format('d M'),
                'status' => $status,
                'bookings_count' => $dayBookings,
                'max_capacity' => $cap,
            ];
        }

        // Portfolio items & active photography packages
        $portfolioQuery = PortfolioItem::where('user_id', $userId);
        $portfolioCount = (clone $portfolioQuery)->count();
        $recentPortfolio = (clone $portfolioQuery)
            ->orderBy('sort_order', 'asc')
            ->latest()
            ->take(6)
            ->get(['id', 'title', 'category', 'image_url'])
            ->map(fn (PortfolioItem $p) => [
                'id' => (string) $p->id,
                'title' => (string) $p->title,
                'category' => (string) ($p->category ?? 'Fotografi'),
                'image_url' => $p->image_url,
            ])
            ->values()
            ->all();

        $activePackagesCount = CreatorService::where('creator_id', $userId)
            ->where('status', 'active')
            ->count();

        // Reviews summary (visible, non-removed client_to_creator reviews)
        $reviewsQuery = OpportunityReview::where('creator_id', $userId)
            ->where(function ($dq) {
                $dq->where('dispute_status', '!=', 'removed')->orWhereNull('dispute_status');
            })
            ->where(function ($dir) {
                $dir->where('review_direction', 'client_to_creator')->orWhereNull('review_direction');
            })
            ->where(function ($rev) use ($now) {
                $rev->where('is_revealed', true)
                    ->orWhereNull('is_revealed')
                    ->orWhere('reveal_at', '<=', $now);
            });

        $totalReviews = (clone $reviewsQuery)->count();
        $avgRating = $totalReviews > 0 ? round((float) (clone $reviewsQuery)->avg('rating'), 1) : 0.0;

        // Storage usage
        $usedStorageBytes = (int) ($user->used_storage_bytes ?? 0);
        $storageLimitBytes = method_exists($user, 'getStorageLimitBytes')
            ? (int) $user->getStorageLimitBytes()
            : 536870912; // 512MB fallback
        $storagePercent = $storageLimitBytes > 0
            ? min(100, (int) round(($usedStorageBytes / $storageLimitBytes) * 100))
            : 0;

        return [
            'summary' => [
                'upcoming_shoots_count' => $upcomingContracts->count(),
                'editing_queue_count' => count($postProductionQueue),
                'portfolio_count' => $portfolioCount,
                'active_packages_count' => $activePackagesCount,
                'completed_shoots_count' => $completedContractsCount,
                'escrow_held_amount' => $escrowHeldAmount,
                'monthly_income_amount' => $monthlyIncome,
                'monthly_income' => 'Rp ' . number_format($monthlyIncome, 0, ',', '.'),
                'escrow_held_formatted' => 'Rp ' . number_format($escrowHeldAmount, 0, ',', '.'),
                'average_rating' => $avgRating,
                'total_reviews' => $totalReviews,
                'used_storage_bytes' => $usedStorageBytes,
                'storage_limit_bytes' => $storageLimitBytes,
                'storage_usage_percent' => $storagePercent,
            ],
            'upcoming_shoots' => $upcomingShoots,
            'post_production_queue' => array_slice($postProductionQueue, 0, 6),
            'weekend_availability' => $weekendAvailability,
            'recent_portfolio' => $recentPortfolio,
            'studio_profile' => [
                'photography_gear' => is_array($user->photography_gear) ? array_values($user->photography_gear) : [],
                'photography_niches' => is_array($user->photography_niches) ? array_values($user->photography_niches) : [],
                'photography_service_areas' => is_array($user->photography_service_areas) ? array_values($user->photography_service_areas) : [],
            ],
        ];
    }
}
