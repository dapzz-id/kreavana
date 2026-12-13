<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table) {
            if (!Schema::hasColumn('users', 'eo_event_types')) {
                $table->json('eo_event_types')->nullable();
            }
            if (!Schema::hasColumn('users', 'eo_audience_scale')) {
                $table->string('eo_audience_scale', 80)->nullable();
            }
            if (!Schema::hasColumn('users', 'eo_service_areas')) {
                $table->json('eo_service_areas')->nullable();
            }
        });
    }

    public function down(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $cols = array_filter([
                Schema::hasColumn('users', 'eo_event_types') ? 'eo_event_types' : null,
                Schema::hasColumn('users', 'eo_audience_scale') ? 'eo_audience_scale' : null,
                Schema::hasColumn('users', 'eo_service_areas') ? 'eo_service_areas' : null,
            ]);
            if (!empty($cols)) {
                $table->dropColumn($cols);
            }
        });
    }
};
