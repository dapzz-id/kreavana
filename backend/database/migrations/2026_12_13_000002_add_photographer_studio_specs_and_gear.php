<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table) {
            if (!Schema::hasColumn('users', 'photography_gear')) {
                $table->json('photography_gear')->nullable();
            }
            if (!Schema::hasColumn('users', 'photography_niches')) {
                $table->json('photography_niches')->nullable();
            }
            if (!Schema::hasColumn('users', 'photography_service_areas')) {
                $table->json('photography_service_areas')->nullable();
            }
        });

        Schema::table('creator_services', function (Blueprint $table) {
            if (!Schema::hasColumn('creator_services', 'package_specs')) {
                $table->json('package_specs')->nullable();
            }
        });
    }

    public function down(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $cols = array_filter([
                Schema::hasColumn('users', 'photography_gear') ? 'photography_gear' : null,
                Schema::hasColumn('users', 'photography_niches') ? 'photography_niches' : null,
                Schema::hasColumn('users', 'photography_service_areas') ? 'photography_service_areas' : null,
            ]);
            if (!empty($cols)) {
                $table->dropColumn($cols);
            }
        });

        Schema::table('creator_services', function (Blueprint $table) {
            if (Schema::hasColumn('creator_services', 'package_specs')) {
                $table->dropColumn('package_specs');
            }
        });
    }
};
