<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('user_credentials', function (Blueprint $table) {
            if (!Schema::hasColumn('user_credentials', 'two_factor_pending_secret')) {
                $table->text('two_factor_pending_secret')->nullable()->after('two_factor_secret');
            }
            if (!Schema::hasColumn('user_credentials', 'two_factor_pending_expires_at')) {
                $table->timestamp('two_factor_pending_expires_at')->nullable()->after('two_factor_pending_secret');
            }
            if (!Schema::hasColumn('user_credentials', 'two_factor_confirmed_at')) {
                $table->timestamp('two_factor_confirmed_at')->nullable()->after('two_factor_recovery_codes');
            }
            if (!Schema::hasColumn('user_credentials', 'two_factor_last_used_slice')) {
                $table->bigInteger('two_factor_last_used_slice')->nullable()->after('two_factor_confirmed_at');
            }
            if (!Schema::hasColumn('user_credentials', 'mfa_failed_attempts')) {
                $table->integer('mfa_failed_attempts')->default(0)->after('two_factor_last_used_slice');
            }
            if (!Schema::hasColumn('user_credentials', 'mfa_locked_until')) {
                $table->timestamp('mfa_locked_until')->nullable()->after('mfa_failed_attempts');
            }
        });

        if (!Schema::hasTable('mfa_login_challenges')) {
            Schema::create('mfa_login_challenges', function (Blueprint $table) {
                $table->uuid('id')->primary();
                $table->uuid('user_id')->index();
                $table->string('client_id', 100);
                $table->string('token_hash', 64)->unique();
                $table->string('auth_method', 30)->default('password');
                $table->string('device_id', 191)->nullable();
                $table->string('device_name', 191)->nullable();
                $table->string('platform', 30)->nullable();
                $table->string('ip_address', 45)->nullable();
                $table->string('user_agent', 255)->nullable();
                $table->integer('attempts')->default(0);
                $table->timestamp('expires_at')->index();
                $table->timestamp('consumed_at')->nullable();
                $table->timestamps();

                $table->foreign('user_id')->references('id')->on('users')->onDelete('cascade');
            });
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('mfa_login_challenges');

        Schema::table('user_credentials', function (Blueprint $table) {
            $dropCols = [];
            foreach ([
                'two_factor_pending_secret',
                'two_factor_pending_expires_at',
                'two_factor_confirmed_at',
                'two_factor_last_used_slice',
                'mfa_failed_attempts',
                'mfa_locked_until',
            ] as $col) {
                if (Schema::hasColumn('user_credentials', $col)) {
                    $dropCols[] = $col;
                }
            }
            if (!empty($dropCols)) {
                $table->dropColumn($dropCols);
            }
        });
    }
};
