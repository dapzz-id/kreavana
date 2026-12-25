<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Run the migrations.
     */
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table) {
            if (!Schema::hasColumn('users', 'allow_member_unlink')) {
                $table->boolean('allow_member_unlink')
                    ->default(true)
                    ->after('affiliated_at');
            }
        });

        Schema::table('institution_sub_accounts', function (Blueprint $table) {
            if (!Schema::hasColumn('institution_sub_accounts', 'allow_self_unlink')) {
                $table->boolean('allow_self_unlink')
                    ->nullable()
                    ->after('is_active');
            }
            if (!Schema::hasColumn('institution_sub_accounts', 'unlinked_at')) {
                $table->timestamp('unlinked_at')
                    ->nullable()
                    ->after('allow_self_unlink');
            }
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::table('institution_sub_accounts', function (Blueprint $table) {
            if (Schema::hasColumn('institution_sub_accounts', 'unlinked_at')) {
                $table->dropColumn('unlinked_at');
            }
            if (Schema::hasColumn('institution_sub_accounts', 'allow_self_unlink')) {
                $table->dropColumn('allow_self_unlink');
            }
        });

        Schema::table('users', function (Blueprint $table) {
            if (Schema::hasColumn('users', 'allow_member_unlink')) {
                $table->dropColumn('allow_member_unlink');
            }
        });
    }
};
