<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (Schema::hasTable('users')) {
            Schema::table('users', function (Blueprint $table) {
                if (!Schema::hasColumn('users', 'company_legal_status')) {
                    $table->string('company_legal_status', 24)->default('none')->after('nib_file_url');
                }
                if (!Schema::hasColumn('users', 'company_npwp')) {
                    $table->string('company_npwp', 32)->nullable()->after('company_legal_status');
                }
                if (!Schema::hasColumn('users', 'company_legal_doc_url')) {
                    $table->text('company_legal_doc_url')->nullable()->after('company_npwp');
                }
                if (!Schema::hasColumn('users', 'company_verified_at')) {
                    $table->timestamp('company_verified_at')->nullable()->after('company_legal_doc_url');
                }
                if (!Schema::hasColumn('users', 'company_rejection_reason')) {
                    $table->text('company_rejection_reason')->nullable()->after('company_verified_at');
                }
            });
        }

        if (Schema::hasTable('opportunity_reviews')) {
            Schema::table('opportunity_reviews', function (Blueprint $table) {
                if (!Schema::hasColumn('opportunity_reviews', 'review_direction')) {
                    $table->string('review_direction', 32)->default('client_to_creator')->after('creator_id');
                }
                if (!Schema::hasColumn('opportunity_reviews', 'is_revealed')) {
                    $table->boolean('is_revealed')->default(true)->after('helpful_count');
                }
                if (!Schema::hasColumn('opportunity_reviews', 'reveal_at')) {
                    $table->timestamp('reveal_at')->nullable()->after('is_revealed');
                }
                if (!Schema::hasColumn('opportunity_reviews', 'dispute_status')) {
                    $table->string('dispute_status', 24)->default('none')->after('reveal_at');
                }
                if (!Schema::hasColumn('opportunity_reviews', 'dispute_reason')) {
                    $table->text('dispute_reason')->nullable()->after('dispute_status');
                }
                if (!Schema::hasColumn('opportunity_reviews', 'dispute_evidence_url')) {
                    $table->text('dispute_evidence_url')->nullable()->after('dispute_reason');
                }
                if (!Schema::hasColumn('opportunity_reviews', 'disputed_by')) {
                    $table->uuid('disputed_by')->nullable()->after('dispute_evidence_url');
                }
                if (!Schema::hasColumn('opportunity_reviews', 'disputed_at')) {
                    $table->timestamp('disputed_at')->nullable()->after('disputed_by');
                }
                if (!Schema::hasColumn('opportunity_reviews', 'moderated_by')) {
                    $table->uuid('moderated_by')->nullable()->after('disputed_at');
                }
                if (!Schema::hasColumn('opportunity_reviews', 'moderation_note')) {
                    $table->text('moderation_note')->nullable()->after('moderated_by');
                }
            });
        }

        if (!Schema::hasTable('identity_blacklists')) {
            Schema::create('identity_blacklists', function (Blueprint $table) {
                $table->uuid('id')->primary();
                $table->string('identifier_type', 16); // 'nik' | 'nib'
                $table->string('identifier_hash', 128)->unique();
                $table->text('reason');
                $table->uuid('offending_user_id')->nullable()->index();
                $table->uuid('banned_by')->nullable();
                $table->timestamps();
            });
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('identity_blacklists');

        if (Schema::hasTable('opportunity_reviews')) {
            Schema::table('opportunity_reviews', function (Blueprint $table) {
                $cols = [
                    'review_direction',
                    'is_revealed',
                    'reveal_at',
                    'dispute_status',
                    'dispute_reason',
                    'dispute_evidence_url',
                    'disputed_by',
                    'disputed_at',
                    'moderated_by',
                    'moderation_note',
                ];
                foreach ($cols as $col) {
                    if (Schema::hasColumn('opportunity_reviews', $col)) {
                        $table->dropColumn($col);
                    }
                }
            });
        }

        if (Schema::hasTable('users')) {
            Schema::table('users', function (Blueprint $table) {
                $cols = [
                    'company_legal_status',
                    'company_npwp',
                    'company_legal_doc_url',
                    'company_verified_at',
                    'company_rejection_reason',
                ];
                foreach ($cols as $col) {
                    if (Schema::hasColumn('users', $col)) {
                        $table->dropColumn($col);
                    }
                }
            });
        }
    }
};
