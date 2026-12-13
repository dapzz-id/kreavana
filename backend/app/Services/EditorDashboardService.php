<?php

namespace App\Services;

use App\Enums\CreatorSubRole;
use App\Models\CreatorService;
use App\Models\JobContract;
use App\Models\OpportunityApplication;
use App\Models\PortfolioItem;
use App\Models\User;
use App\Models\WalletTransaction;
use Carbon\Carbon;

class EditorDashboardService
{
    public function isEditor(?User $user): bool
    {
        if (!$user) {
            return false;
        }

        $rawSubRole = $user->sub_role;
        $slug = $rawSubRole instanceof CreatorSubRole
            ? $rawSubRole->value
            : strtolower(trim((string) $rawSubRole));

        return in_array($slug, ['editor', 'video_editor', 'photo_editor', 'audio_editor', 'colorist', 'retoucher'], true);
    }

    /**
     * Compute 100% database-backed Post-Production & Editing Suite workspace:
     * active editing queue sorted by nearest SLA deadline, revision count,
     * 4-stage editing pipeline, delivered history, cloud footage quota, & studio profile.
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
            ->latest()
            ->get();

        $activeWorkStatuses = ['pending', 'scheduled', 'in_progress', 'submitted', 'review', 'revision'];

        $activeContracts = $contracts->filter(function (JobContract $c) use ($activeWorkStatuses) {
            $cs = $c->contract_status instanceof \BackedEnum ? $c->contract_status->value : strtolower((string) $c->contract_status);
            $ws = $c->work_status instanceof \BackedEnum ? $c->work_status->value : strtolower((string) $c->work_status);
            return !in_array($cs, ['cancelled', 'rejected'], true) && in_array($ws, $activeWorkStatuses, true);
        });

        $completedContractsCount = $contracts->filter(function (JobContract $c) {
            $ws = $c->work_status instanceof \BackedEnum ? $c->work_status->value : strtolower((string) $c->work_status);
            return $ws === 'completed';
        })->count();

        $escrowHeldAmount = (float) $activeContracts->sum(fn (JobContract $c) => (float) ($c->escrow_amount ?? 0));

        // Monthly income from wallet credits or completed contracts this month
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

        // Approved opportunity applications
        $approvedApps = OpportunityApplication::with('opportunity:id,title,deadline,event_date,status')
            ->where('creator_id', $userId)
            ->where('status', 'approved')
            ->latest()
            ->get();

        $editingQueue = [];
        $deliveredHistory = [];
        $revisionsPendingCount = 0;

        $computeCountdown = static function ($rawDate) use ($today): array {
            if (!$rawDate) {
                return ['days' => null, 'label' => 'Fleksibel'];
            }
            try {
                $targetDay = Carbon::parse($rawDate)->startOfDay();
                $days = (int) $today->diffInDays($targetDay, false);
                if ($days > 0) {
                    return ['days' => $days, 'label' => 'H-' . $days];
                }
                if ($days === 0) {
                    return ['days' => 0, 'label' => 'Hari Ini'];
                }
                return ['days' => $days, 'label' => 'Lewat H+' . abs($days)];
            } catch (\Throwable) {
                return ['days' => null, 'label' => 'Fleksibel'];
            }
        };

        foreach ($approvedApps as $app) {
            $ws = strtolower((string) ($app->worker_status ?? 'assigned'));
            $progress = max(0, min(100, (int) ($app->worker_progress ?? 0)));
            $deliverables = is_array($app->submitted_deliverables) ? $app->submitted_deliverables : [];
            $rawDeadline = $app->opportunity?->deadline ?? $app->opportunity?->event_date;
            $cd = $computeCountdown($rawDeadline);

            $needsRevision = $ws === 'revision';
            if ($needsRevision) {
                $revisionsPendingCount++;
            }

            $stageLabel = match (true) {
                $ws === 'completed' => 'Disetujui Klien',
                $needsRevision => 'Perlu Revisi Klien',
                $ws === 'submitted' || $progress >= 90 || !empty($deliverables) => 'Review Klien / Final Export',
                $progress >= 60 => 'Color Grading & Finishing',
                $progress >= 25 || $ws === 'in_progress' => 'Rough Cut / Base Retouch',
                default => 'Ingest & Proxy / Seleksi File',
            };

            $entry = [
                'application_id' => (string) $app->id,
                'opportunity_id' => (string) $app->opportunity_id,
                'title' => (string) ($app->opportunity?->title ?? 'Proyek Editing'),
                'client_name' => 'Klien Kreavana',
                'deadline' => $rawDeadline ? (string) $rawDeadline : null,
                'days_remaining' => $cd['days'],
                'countdown_label' => $cd['label'],
                'worker_status' => $ws,
                'worker_progress' => $ws === 'completed' ? 100 : $progress,
                'stage_label' => $stageLabel,
                'needs_revision' => $needsRevision,
                'deliverables_count' => count($deliverables),
                'payment_status' => (string) ($app->payment_status ?? 'unpaid'),
            ];

            if ($ws === 'completed' || $ws === 'submitted') {
                $deliveredHistory[] = $entry;
                if ($ws === 'submitted') {
                    $editingQueue[] = $entry;
                }
            } else {
                $editingQueue[] = $entry;
            }
        }

        // Merge standalone JobContracts not already represented by opportunity_applications
        $coveredOppIds = collect(array_merge($editingQueue, $deliveredHistory))
            ->pluck('opportunity_id')
            ->filter()
            ->all();

        foreach ($contracts as $c) {
            $cs = $c->contract_status instanceof \BackedEnum ? $c->contract_status->value : strtolower((string) $c->contract_status);
            if (in_array($cs, ['cancelled', 'rejected'], true)) {
                continue;
            }
            if ($c->opportunity_id && in_array((string) $c->opportunity_id, $coveredOppIds, true)) {
                continue;
            }
            $ws = $c->work_status instanceof \BackedEnum ? $c->work_status->value : strtolower((string) $c->work_status);
            $ps = $c->payment_status instanceof \BackedEnum ? $c->payment_status->value : strtolower((string) ($c->payment_status ?? 'unpaid'));
            $rawDeadline = $c->scheduled_end_date ?? $c->scheduled_start_date;
            $cd = $computeCountdown($rawDeadline);

            $needsRevision = $ws === 'revision';
            if ($needsRevision) {
                $revisionsPendingCount++;
            }

            $progress = match ($ws) {
                'completed' => 100,
                'submitted', 'review' => 92,
                'revision' => 70,
                'in_progress' => 50,
                default => 15,
            };

            $stageLabel = match ($ws) {
                'completed' => 'Disetujui Klien',
                'revision' => 'Perlu Revisi Klien',
                'submitted', 'review' => 'Review Klien / Final Export',
                'in_progress' => 'Rough Cut / Base Retouch',
                default => 'Ingest & Proxy / Seleksi File',
            };

            $entry = [
                'application_id' => null,
                'contract_id' => (string) $c->id,
                'opportunity_id' => $c->opportunity_id ? (string) $c->opportunity_id : null,
                'title' => (string) $c->title,
                'client_name' => (string) ($c->client?->name ?? 'Klien Kreavana'),
                'deadline' => $rawDeadline?->toDateString(),
                'days_remaining' => $cd['days'],
                'countdown_label' => $cd['label'],
                'worker_status' => $ws,
                'worker_progress' => $progress,
                'stage_label' => $stageLabel,
                'needs_revision' => $needsRevision,
                'deliverables_count' => 0,
                'payment_status' => $ps,
            ];

            if ($ws === 'completed' || $ws === 'submitted' || $ws === 'review') {
                $deliveredHistory[] = $entry;
                if ($ws !== 'completed') {
                    $editingQueue[] = $entry;
                }
            } elseif (in_array($ws, $activeWorkStatuses, true)) {
                $editingQueue[] = $entry;
            }
        }

        // Sort editing queue by nearest deadline first (null deadlines last)
        usort($editingQueue, static function (array $a, array $b): int {
            $da = $a['days_remaining'];
            $db = $b['days_remaining'];
            if ($da === null && $db === null) {
                return 0;
            }
            if ($da === null) {
                return 1;
            }
            if ($db === null) {
                return -1;
            }
            return $da <=> $db;
        });

        // Nearest upcoming SLA deadline
        $nearestDeadlineDays = null;
        foreach ($editingQueue as $item) {
            if ($item['days_remaining'] !== null && $item['days_remaining'] >= 0) {
                $nearestDeadlineDays = $item['days_remaining'];
                break;
            }
        }
        $nearestDeadlineLabel = match (true) {
            $nearestDeadlineDays === 0 => 'Hari Ini',
            $nearestDeadlineDays !== null => 'H-' . $nearestDeadlineDays,
            default => 'Aman',
        };

        // Portfolio & active editing packages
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
                'category' => (string) ($p->category ?? 'Editing'),
                'image_url' => $p->image_url,
            ])
            ->values()
            ->all();

        $activePackagesCount = CreatorService::where('creator_id', $userId)
            ->where('status', 'active')
            ->count();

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
                'active_queue_count' => count($editingQueue),
                'revisions_pending_count' => $revisionsPendingCount,
                'nearest_deadline_days' => $nearestDeadlineDays,
                'nearest_deadline_label' => $nearestDeadlineLabel,
                'completed_projects_count' => $completedContractsCount,
                'portfolio_count' => $portfolioCount,
                'active_packages_count' => $activePackagesCount,
                'monthly_income_raw' => $monthlyIncomeInt,
                'monthly_income' => 'Rp ' . number_format($monthlyIncomeInt, 0, ',', '.'),
                'escrow_held_amount' => $escrowInt,
                'escrow_held_formatted' => 'Rp ' . number_format($escrowInt, 0, ',', '.'),
                'used_storage_bytes' => $usedBytes,
                'max_storage_bytes' => $maxBytes,
                'storage_percent' => $storagePct,
            ],
            'editing_queue' => array_slice($editingQueue, 0, 6),
            'delivered_history' => array_slice($deliveredHistory, 0, 6),
            'recent_portfolio' => $recentPortfolio,
            'studio_profile' => [
                'editor_software' => is_array($user->editor_software) ? array_values($user->editor_software) : [],
                'editor_specialties' => is_array($user->editor_specialties) ? array_values($user->editor_specialties) : [],
                'editor_turnaround_sla' => (string) ($user->editor_turnaround_sla ?? ''),
                'editor_output_formats' => is_array($user->editor_output_formats) ? array_values($user->editor_output_formats) : [],
            ],
        ];
    }
}
