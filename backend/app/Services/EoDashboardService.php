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
}
