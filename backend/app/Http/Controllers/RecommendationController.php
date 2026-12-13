<?php

namespace App\Http\Controllers;

use Illuminate\Http\Request;
use App\Services\CreatorRecommendationService;
use App\Traits\ApiResponse;

class RecommendationController extends Controller
{
    use ApiResponse;

    protected CreatorRecommendationService $recommendationService;

    public function __construct(CreatorRecommendationService $recommendationService)
    {
        $this->recommendationService = $recommendationService;
    }

    public function getCreatorRecommendations(Request $request)
    {
        // Strictly ignore any metric parameters from client
        $filters = $request->only([
            'sub_role',
            'category',
            'region',
            'start_date',
            'end_date',
            'rising_only',
        ]);
        $filters['rising_only'] = filter_var($filters['rising_only'] ?? false, FILTER_VALIDATE_BOOLEAN);

        $page = (int) $request->input('page', 1);
        $perPage = (int) $request->input('per_page', 20);

        if ($page < 1) {
            return $this->errorResponse('Invalid page parameter.', 422);
        }
        if ($perPage < 1 || $perPage > 50) {
            return $this->errorResponse('per_page must be between 1 and 50.', 422);
        }
        if ((!empty($filters['region']) && mb_strlen((string) $filters['region']) > 100) ||
            (!empty($filters['category']) && mb_strlen((string) $filters['category']) > 100)) {
            return $this->errorResponse('Filter parameter length exceeded.', 422);
        }

        if (!empty($filters['sub_role'])) {
            $normalizedSubRole = strtolower(trim((string) $filters['sub_role']));
            $allowedAliases = ['corporate', 'school', 'komunitas'];
            if ($normalizedSubRole === 'school') {
                $filters['sub_role'] = 'institution';
            } elseif ($normalizedSubRole === 'komunitas') {
                $filters['sub_role'] = 'community';
            } elseif ($normalizedSubRole === 'corporate') {
                $filters['sub_role'] = 'corporate';
            } else {
                $enum = \App\Enums\CreatorSubRole::tryFrom($filters['sub_role']);
                if (!$enum) {
                    return $this->errorResponse('Invalid sub_role provided.', 422);
                }
            }
        }

        if (!empty($filters['start_date']) && !empty($filters['end_date'])) {
            if (strtotime($filters['start_date']) > strtotime($filters['end_date'])) {
                return $this->errorResponse('start_date cannot be after end_date.', 422);
            }
        } else if (!empty($filters['start_date']) || !empty($filters['end_date'])) {
            return $this->errorResponse('Both start_date and end_date must be provided for availability filtering.', 422);
        }

        $paginator = $this->recommendationService->getRecommendations($filters, $page, $perPage);

        // Format response
        $data = collect($paginator->items())->map(function ($creator) {
            $activeServices = $creator->creatorServices->where('status', 'active');
            $firstService = $activeServices->first();
            $minPrice = $activeServices->isNotEmpty() ? $activeServices->min('price') : null;
            $portfolioImage = $creator->portfolioItems?->pluck('image_url')->filter()->first();
            $defaultAddress = $creator->addresses?->first();
            $location = $defaultAddress?->city ?? $defaultAddress?->province ?? 'Indonesia';
            $subRoleVal = is_string($creator->sub_role) ? $creator->sub_role : $creator->sub_role?->value;
            $categoryLabel = match ($subRoleVal) {
                'institution', 'school' => 'School / Institusi',
                'community' => 'Komunitas',
                'singer', 'musician' => 'Singer / Musisi',
                'mc' => 'MC',
                default => $subRoleVal ? ucwords(str_replace('_', ' ', $subRoleVal)) : 'Kreator',
            };
            $totalReviews = (int) ($creator->total_marketplace_reviews_count ?? $creator->positive_marketplace_reviews_count ?? 0)
                + (int) ($creator->total_contract_reviews_count ?? $creator->positive_contract_reviews_count ?? 0);
            $completedContracts = (int) ($creator->completed_contracts_count ?? 0);
            $totalContracts = (int) ($creator->total_contracts_count ?? 0);
            $portfolioCount = (int) ($creator->portfolio_items_count ?? $creator->portfolioItems?->count() ?? 0);
            $completionRate = $totalContracts > 0 ? round(($completedContracts / $totalContracts) * 100, 1) : null;
            $isRisingTalent = $completedContracts <= 2 && $portfolioCount >= 1;

            return [
                'id' => $creator->id,
                'user_id' => $creator->id,
                'name' => $creator->name,
                'username' => $creator->username,
                'avatar_url' => $creator->avatar_url,
                'cover_url' => $firstService?->thumbnail_url ?? $portfolioImage ?? $creator->avatar_url,
                'sub_role' => $subRoleVal,
                'category' => $categoryLabel,
                'location' => $location,
                'starting_price' => $minPrice !== null ? 'Rp ' . number_format((float) $minPrice, 0, ',', '.') : null,
                'is_verified' => (bool) ($creator->is_creator_approved || $creator->is_verified || $creator->email_verified_at !== null),
                'review_count' => $totalReviews,
                'completed_contracts_count' => $completedContracts,
                'portfolio_count' => $portfolioCount,
                'completion_rate' => $completionRate,
                'is_rising_talent' => $isRisingTalent,
                'performance_boost' => $creator->performance_boost,
                'positive_marketplace_reviews_count' => $creator->positive_marketplace_reviews_count,
                'positive_contract_reviews_count' => $creator->positive_contract_reviews_count,
                'rating' => round((float) $creator->rating, 2),
                // Expose basic service categories
                'service_categories' => $activeServices
                    ->pluck('category')
                    ->map(fn($c) => strtolower($c) === 'eo_event_package' ? 'Event' : $c)
                    ->unique()
                    ->values()
                    ->all()
            ];
        });

        $isAvailabilityFiltering = !empty($filters['start_date']) && !empty($filters['end_date']);

        return response()->json([
            'status' => true,
            'message' => 'Creator recommendations retrieved successfully.',
            'data' => $data->toArray(),
            'meta' => [
                'current_page' => $paginator->currentPage(),
                'per_page' => $paginator->perPage(),
                'total' => $isAvailabilityFiltering ? null : $paginator->total(),
                'last_page' => $isAvailabilityFiltering ? null : $paginator->lastPage(),
                'has_more' => $isAvailabilityFiltering ? ($data->count() === $perPage) : $paginator->hasMorePages(),
            ]
        ], 200);
    }

    public function getServiceCategories()
    {
        $categories = \App\Models\CreatorService::where('status', 'active')
            ->pluck('category')
            ->map(fn($c) => strtolower($c) === 'eo_event_package' ? 'Event' : $c)
            ->filter()
            ->unique()
            ->values();

        return response()->json([
            'status' => true,
            'message' => 'Service categories retrieved successfully.',
            'data' => $categories
        ], 200);
    }
}
