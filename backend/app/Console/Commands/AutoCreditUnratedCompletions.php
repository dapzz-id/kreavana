<?php

namespace App\Console\Commands;

use App\Enums\WorkStatus;
use App\Models\CreatorPerformanceEvent;
use App\Models\DisputeCase;
use App\Models\JobContract;
use App\Models\Notification;
use App\Models\OpportunityReview;
use App\Models\User;
use Illuminate\Console\Command;

class AutoCreditUnratedCompletions extends Command
{
    protected $signature = 'reviews:auto-credit-unrated';

    protected $description = 'Send review reminders to clients and auto-credit verified completion boost to creators when clients do not rate within 7 days';

    public function handle(): int
    {
        $completedContracts = JobContract::where('work_status', WorkStatus::Completed->value)
            ->whereNotNull('opportunity_id')
            ->get();

        $remindersSent = 0;
        $creditsAwarded = 0;

        foreach ($completedContracts as $contract) {
            $hasClientReview = OpportunityReview::where('opportunity_id', $contract->opportunity_id)
                ->where('reviewer_id', $contract->client_id)
                ->where('creator_id', $contract->creator_id)
                ->exists();

            if ($hasClientReview) {
                continue;
            }

            $completedAt = $contract->updated_at ?? $contract->created_at;
            if (!$completedAt) {
                continue;
            }

            $daysSinceComplete = (int) $completedAt->diffInDays(now());

            // H+1..H+3: send single gentle reminder notification to client
            if ($daysSinceComplete >= 1 && $daysSinceComplete < 7 && $contract->client_id) {
                $alreadyReminded = Notification::where('user_id', $contract->client_id)
                    ->where('type', 'review_reminder')
                    ->where('data->contract_id', (string) $contract->id)
                    ->exists();

                if (!$alreadyReminded) {
                    Notification::create([
                        'user_id' => $contract->client_id,
                        'title' => 'Bagikan Ulasan untuk Kreator Anda',
                        'message' => 'Proyek "' . ($contract->title ?? 'Kreavana') . '" telah selesai. Luangkan 1 menit untuk memberi rating kreator agar membantu reputasi mereka.',
                        'type' => 'review_reminder',
                        'data' => [
                            'contract_id' => (string) $contract->id,
                            'opportunity_id' => (string) $contract->opportunity_id,
                            'creator_id' => (string) $contract->creator_id,
                        ],
                        'is_read' => false,
                        'created_at' => now(),
                    ]);
                    $remindersSent++;
                }
            }

            // >= 7 days without dispute: auto-credit verified unrated completion boost
            if ($daysSinceComplete >= 7 && $contract->creator_id) {
                $hasOpenOrLostDispute = DisputeCase::where('opportunity_id', $contract->opportunity_id)
                    ->whereIn('status', ['open', 'under_review', 'resolved_refund_client'])
                    ->exists();

                if ($hasOpenOrLostDispute) {
                    continue;
                }

                $event = CreatorPerformanceEvent::firstOrCreate(
                    [
                        'user_id' => $contract->creator_id,
                        'event_type' => 'verified_unrated_completion',
                        'reference_id' => (string) $contract->id,
                    ],
                    [
                        'bonus_percentage' => 0.5,
                        'is_active' => true,
                    ]
                );

                if ($event->wasRecentlyCreated) {
                    $creator = User::find($contract->creator_id);
                    if ($creator && method_exists($creator, 'updatePerformanceBoost')) {
                        $creator->updatePerformanceBoost();
                    }
                    $creditsAwarded++;
                }
            }
        }

        $this->info("Reminders sent: {$remindersSent}, auto-credited completions: {$creditsAwarded}.");
        return self::SUCCESS;
    }
}
