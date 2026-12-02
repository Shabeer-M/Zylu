<?php

use Illuminate\Foundation\Inspiring;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Schedule;

Artisan::command('inspire', function () {
    $this->comment(Inspiring::quote());
})->purpose('Display an inspiring quote');

// SECURITY_DESIGN §2.1: housekeeping only. Expired tokens are already rejected by the Sanctum
// guard; this deletes rows that expired more than 24 hours ago.
Schedule::command('sanctum:prune-expired --hours=24')->daily();
