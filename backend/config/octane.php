<?php

use App\Listeners\FlushOctaneAuthState;
use Laravel\Octane\Contracts\OperationTerminated;
use Laravel\Octane\Events\OperationReleased;
use Laravel\Octane\Events\RequestHandled;
use Laravel\Octane\Events\RequestReceived;
use Laravel\Octane\Events\RequestTerminated;
use Laravel\Octane\Events\TaskReceived;
use Laravel\Octane\Events\TaskTerminated;
use Laravel\Octane\Events\TickReceived;
use Laravel\Octane\Events\TickTerminated;
use Laravel\Octane\Events\WorkerErrorOccurred;
use Laravel\Octane\Events\WorkerStarting;
use Laravel\Octane\Events\WorkerStopping;
use Laravel\Octane\Listeners\CloseMonologHandlers;
use Laravel\Octane\Listeners\CollectGarbage;
use Laravel\Octane\Listeners\EnsureUploadedFilesAreValid;
use Laravel\Octane\Listeners\EnsureUploadedFilesCanBeMoved;
use Laravel\Octane\Listeners\FlushOnce;
use Laravel\Octane\Listeners\FlushTemporaryContainerInstances;
use Laravel\Octane\Listeners\FlushUploadedFiles;
use Laravel\Octane\Listeners\ReportException;
use Laravel\Octane\Listeners\StopWorkerIfNecessary;
use Laravel\Octane\Octane;

$hasOctane = class_exists(Octane::class);
$nextOperationListeners = $hasOctane ? Octane::prepareApplicationForNextOperation() : [];
$nextRequestListeners = $hasOctane ? Octane::prepareApplicationForNextRequest() : [];
$warmServices = $hasOctane ? Octane::defaultServicesToWarm() : [];

return [

    /*
    |--------------------------------------------------------------------------
    | Octane Server
    |--------------------------------------------------------------------------
    |
    | Supported: "swoole", "roadrunner", "frankenphp"
    |
    */

    'server' => env('OCTANE_SERVER', 'swoole'),

    /*
    |--------------------------------------------------------------------------
    | Force HTTPS
    |--------------------------------------------------------------------------
    */

    'https' => (bool) env('OCTANE_HTTPS', false),

    /*
    |--------------------------------------------------------------------------
    | Octane Listeners (Hardened Multi-Request Auth & State Isolation)
    |--------------------------------------------------------------------------
    */

    'listeners' => [
        WorkerStarting::class => [
            EnsureUploadedFilesAreValid::class,
            EnsureUploadedFilesCanBeMoved::class,
        ],

        RequestReceived::class => [
            ...$nextOperationListeners,
            ...$nextRequestListeners,
            FlushOctaneAuthState::class,
        ],

        RequestHandled::class => [
            //
        ],

        RequestTerminated::class => [
            FlushUploadedFiles::class,
            FlushOctaneAuthState::class,
        ],

        TaskReceived::class => [
            ...$nextOperationListeners,
            FlushOctaneAuthState::class,
        ],

        TaskTerminated::class => [
            FlushOctaneAuthState::class,
        ],

        TickReceived::class => [
            ...$nextOperationListeners,
            FlushOctaneAuthState::class,
        ],

        TickTerminated::class => [
            FlushOctaneAuthState::class,
        ],

        OperationTerminated::class => [
            FlushOnce::class,
            FlushTemporaryContainerInstances::class,
        ],

        OperationReleased::class => [
            CollectGarbage::class,
        ],

        WorkerErrorOccurred::class => [
            ReportException::class,
            StopWorkerIfNecessary::class,
        ],

        WorkerStopping::class => [
            CloseMonologHandlers::class,
        ],
    ],

    /*
    |--------------------------------------------------------------------------
    | Warm / Flush Bindings
    |--------------------------------------------------------------------------
    |
    | All stateful Tymon JWT bindings are explicitly flushed between requests
    | so tokens, claims, or authenticated users can never bleed across sessions.
    |
    */

    'warm' => [
        ...$warmServices,
    ],

    'flush' => [
        'tymon.jwt',
        'tymon.jwt.auth',
        'tymon.jwt.parser',
        'tymon.jwt.provider.auth',
        'tymon.jwt.claim.factory',
        'tymon.jwt.payload.factory',
    ],

    /*
    |--------------------------------------------------------------------------
    | Octane Swoole Tables & Cache
    |--------------------------------------------------------------------------
    */

    'tables' => [],

    'cache' => [
        'rows' => 1000,
        'bytes' => 10000,
    ],

    /*
    |--------------------------------------------------------------------------
    | File Watching (Local Development Only)
    |--------------------------------------------------------------------------
    */

    'watch' => [
        'app',
        'bootstrap',
        'config/**/*.php',
        'database/**/*.php',
        'public/**/*.php',
        'resources/**/*.php',
        'routes',
        'composer.lock',
        '.env',
    ],

    /*
    |--------------------------------------------------------------------------
    | Garbage Collection Threshold (MB) & Max Execution Time (Seconds)
    |--------------------------------------------------------------------------
    */

    'garbage' => (int) env('OCTANE_GARBAGE_MB', 50),

    'max_execution_time' => (int) env('OCTANE_MAX_EXECUTION_TIME', 30),

    'max_requests' => (int) env('OCTANE_MAX_REQUESTS', 500),

    /*
    |--------------------------------------------------------------------------
    | Octane Server State File & RoadRunner Options
    |--------------------------------------------------------------------------
    */

    'state_file' => env('OCTANE_STATE_FILE', storage_path('logs/octane-server-state.json')),

    'roadrunner' => [
        'command' => env('OCTANE_ROADRUNNER_COMMAND', 'vendor/bin/roadrunner-worker'),
        'http_middleware' => env('OCTANE_ROADRUNNER_HTTP_MIDDLEWARE', 'static'),
    ],

];
