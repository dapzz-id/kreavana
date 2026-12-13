<?php

namespace App\Services;

use App\Enums\CreatorSubRole;
use App\Models\JobContract;
use App\Models\Opportunity;
use App\Models\OpportunityApplication;
use App\Models\User;
use App\Models\UserFollow;
use App\Models\WalletTransaction;

class EoDashboardService
{
    /**
     * Check whether the given user has an Event Organizer sub-role.
     */
    public function isEventOrganizer(?User $user): bool
    {
        if (!$user) {
            return false;
        }

        $rawSubRole = $user->sub_role;
        $subRoleSlug = $rawSubRole instanceof CreatorSubRole
            ? $rawSubRole->value
            : strtolower(trim((string) $rawSubRole));

        return in_array($subRoleSlug, ['event_organizer', 'eo'], true);
    }

    /**
     * Compute real database-backed dashboard metrics for an Event Organizer user.
     *
     * @return array<string, int|string>
     */
    public function getSummaryForUser(User $user): array
    {
        $userId = (string) $user->id;

        $ownedOpportunities = Opportunity::where('posted_by', $userId)
            ->get(['id', 'status']);

        $ownedOppIds = $ownedOpportunities->pluck('id')->all();
        $activeOwnedOppIds = $ownedOpportunities
            ->filter(fn ($opp) => in_array(strtolower((string) $opp->status), ['open', 'in_progress'], true))
            ->pluck('id')
            ->all();

        $contracts = JobContract::where(function ($q) use ($userId) {
            $q->where('client_id', $userId)
              ->orWhere('creator_id', $userId);
        })->get([
            'id',
            'opportunity_id',
            'client_id',
            'creator_id',
            'agreed_price',
            'escrow_amount',
            'contract_status',
            'work_status',
        ]);

        // Deduplicate contracts already backed by an owned opportunity
        $standaloneContractsCount = $contracts->filter(function ($contract) use ($ownedOppIds) {
            return empty($contract->opportunity_id)
                || !in_array($contract->opportunity_id, $ownedOppIds, true);
        })->count();

        $totalEvents = $ownedOpportunities->count() + $standaloneContractsCount;

        $activeStatuses = ['pending', 'scheduled', 'in_progress', 'submitted', 'review', 'revision'];
        $activeContractsCount = $contracts->filter(function ($contract) use ($activeOwnedOppIds, $activeStatuses) {
            $contractStatus = $contract->contract_status instanceof \BackedEnum
                ? $contract->contract_status->value
                : strtolower((string) $contract->contract_status);
            if (in_array($contractStatus, ['cancelled', 'rejected'], true)) {
                return false;
            }

            $workStatus = $contract->work_status instanceof \BackedEnum
                ? $contract->work_status->value
                : strtolower((string) $contract->work_status);
            if (!in_array($workStatus, $activeStatuses, true)) {
                return false;
            }

            return empty($contract->opportunity_id)
                || !in_array($contract->opportunity_id, $activeOwnedOppIds, true);
        })->count();

        $activeEvents = count($activeOwnedOppIds) + $activeContractsCount;

        // Connected Vendor Partners: unique counterparties across contracts, approved applicants, & followed partners
        $contractPartnerIds = $contracts->map(function ($contract) use ($userId) {
            return (string) $contract->client_id === $userId
                ? (string) $contract->creator_id
                : (string) $contract->client_id;
        })->filter();

        $approvedApplicantIds = !empty($ownedOppIds)
            ? OpportunityApplication::whereIn('opportunity_id', $ownedOppIds)
                ->where('status', 'approved')
                ->pluck('creator_id')
            : collect();

        $followedPartnerIds = UserFollow::where('follower_id', $userId)
            ->pluck('following_id');

        $uniquePartnerIds = $contractPartnerIds
            ->merge($approvedApplicantIds)
            ->merge($followedPartnerIds)
            ->map(fn ($id) => (string) $id)
            ->filter(fn ($id) => $id !== '' && $id !== $userId)
            ->unique();

        $vendorPartnersCount = $uniquePartnerIds->count();

        // Managed Budget: sum agreed prices of valid contracts, or fallback to tracked wallet escrow/payment transactions
        $contractBudget = (float) $contracts
            ->filter(function ($contract) {
                $contractStatus = $contract->contract_status instanceof \BackedEnum
                    ? $contract->contract_status->value
                    : strtolower((string) $contract->contract_status);
                return !in_array($contractStatus, ['cancelled', 'rejected'], true);
            })
            ->sum(fn ($contract) => max((float) ($contract->agreed_price ?? 0), (float) ($contract->escrow_amount ?? 0)));

        $walletBudget = (float) WalletTransaction::where('user_id', $userId)
            ->whereIn('type', ['payment', 'escrow', 'escrow_hold', 'project_payment'])
            ->whereIn('status', ['completed', 'pending', 'escrowed'])
            ->sum('amount');

        $managedBudgetRaw = (int) round(max($contractBudget, $walletBudget) > 0 ? ($contractBudget > 0 ? $contractBudget : $walletBudget) : 0);

        return [
            'total_events' => $totalEvents,
            'active_events' => $activeEvents,
            'vendor_partners_count' => $vendorPartnersCount,
            'partners_count' => $vendorPartnersCount,
            'events_count' => $totalEvents,
            'running_projects' => $activeEvents,
            'managed_budget_raw' => $managedBudgetRaw,
            'managed_budget' => 'Rp ' . number_format($managedBudgetRaw, 0, ',', '.'),
            'estimated_expenses' => 'Rp ' . number_format($managedBudgetRaw, 0, ',', '.'),
        ];
    }

