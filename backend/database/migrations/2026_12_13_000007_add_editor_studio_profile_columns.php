<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table) {
            if (!Schema::hasColumn('users', 'editor_software')) {
                $table->json('editor_software')->nullable()->after('institution_region');
            }
            if (!Schema::hasColumn('users', 'editor_specialties')) {
                $table->json('editor_specialties')->nullable()->after('editor_software');
            }
            if (!Schema::hasColumn('users', 'editor_turnaround_sla')) {
                $table->string('editor_turnaround_sla', 80)->nullable()->after('editor_specialties');
            }
            if (!Schema::hasColumn('users', 'editor_output_formats')) {
                $table->json('editor_output_formats')->nullable()->after('editor_turnaround_sla');
            }
        });
    }

    public function down(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $cols = array_values(array_filter([
                Schema::hasColumn('users', 'editor_software') ? 'editor_software' : null,
                Schema::hasColumn('users', 'editor_specialties') ? 'editor_specialties' : null,
                Schema::hasColumn('users', 'editor_turnaround_sla') ? 'editor_turnaround_sla' : null,
                Schema::hasColumn('users', 'editor_output_formats') ? 'editor_output_formats' : null,
            ]));
            if (!empty($cols)) {
                $table->dropColumn($cols);
            }
        });
    }
};
