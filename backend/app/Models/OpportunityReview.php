<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Concerns\HasUuids;

class OpportunityReview extends Model
{
    use HasUuids;

    protected $fillable = [
        'opportunity_id',
        'reviewer_id',
        'creator_id',
        'review_direction',
        'rating',
        'is_on_time',
        'delivery_days',
        'comment',
        'reviewer_role',
        'reviewer_company',
        'helpful_count',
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

    protected $casts = [
        'rating'        => 'decimal:2',
        'is_on_time'    => 'boolean',
        'delivery_days' => 'integer',
        'helpful_count' => 'integer',
        'is_revealed'   => 'boolean',
        'reveal_at'     => 'datetime',
        'disputed_at'   => 'datetime',
    ];

    /**
     * Scope: only reviews visible to the public (revealed or past reveal_at) and not removed by moderation.
     */
    public function scopeVisiblePublicly($query)
    {
        return $query
            ->where(function ($q) {
                $q->where('dispute_status', '!=', 'removed')
                  ->orWhereNull('dispute_status');
            })
            ->where(function ($q) {
                $q->where('is_revealed', true)
                  ->orWhereNull('is_revealed')
                  ->orWhere('reveal_at', '<=', now());
            });
    }

    public function opportunity()
    {
        return $this->belongsTo(Opportunity::class);
    }

    public function reviewer()
    {
        return $this->belongsTo(User::class, 'reviewer_id');
    }

    public function creator()
    {
        return $this->belongsTo(User::class, 'creator_id');
    }
}
