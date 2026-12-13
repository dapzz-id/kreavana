<?php

use Illuminate\Foundation\Inspiring;
use Illuminate\Support\Facades\Artisan;

use Illuminate\Support\Facades\Schedule;

Artisan::command('inspire', function () {
    $this->comment(Inspiring::quote());
})->purpose('Display an inspiring quote');

Schedule::command('auth:cleanup-sessions')->daily();
Schedule::command('storage:cleanup')->daily();
Schedule::command('opportunities:expire-past')->daily();
Schedule::command('reviews:auto-credit-unrated')->daily();
