<?php

namespace App\Console\Commands;

use App\Models\Opportunity;
use Illuminate\Console\Command;

class ExpirePastOpportunities extends Command
{
    protected $signature = 'opportunities:expire-past';

    protected $description = 'Automatically close open opportunities/events whose event_end_date, event_date, or deadline has passed';

    public function handle(): int
    {
        $today = now()->toDateString();

        $expiredCount = Opportunity::where('status', 'open')
            ->where(function ($q) use ($today) {
                $q->where(function ($sub) use ($today) {
                    $sub->whereNotNull('event_end_date')
                        ->whereDate('event_end_date', '<', $today);
                })->orWhere(function ($sub) use ($today) {
                    $sub->whereNull('event_end_date')
                        ->whereNotNull('event_date')
                        ->whereDate('event_date', '<', $today);
                })->orWhere(function ($sub) use ($today) {
                    $sub->whereNull('event_end_date')
                        ->whereNull('event_date')
                        ->whereNotNull('deadline')
                        ->whereDate('deadline', '<', $today);
                });
            })
            ->update(['status' => 'closed']);

        $this->info("Closed {$expiredCount} expired opportunities/events.");
        return self::SUCCESS;
    }
}