    /**
     * Compute full Event Organizer Command Center workspace payload from real database tables:
     * countdowns, crew slot readiness, pending vendor proposals, escrow cashflow breakdown, & agency profile.
     *
     * @return array<string, mixed>
     */
    public function getWorkspaceForUser(User $user): array
    {
        $userId = (string) $user->id;
        $today = \Carbon\Carbon::today();
        $baseSummary = $this->getSummaryForUser($user);

        $ownedOpportunities = Opportunity::with(['requirements', 'applications.creator:id,name,username,avatar_url,sub_role'])
            ->where('posted_by', $userId)
            ->orderByRaw('CASE WHEN event_date IS NULL THEN 1 ELSE 0 END, event_date ASC')
            ->get();

        $eventCommandList = [];
        $pendingProposals = [];
        $unfilledCrewTotal = 0;
        $nearestDays = null;
        $nearestTitle = null;

        foreach ($ownedOpportunities as $opp) {
            $status = strtolower((string) $opp->status);
            $isActiveOpp = in_array($status, ['open', 'in_progress', 'ongoing'], true);

            $reqTotal = (int) $opp->requirements->sum(fn ($r) => max(1, (int) ($r->quantity ?? 1)));
            $approvedApps = $opp->applications->filter(fn ($a) => strtolower((string) $a->status) === 'approved');
            $pendingApps = $opp->applications->filter(fn ($a) => in_array(strtolower((string) $a->status), ['pending', 'under_consideration'], true));

            $crewTotal = max($reqTotal, $approvedApps->count(), 1);
            $crewFilled = $approvedApps->count();

            if ($isActiveOpp) {
                $unfilledCrewTotal += max(0, $crewTotal - $crewFilled);
            }

            // Compute H-X countdown from event_start_date / event_date / deadline
            $rawDate = $opp->event_start_date ?? $opp->event_date ?? $opp->deadline;
            $daysRemaining = null;
            $countdownLabel = $isActiveOpp ? 'Jadwal Fleksibel' : 'Selesai';
            if ($rawDate) {
                try {
                    $eventDay = \Carbon\Carbon::parse($rawDate)->startOfDay();
                    $daysRemaining = (int) $today->diffInDays($eventDay, false);
                    if (!$isActiveOpp) {
                        $countdownLabel = 'Selesai';
                    } elseif ($daysRemaining > 0) {
                        $countdownLabel = 'H-' . $daysRemaining;
                        if ($nearestDays === null || $daysRemaining < $nearestDays) {
                            $nearestDays = $daysRemaining;
                            $nearestTitle = (string) $opp->title;
                        }
                    } elseif ($daysRemaining === 0) {
                        $countdownLabel = 'Hari Ini';
                        $nearestDays = 0;
                        $nearestTitle = (string) $opp->title;
                    } else {
                        $countdownLabel = $status === 'in_progress' ? 'Berjalan' : 'Lewat H+' . abs($daysRemaining);
                    }
                } catch (\Throwable) {
                }
            }

            if ($isActiveOpp && count($eventCommandList) < 6) {
                $eventCommandList[] = [
                    'id' => (string) $opp->id,
                    'title' => (string) $opp->title,
                    'location' => (string) ($opp->location ?? 'Indonesia'),
                    'status' => $status,
                    'event_date' => $rawDate ? (string) $rawDate : null,
                    'days_remaining' => $daysRemaining,
                    'countdown_label' => $countdownLabel,
                    'crew_filled' => $crewFilled,
                    'crew_total' => $crewTotal,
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
                        'creator_name' => (string) ($app->creator?->name ?? 'Vendor Pelamar'),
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

        // Running contracts & Escrow cashflow breakdown
        $contracts = JobContract::with(['creator:id,name', 'client:id,name'])
            ->where(function ($q) use ($userId) {
                $q->where('client_id', $userId)->orWhere('creator_id', $userId);
            })
            ->latest()
            ->get();

        $validContracts = $contracts->filter(function (JobContract $c) {
            $cs = $c->contract_status instanceof \BackedEnum ? $c->contract_status->value : strtolower((string) $c->contract_status);
            return !in_array($cs, ['cancelled', 'rejected'], true);
        });

        $escrowHeldAmount = 0.0;
        $disbursedAmount = 0.0;
        $runningContractsList = [];

        foreach ($validContracts as $c) {
            $ws = $c->work_status instanceof \BackedEnum ? $c->work_status->value : strtolower((string) $c->work_status);
            $ps = $c->payment_status instanceof \BackedEnum ? $c->payment_status->value : strtolower((string) ($c->payment_status ?? 'unpaid'));
            $agreed = (float) ($c->agreed_price ?? 0);
            $escrow = (float) ($c->escrow_amount ?? 0);

            if ($ws === 'completed' || $ps === 'released') {
                $disbursedAmount += max($agreed, $escrow);
            } elseif ($escrow > 0 || in_array($ps, ['escrow_held', 'paid'], true)) {
                $escrowHeldAmount += ($escrow > 0 ? $escrow : $agreed);
            }

            if ($ws !== 'completed' && count($runningContractsList) < 6) {
                $partnerName = (string) $c->client_id === $userId
                    ? (string) ($c->creator?->name ?? 'Mitra Vendor')
                    : (string) ($c->client?->name ?? 'Klien Event');
                $runningContractsList[] = [
                    'id' => (string) $c->id,
                    'opportunity_id' => $c->opportunity_id ? (string) $c->opportunity_id : null,
                    'title' => (string) $c->title,
                    'partner_name' => $partnerName,
                    'agreed_price' => 'Rp ' . number_format($agreed, 0, ',', '.'),
                    'escrow_amount' => $escrow,
                    'work_status' => $ws,
                    'payment_status' => $ps,
                    'scheduled_start_date' => $c->scheduled_start_date?->toDateString(),
                ];
            }
        }

        $activePackagesCount = \App\Models\CreatorService::where('creator_id', $userId)
            ->where('status', 'active')
            ->count();

        $summary = array_merge($baseSummary, [
            'pending_proposals_count' => count($pendingProposals),
            'unfilled_crew_slots_count' => $unfilledCrewTotal,
            'next_event_countdown_days' => $nearestDays,
            'next_event_title' => $nearestTitle,
            'escrow_held_amount' => $escrowHeldAmount,
            'escrow_held_formatted' => 'Rp ' . number_format($escrowHeldAmount, 0, ',', '.'),
            'disbursed_amount' => $disbursedAmount,
            'disbursed_formatted' => 'Rp ' . number_format($disbursedAmount, 0, ',', '.'),
            'active_packages_count' => $activePackagesCount,
        ]);

        return [
            'summary' => $summary,
            'event_command_list' => $eventCommandList,
            'pending_proposals' => $pendingProposals,
            'running_contracts' => $runningContractsList,
            'agency_profile' => [
                'eo_event_types' => is_array($user->eo_event_types) ? array_values($user->eo_event_types) : [],
                'eo_audience_scale' => (string) ($user->eo_audience_scale ?? ''),
                'eo_service_areas' => is_array($user->eo_service_areas) ? array_values($user->eo_service_areas) : [],
            ],
        ];
    }
}
