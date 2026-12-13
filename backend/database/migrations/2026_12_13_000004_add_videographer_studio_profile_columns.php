<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table) {
            if (!Schema::hasColumn('users', 'video_gear')) {
                $table->json('video_gear')->nullable()->after('eo_service_areas');
            }
            if (!Schema::hasColumn('users', 'video_capabilities')) {
                $table->json('video_capabilities')->nullable()->after('video_gear');
            }
            if (!Schema::hasColumn('users', 'video_niches')) {
                $table->json('video_niches')->nullable()->after('video_capabilities');
            }
            if (!Schema::hasColumn('users', 'video_service_areas')) {
                $table->json('video_service_areas')->nullable()->after('video_niches');
            }
        });
    }

    public function down(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $cols = array_values(array_filter([
                Schema::hasColumn('users', 'video_gear') ? 'video_gear' : null,
                Schema::hasColumn('users', 'video_capabilities') ? 'video_capabilities' : null,
                Schema::hasColumn('users', 'video_niches') ? 'video_niches' : null,
                Schema::hasColumn('users', 'video_service_areas') ? 'video_service_areas' : null,
            ]));
            if (!empty($cols)) {
                $table->dropColumn($cols);
            }
        });
    }
};
