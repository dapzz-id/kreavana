<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('performer_withdrawal_requests', function (Blueprint $table) {
            $table->uuid('id')->primary();
            $table->foreignUuid('user_id')->constrained('users')->restrictOnDelete();
            $table->uuid('request_key');
            $table->string('provider', 100);
            $table->text('account_number');
            $table->string('last_four', 4);
            $table->decimal('amount', 15, 2);
            $table->decimal('fee', 15, 2);
            $table->string('status', 24)->default('pending');
            $table->timestamps();
            $table->unique(['user_id', 'request_key'], 'performer_withdrawal_key');
            $table->index(['user_id', 'status'], 'performer_withdrawal_status');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('performer_withdrawal_requests');
    }
};
