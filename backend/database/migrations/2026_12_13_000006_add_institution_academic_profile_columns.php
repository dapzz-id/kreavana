<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table) {
            if (!Schema::hasColumn('users', 'institution_level')) {
                $table->string('institution_level', 60)->nullable()->after('wo_service_areas');
            }
            if (!Schema::hasColumn('users', 'institution_majors')) {
                $table->json('institution_majors')->nullable()->after('institution_level');
            }
            if (!Schema::hasColumn('users', 'institution_partnership_focus')) {
                $table->json('institution_partnership_focus')->nullable()->after('institution_majors');
            }
            if (!Schema::hasColumn('users', 'institution_region')) {
                $table->string('institution_region', 100)->nullable()->after('institution_partnership_focus');
            }
        });
    }

    public function down(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $cols = array_values(array_filter([
                Schema::hasColumn('users', 'institution_level') ? 'institution_level' : null,
                Schema::hasColumn('users', 'institution_majors') ? 'institution_majors' : null,
                Schema::hasColumn('users', 'institution_partnership_focus') ? 'institution_partnership_focus' : null,
                Schema::hasColumn('users', 'institution_region') ? 'institution_region' : null,
            ]));
            if (!empty($cols)) {
                $table->dropColumn($cols);
            }
        });
    }
};
