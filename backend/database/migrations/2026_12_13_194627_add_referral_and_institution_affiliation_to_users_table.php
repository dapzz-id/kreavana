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
            if (!Schema::hasColumn('users', 'referral_code')) {
                $table->string('referral_code', 24)->nullable()->unique()->after('username');
            }
            if (!Schema::hasColumn('users', 'referred_by_user_id')) {
                $table->foreignUuid('referred_by_user_id')
                    ->nullable()
                    ->after('referral_code')
                    ->constrained('users')
                    ->nullOnDelete();
                $table->index('referred_by_user_id');
            }
            if (!Schema::hasColumn('users', 'referred_at')) {
                $table->timestamp('referred_at')->nullable()->after('referred_by_user_id');
            }
            if (!Schema::hasColumn('users', 'institution_code')) {
                $table->string('institution_code', 24)->nullable()->unique()->after('referred_at');
            }
            if (!Schema::hasColumn('users', 'affiliated_institution_id')) {
                $table->foreignUuid('affiliated_institution_id')
                    ->nullable()
                    ->after('institution_code')
                    ->constrained('users')
                    ->nullOnDelete();
                $table->index('affiliated_institution_id');
            }
            if (!Schema::hasColumn('users', 'affiliated_at')) {
                $table->timestamp('affiliated_at')->nullable()->after('affiliated_institution_id');
            }
        });

        if (!Schema::hasTable('referral_logs')) {
            Schema::create('referral_logs', function (Blueprint $table) {
                $table->uuid('id')->primary();
                $table->foreignUuid('referrer_id')
                    ->constrained('users')
                    ->cascadeOnDelete();
                $table->foreignUuid('referred_user_id')
                    ->unique()
                    ->constrained('users')
                    ->cascadeOnDelete();
                $table->string('referral_code_used', 24)->index();
                $table->string('status', 32)->default('recorded')->index();
                $table->string('registered_ip', 45)->nullable();
                $table->timestamps();

                $table->index(['referrer_id', 'created_at']);
            });
        }
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('referral_logs');

        Schema::table('users', function (Blueprint $table) {
            if (Schema::hasColumn('users', 'affiliated_institution_id')) {
                $table->dropForeign(['affiliated_institution_id']);
                $table->dropIndex(['affiliated_institution_id']);
                $table->dropColumn('affiliated_institution_id');
            }
            if (Schema::hasColumn('users', 'affiliated_at')) {
                $table->dropColumn('affiliated_at');
            }
            if (Schema::hasColumn('users', 'institution_code')) {
                $table->dropUnique(['institution_code']);
                $table->dropColumn('institution_code');
            }
            if (Schema::hasColumn('users', 'referred_at')) {
                $table->dropColumn('referred_at');
            }
            if (Schema::hasColumn('users', 'referred_by_user_id')) {
                $table->dropForeign(['referred_by_user_id']);
                $table->dropIndex(['referred_by_user_id']);
                $table->dropColumn('referred_by_user_id');
            }
            if (Schema::hasColumn('users', 'referral_code')) {
                $table->dropUnique(['referral_code']);
                $table->dropColumn('referral_code');
            }
        });
    }
};
