<?php

namespace App\Services;

use App\Enums\CreatorSubRole;
use App\Models\CreatorService;
use App\Models\JobContract;
use App\Models\OpportunityApplication;
use App\Models\OpportunityReview;
use App\Models\PortfolioItem;
use App\Models\User;
use App\Models\WalletTransaction;
use Carbon\Carbon;

class VideographerDashboardService
{
    public function isVideographer(?User $user): bool
    {
        if (!$user) {
            return false;
        }

        $rawSubRole = $user->sub_role;
        $slug = $rawSubRole instanceof CreatorSubRole
            ? $rawSubRole->value
            : strtolower(trim((string) $rawSubRole));

        return in_array($slug, ['videographer', 'videografer', 'videografi', 'video'], true);
    }

    /**
     * Compute 100% real database-backed Production Suite workspace for a Videographer.
     *
     * @return array<string, mixed>
     */
    public function getWorkspaceForUser(User $user): array
    {
        $userId = (string) $user->id;
        $now = Carbon::now();
        $today = Carbon::today();

        $contracts = JobContract::with('client:id,name,username,avatar_url')
            ->where('creator_id', $userId)
            ->orderByRaw('CASE WHEN scheduled_start_date IS NULL THEN 1 ELSE 0 END, scheduled_start_date ASC')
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

        $escrowHeldAmount = (float) $upcomingContracts->sum(fn (JobContract $c) => (float) ($c->escrow_amount ?? 0));

        // Monthly income from completed wallet credits or completed contracts this month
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

        // Upcoming shoots (Call Sheet) with H-X countdown — prioritize today/upcoming dates first
        $nearestShootDays = null;
        $orderedUpcomingContracts = $upcomingContracts->sortBy(function (JobContract $c) use ($today) {
            if (!$c->scheduled_start_date) {
                return [2, PHP_INT_MAX];
            }
            $diff = (int) $today->diffInDays($c->scheduled_start_date->copy()->startOfDay(), false);
            return $diff >= 0 ? [0, $diff] : [1, abs($diff)];
        })->values();

        $upcomingShoots = $orderedUpcomingContracts->take(6)->map(function (JobContract $c) use ($today, &$nearestShootDays) {
            $ws = $c->work_status instanceof \BackedEnum ? $c->work_status->value : strtolower((string) $c->work_status);
            $ps = $c->payment_status instanceof \BackedEnum ? $c->payment_status->value : strtolower((string) ($c->payment_status ?? 'unpaid'));

            $daysRemaining = null;
            $countdownLabel = 'Jadwal Fleksibel';
            if ($c->scheduled_start_date) {
                $shootDay = $c->scheduled_start_date->copy()->startOfDay();
                $daysRemaining = (int) $today->diffInDays($shootDay, false);
                if ($daysRemaining > 0) {
                    $countdownLabel = 'H-' . $daysRemaining;
                    if ($nearestShootDays === null || $daysRemaining < $nearestShootDays) {
                        $nearestShootDays = $daysRemaining;
                    }
                } elseif ($daysRemaining === 0) {
                    $countdownLabel = 'Hari Ini';
                    $nearestShootDays = 0;
                } else {
                    $countdownLabel = $ws === 'in_progress' ? 'Sedang Syuting' : 'Lewat H+' . abs($daysRemaining);
                }
            }

            return [
                'id' => (string) $c->id,
                'opportunity_id' => $c->opportunity_id ? (string) $c->opportunity_id : null,
                'title' => (string) $c->title,
                'client_name' => (string) ($c->client?->name ?? 'Klien Kreavana'),
                'scheduled_start_date' => $c->scheduled_start_date?->toDateString(),
                'scheduled_end_date' => $c->scheduled_end_date?->toDateString(),
                'days_remaining' => $daysRemaining,
                'countdown_label' => $countdownLabel,
                'work_status' => $ws,
                'payment_status' => $ps,
                'escrow_amount' => (float) ($c->escrow_amount ?? 0),
                'agreed_price' => (float) ($c->agreed_price ?? 0),
            ];
        })->values()->all();

        // 4-stage Video Post-Production Pipeline from approved opportunity_applications
        $approvedApps = OpportunityApplication::with('opportunity:id,title,location,event_date,status')
            ->where('creator_id', $userId)
            ->where('status', 'approved')
            ->latest()
            ->get();

        $postProductionPipeline = [];
        foreach ($approvedApps as $app) {
            $ws = strtolower((string) ($app->worker_status ?? 'assigned'));
            if ($ws === 'completed') {
                continue;
            }
            $progress = max(0, min(100, (int) ($app->worker_progress ?? 0)));
            $deliverables = is_array($app->submitted_deliverables) ? $app->submitted_deliverables : [];

            $stageLabel = match (true) {
                $ws === 'submitted' || $progress >= 90 || !empty($deliverables) => 'Final Render / Review Klien',
                $progress >= 60 => 'Color Grading & Audio Mix',
                $progress >= 25 || $ws === 'in_progress' => 'Assembly & Rough Cut',
                default => 'Pra-Produksi / Syuting',
            };

            $postProductionPipeline[] = [
                'application_id' => (string) $app->id,
                'opportunity_id' => (string) $app->opportunity_id,
                'title' => (string) ($app->opportunity?->title ?? 'Produksi Video'),
                'location' => (string) ($app->opportunity?->location ?? ''),
                'event_date' => $app->opportunity?->event_date ? (string) $app->opportunity->event_date : null,
                'worker_status' => $ws,
                'worker_progress' => $progress,
                'stage_label' => $stageLabel,
                'deliverables_count' => count($deliverables),
                'payment_status' => (string) ($app->payment_status ?? 'unpaid'),
            ];
        }

        // Fallback active editing contracts not covered by applications
        $coveredOppIds = collect($postProductionPipeline)->pluck('opportunity_id')->filter()->all();
        foreach ($contracts as $c) {
            $ws = $c->work_status instanceof \BackedEnum ? $c->work_status->value : strtolower((string) $c->work_status);
            if (!in_array($ws, $editingStatuses, true)) {
                continue;
            }
            if ($c->opportunity_id && in_array((string) $c->opportunity_id, $coveredOppIds, true)) {
                continue;
            }
            $progress = match ($ws) {
                'submitted', 'review' => 92,
                'revision' => 75,
                default => 45,
            };
            $stageLabel = match ($ws) {
                'submitted', 'review' => 'Final Render / Review Klien',
                'revision' => 'Color Grading & Audio Mix',
                default => 'Assembly & Rough Cut',
            };

            $postProductionPipeline[] = [
                'application_id' => null,
                'contract_id' => (string) $c->id,
                'opportunity_id' => $c->opportunity_id ? (string) $c->opportunity_id : null,
                'title' => (string) $c->title,
                'location' => '',
                'event_date' => $c->scheduled_start_date?->toDateString(),
                'worker_status' => $ws,
                'worker_progress' => $progress,
                'stage_label' => $stageLabel,
                'deliverables_count' => 0,
                'payment_status' => (string) ($c->payment_status ?? 'unpaid'),
            ];
        }

        // Showreel & active video packages
        $portfolioQuery = PortfolioItem::where('user_id', $userId);
        $showreelCount = (clone $portfolioQuery)->count();
        $recentShowreel = (clone $portfolioQuery)
            ->orderBy('sort_order', 'asc')
            ->latest()
            ->take(6)
            ->get(['id', 'title', 'category', 'image_url'])
            ->map(fn (PortfolioItem $p) => [
                'id' => (string) $p->id,
                'title' => (string) $p->title,
                'category' => (string) ($p->category ?? 'Videografi'),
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
        $reviewsCount = (clone $reviewsQuery)->count();
        $avgRating = $reviewsCount > 0 ? round((float) (clone $reviewsQuery)->avg('rating'), 2) : 0.0;

        // Cloud storage quota (MinIO/S3 — never consumes device internal storage)
        $usedBytes = max(0, (int) ($user->used_storage_bytes ?? 0));
        $tierLimits = [
            'basic' => 512 * 1024 * 1024,
            'plus' => 3 * 1024 * 1024 * 1024,
            'pro' => 10 * 1024 * 1024 * 1024,
            'super' => 20 * 1024 * 1024 * 1024,
        ];
        $subTier = strtolower((string) ($user->subscription_tier ?? 'basic'));
        $maxBytes = $tierLimits[$subTier] ?? $tierLimits['basic'];
        $storagePct = $maxBytes > 0 ? min(100.0, round(($usedBytes / $maxBytes) * 100, 1)) : 0.0;

        $monthlyIncomeInt = (int) round($monthlyIncome);
        $escrowInt = (int) round($escrowHeldAmount);

        return [
            'summary' => [
                'upcoming_shoots_count' => $upcomingContracts->count(),
                'next_shoot_countdown_days' => $nearestShootDays,
                'post_production_count' => count($postProductionPipeline),
                'showreel_count' => $showreelCount,
                'active_packages_count' => $activePackagesCount,
                'monthly_income_raw' => $monthlyIncomeInt,
                'monthly_income' => 'Rp ' . number_format($monthlyIncomeInt, 0, ',', '.'),
                'escrow_held_amount' => $escrowInt,
                'escrow_held_formatted' => 'Rp ' . number_format($escrowInt, 0, ',', '.'),
                'completed_projects_count' => $completedContractsCount,
                'avg_rating' => $avgRating,
                'reviews_count' => $reviewsCount,
                'used_storage_bytes' => $usedBytes,
                'max_storage_bytes' => $maxBytes,
                'storage_percent' => $storagePct,
            ],
            'upcoming_shoots' => $upcomingShoots,
            'post_production_pipeline' => array_slice($postProductionPipeline, 0, 6),
            'recent_showreel' => $recentShowreel,
            'studio_profile' => [
                'video_gear' => is_array($user->video_gear) ? array_values($user->video_gear) : [],
                'video_capabilities' => is_array($user->video_capabilities) ? array_values($user->video_capabilities) : [],
                'video_niches' => is_array($user->video_niches) ? array_values($user->video_niches) : [],
                'video_service_areas' => is_array($user->video_service_areas) ? array_values($user->video_service_areas) : [],
            ],
        ];
    }
}
