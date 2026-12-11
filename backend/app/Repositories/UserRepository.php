<?php

namespace App\Repositories;

use App\Models\User;

class UserRepository extends BaseRepository
{
    public function __construct(User $model)
    {
        parent::__construct($model);
    }

    public function findByEmailOrUsername(string $identifier): ?User
    {
        $field = filter_var($identifier, FILTER_VALIDATE_EMAIL) ? 'email' : 'username';
        return $this->model->where($field, $identifier)->first();
    }

    public function getRecommendedCreators(int $limit = 5)
    {
        return $this->model
            ->where('role', \App\Enums\RoleType::Creator)
            ->where('is_creator_approved', true)
            ->with([
                'addresses' => fn($q) => $q->where('is_default', true),
                'creatorServices' => fn($q) => $q->where('status', 'active'),
                'portfolioItems' => fn($q) => $q->limit(3),
            ])
            ->withCount([
                'marketplaceReviews as total_marketplace_reviews_count',
                'opportunityReviewsReceived as total_contract_reviews_count',
                'marketplaceReviews as positive_marketplace_reviews_count' => fn($q) => $q->where('marketplace_reviews.rating', '>', 4),
            ])
            ->withAvg('opportunityReviewsReceived as avg_contract_rating', 'rating')
            ->withAvg('marketplaceReviews as avg_marketplace_rating', 'rating')
            ->orderBy('performance_boost', 'desc')
            ->orderBy('created_at', 'desc')
            ->limit($limit)
            ->get();
    }
}
