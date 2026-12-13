<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table) {
            if (!Schema::hasColumn('users', 'wo_styles')) {
                $table->json('wo_styles')->nullable()->after('video_service_areas');
            }
            if (!Schema::hasColumn('users', 'wo_guest_scale')) {
                $table->string('wo_guest_scale', 80)->nullable()->after('wo_styles');
            }
            if (!Schema::hasColumn('users', 'wo_service_types')) {
                $table->json('wo_service_types')->nullable()->after('wo_guest_scale');
            }
            if (!Schema::hasColumn('users', 'wo_service_areas')) {
                $table->json('wo_service_areas')->nullable()->after('wo_service_types');
            }
        });
    }

    public function down(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $cols = array_values(array_filter([
                Schema::hasColumn('users', 'wo_styles') ? 'wo_styles' : null,
                Schema::hasColumn('users', 'wo_guest_scale') ? 'wo_guest_scale' : null,
                Schema::hasColumn('users', 'wo_service_types') ? 'wo_service_types' : null,
                Schema::hasColumn('users', 'wo_service_areas') ? 'wo_service_areas' : null,
            ]));
            if (!empty($cols)) {
                $table->dropColumn($cols);
            }
        });
    }
};
