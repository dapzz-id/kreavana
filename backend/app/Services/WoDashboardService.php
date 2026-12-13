<?php

namespace App\Services;

use App\Enums\CreatorSubRole;
use App\Models\CreatorService;
use App\Models\JobContract;
use App\Models\Opportunity;
use App\Models\OpportunityApplication;
use App\Models\User;
use App\Models\UserFollow;
use App\Models\WalletTransaction;
use Carbon\Carbon;

class WoDashboardService
{
    public function isWeddingOrganizer(?User $user): bool
    {
        if (!$user) {
            return false;
        }

        $rawSubRole = $user->sub_role;
        $slug = $rawSubRole instanceof CreatorSubRole
            ? $rawSubRole->value
            : strtolower(trim((string) $rawSubRole));

        return in_array($slug, ['wedding_organizer', 'wo', 'wedding_planner'], true);
    }

    /**
     * Compute 100% database-backed Wedding Organizer Atelier Command Center workspace:
     * wedding day H-X countdowns, vendor slot readiness, pending vendor proposals,
     * running vendor contracts, escrow vs disbursed breakdown, & WO atelier profile.
     *
     * @return array<string, mixed>
     */
    public function getWorkspaceForUser(User $user): array
    {
        $userId = (string) $user->id;
        $today = Carbon::today();

        $ownedOpportunities = Opportunity::with([
            'requirements',
            'applications.creator:id,name,username,avatar_url,sub_role',
        ])
            ->where('posted_by', $userId)
            ->orderByRaw('CASE WHEN event_date IS NULL THEN 1 ELSE 0 END, event_date ASC')
            ->get();

        $contracts = JobContract::with(['creator:id,name', 'client:id,name'])
            ->where(function ($q) use ($userId) {
                $q->where('client_id', $userId)->orWhere('creator_id', $userId);
            })
            ->latest()
            ->get();

        $ownedOppIds = $ownedOpportunities->pluck('id')->all();

        // Count standalone contracts not already tied to owned opportunities
        $standaloneContractsCount = $contracts
            ->filter(fn (JobContract $c) => !$c->opportunity_id || !in_array($c->opportunity_id, $ownedOppIds, true))
            ->count();

        $totalWeddings = $ownedOpportunities->count() + $standaloneContractsCount;

        $activeOppsCount = $ownedOpportunities
            ->filter(fn (Opportunity $o) => in_array(strtolower((string) $o->status), ['open', 'in_progress', 'ongoing'], true))
            ->count();

        $activeStandaloneContractsCount = $contracts
            ->filter(function (JobContract $c) use ($ownedOppIds) {
                if ($c->opportunity_id && in_array($c->opportunity_id, $ownedOppIds, true)) {
                    return false;
                }
                $cs = $c->contract_status instanceof \BackedEnum ? $c->contract_status->value : strtolower((string) $c->contract_status);
                $ws = $c->work_status instanceof \BackedEnum ? $c->work_status->value : strtolower((string) $c->work_status);
                return !in_array($cs, ['cancelled', 'rejected'], true)
                    && in_array($ws, ['pending', 'scheduled', 'in_progress', 'submitted', 'review', 'revision'], true);
            })
            ->count();

        $activeWeddings = $activeOppsCount + $activeStandaloneContractsCount;

        // Unique wedding vendor partners (approved applicants + contract counterparties + followed vendors)
        $approvedVendorIds = OpportunityApplication::whereIn('opportunity_id', $ownedOppIds)
            ->where('status', 'approved')
            ->pluck('creator_id')
            ->all();

        $contractPartnerIds = $contracts
            ->filter(function (JobContract $c) {
                $cs = $c->contract_status instanceof \BackedEnum ? $c->contract_status->value : strtolower((string) $c->contract_status);
                return !in_array($cs, ['cancelled', 'rejected'], true);
            })
            ->map(fn (JobContract $c) => (string) $c->client_id === $userId ? (string) $c->creator_id : (string) $c->client_id)
            ->all();

        $followedIds = UserFollow::where('follower_id', $userId)->pluck('following_id')->all();

        $vendorPartnersCount = collect(array_merge($approvedVendorIds, $contractPartnerIds, $followedIds))
            ->map(fn ($id) => (string) $id)
            ->filter(fn ($id) => $id !== '' && $id !== $userId)
            ->unique()
            ->count();

        // Active packages count
        $activePackagesCount = CreatorService::where('creator_id', $userId)
            ->where('status', 'active')
            ->count();

        // Wedding command list (H-X countdown & vendor slot readiness) + pending proposals
        $weddingCommandList = [];
        $pendingProposals = [];
        $nearestDays = null;

        foreach ($ownedOpportunities as $opp) {
            $status = strtolower((string) $opp->status);
            $isActiveOpp = in_array($status, ['open', 'in_progress', 'ongoing'], true);

            $reqTotal = (int) $opp->requirements->sum(fn ($r) => max(1, (int) ($r->quantity ?? 1)));
            $approvedApps = $opp->applications->filter(fn ($a) => strtolower((string) $a->status) === 'approved');
            $pendingApps = $opp->applications->filter(fn ($a) => in_array(strtolower((string) $a->status), ['pending', 'under_consideration'], true));

            $vendorTotal = max($reqTotal, $approvedApps->count(), 1);
            $vendorFilled = $approvedApps->count();

            $rawDate = $opp->event_start_date ?? $opp->event_date ?? $opp->deadline;
            $daysRemaining = null;
            $countdownLabel = $isActiveOpp ? 'Jadwal Fleksibel' : 'Selesai';
            if ($rawDate) {
                try {
                    $weddingDay = Carbon::parse($rawDate)->startOfDay();
                    $daysRemaining = (int) $today->diffInDays($weddingDay, false);
                    if (!$isActiveOpp) {
                        $countdownLabel = 'Selesai';
                    } elseif ($daysRemaining > 0) {
                        $countdownLabel = 'H-' . $daysRemaining;
                        if ($nearestDays === null || $daysRemaining < $nearestDays) {
                            $nearestDays = $daysRemaining;
                        }
                    } elseif ($daysRemaining === 0) {
                        $countdownLabel = 'Hari Ini';
                        $nearestDays = 0;
                    } else {
                        $countdownLabel = $status === 'in_progress' ? 'Berjalan' : 'Lewat H+' . abs($daysRemaining);
                    }
                } catch (\Throwable) {
                }
            }

            if ($isActiveOpp && count($weddingCommandList) < 6) {
                $weddingCommandList[] = [
                    'id' => (string) $opp->id,
                    'title' => (string) $opp->title,
                    'location' => (string) ($opp->location ?? 'Indonesia'),
                    'status' => $status,
                    'event_date' => $rawDate ? (string) $rawDate : null,
                    'days_remaining' => $daysRemaining,
                    'countdown_label' => $countdownLabel,
                    'vendor_filled' => $vendorFilled,
                    'vendor_total' => $vendorTotal,
                    'pending_applicants' => $pendingApps->count(),
                    'budget_range' => (string) ($opp->budget_range ?? ''),
                    'escrow_status' => (string) ($opp->escrow_status ?? 'none'),
                ];
            }

            foreach ($pendingApps as $app) {
                if (count($pendingProposals) < 8) {
                    $pendingProposals[] = [
                        'application_id' => (string) $app->id,
                        'opportunity_id' => (string) $opp->id,
                        'opportunity_title' => (string) $opp->title,
                        'creator_name' => (string) ($app->creator?->name ?? 'Vendor Wedding'),
                        'sub_role_slug' => (string) ($app->sub_role_slug ?? 'vendor'),
                        'bid_price' => $app->bid_price !== null
                            ? 'Rp ' . number_format((float) $app->bid_price, 0, ',', '.')
                            : 'Negosiasi',
                        'status' => (string) $app->status,
                        'created_at' => $app->created_at?->toIso8601String(),
                    ];
                }
            }
        }

        // Running contracts & Escrow vs Disbursed cashflow
        $escrowHeldAmount = 0.0;
        $disbursedAmount = 0.0;
        $contractBudget = 0.0;
        $runningContracts = [];

        foreach ($contracts as $contract) {
            $cs = $contract->contract_status instanceof \BackedEnum ? $contract->contract_status->value : strtolower((string) $contract->contract_status);
            $ws = $contract->work_status instanceof \BackedEnum ? $contract->work_status->value : strtolower((string) $contract->work_status);
            $ps = $contract->payment_status instanceof \BackedEnum ? $contract->payment_status->value : strtolower((string) ($contract->payment_status ?? 'unpaid'));

            if (in_array($cs, ['cancelled', 'rejected'], true)) {
                continue;
            }

            $agreed = (float) ($contract->agreed_price ?? 0);
            $escrow = (float) ($contract->escrow_amount ?? 0);
            $contractBudget += max($agreed, $escrow);

            if ($ps === 'escrow_held' || ($escrow > 0 && $ws !== 'completed')) {
                $escrowHeldAmount += ($escrow > 0 ? $escrow : $agreed);
            } elseif (in_array($ps, ['released', 'paid', 'completed'], true) || $ws === 'completed') {
                $disbursedAmount += $agreed;
            }

            if (in_array($ws, ['pending', 'scheduled', 'in_progress', 'submitted', 'review', 'revision'], true) && count($runningContracts) < 6) {
                $partnerName = (string) $contract->client_id === $userId
                    ? ($contract->creator?->name ?? 'Vendor Wedding')
                    : ($contract->client?->name ?? 'Klien Pengantin');
                $runningContracts[] = [
                    'id' => (string) $contract->id,
                    'title' => (string) $contract->title,
                    'partner_name' => (string) $partnerName,
                    'agreed_price' => 'Rp ' . number_format($agreed, 0, ',', '.'),
                    'work_status' => $ws,
                    'payment_status' => $ps,
                    'scheduled_start_date' => $contract->scheduled_start_date?->toDateString(),
                ];
            }
        }

        $walletBudget = (float) WalletTransaction::where('user_id', $userId)
            ->whereIn('type', ['payment', 'escrow', 'escrow_hold', 'project_payment'])
            ->whereIn('status', ['completed', 'pending', 'escrowed'])
            ->sum('amount');

        $managedBudgetRaw = (int) round($contractBudget > 0 ? $contractBudget : $walletBudget);
        $escrowInt = (int) round($escrowHeldAmount);
        $disbursedInt = (int) round($disbursedAmount);

        return [
            'summary' => [
                'total_weddings' => $totalWeddings,
                'active_weddings' => $activeWeddings,
                'vendor_partners_count' => $vendorPartnersCount,
                'active_packages_count' => $activePackagesCount,
                'pending_proposals_count' => count($pendingProposals),
                'next_wedding_countdown_days' => $nearestDays,
                'managed_budget_raw' => $managedBudgetRaw,
                'managed_budget' => 'Rp ' . number_format($managedBudgetRaw, 0, ',', '.'),
                'escrow_held_amount' => $escrowInt,
                'escrow_held_formatted' => 'Rp ' . number_format($escrowInt, 0, ',', '.'),
                'disbursed_amount' => $disbursedInt,
                'disbursed_formatted' => 'Rp ' . number_format($disbursedInt, 0, ',', '.'),
            ],
            'wedding_command_list' => $weddingCommandList,
            'pending_proposals' => $pendingProposals,
            'running_contracts' => $runningContracts,
            'atelier_profile' => [
                'wo_styles' => is_array($user->wo_styles) ? array_values($user->wo_styles) : [],
                'wo_guest_scale' => (string) ($user->wo_guest_scale ?? ''),
                'wo_service_types' => is_array($user->wo_service_types) ? array_values($user->wo_service_types) : [],
                'wo_service_areas' => is_array($user->wo_service_areas) ? array_values($user->wo_service_areas) : [],
            ],
        ];
    }
}
