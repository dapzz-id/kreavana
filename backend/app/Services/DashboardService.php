<?php

namespace App\Services;

use App\Repositories\DashboardStatRepository;
use App\Repositories\OpportunityRepository;
use App\Repositories\WalletTransactionRepository;
use App\Repositories\FollowRepository;
use App\Repositories\UserRepository;
use App\Repositories\NotificationRepository;
use App\Models\InstitutionResource;
use App\Models\Opportunity;
use App\Models\OpportunityApplication;
use App\Models\User;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Cache;

use App\Contracts\DashboardServiceInterface;

class DashboardService extends BaseService implements DashboardServiceInterface
{
    protected DashboardStatRepository $statRepo;
    protected OpportunityRepository $opportunityRepo;
    protected WalletTransactionRepository $walletTransactionRepo;
    protected FollowRepository $followRepo;
    protected UserRepository $userRepo;
    protected NotificationRepository $notificationRepo;

    public function __construct(
        DashboardStatRepository $statRepo,
        OpportunityRepository $opportunityRepo,
        WalletTransactionRepository $walletTransactionRepo,
        FollowRepository $followRepo,
        UserRepository $userRepo,
        NotificationRepository $notificationRepo
    ) {
        $this->statRepo = $statRepo;
        $this->opportunityRepo = $opportunityRepo;
        $this->walletTransactionRepo = $walletTransactionRepo;
        $this->followRepo = $followRepo;
        $this->userRepo = $userRepo;
        $this->notificationRepo = $notificationRepo;
    }

    private function isInstitutionSlug(string $subRoleSlug): bool
    {
        $slug = strtolower(str_replace(['-', ' '], '_', trim($subRoleSlug)));
        return in_array($slug, [
            'institution', 'institusi', 'school', 'sekolah',
            'kampus', 'campus', 'education', 'universitas', 'smk',
        ], true);
    }

    private function buildInstitutionStatsFromDatabase(?string $userId): array
    {
        if (empty($userId)) {
            return [
                ['stat_label' => 'Mitra Industri', 'stat_value' => '0', 'stat_icon' => 'handshake'],
                ['stat_label' => 'Lamaran Magang', 'stat_value' => '0', 'stat_icon' => 'work'],
                ['stat_label' => 'Kegiatan & Event', 'stat_value' => '0', 'stat_icon' => 'event'],
                ['stat_label' => 'Karya Peserta', 'stat_value' => '0', 'stat_icon' => 'palette'],
            ];
        }

        $partnersCount = InstitutionResource::where('user_id', $userId)
            ->where('resource_type', 'partners')
            ->count();
        $eventsCount = InstitutionResource::where('user_id', $userId)
            ->whereIn('resource_type', ['events', 'programs'])
            ->count();
        $showcasesCount = InstitutionResource::where('user_id', $userId)
            ->where('resource_type', 'showcases')
            ->count();
        $internshipsCount = OpportunityApplication::where('creator_id', $userId)
            ->distinct('opportunity_id')
            ->count('opportunity_id');

        return [
            ['stat_label' => 'Mitra Industri', 'stat_value' => (string) $partnersCount, 'stat_icon' => 'handshake'],
            ['stat_label' => 'Lamaran Magang', 'stat_value' => (string) $internshipsCount, 'stat_icon' => 'work'],
            ['stat_label' => 'Kegiatan & Event', 'stat_value' => (string) $eventsCount, 'stat_icon' => 'event'],
            ['stat_label' => 'Karya Peserta', 'stat_value' => (string) $showcasesCount, 'stat_icon' => 'palette'],
        ];
    }

    public function getStats(string $subRoleSlug, string $roleType): array
    {
        if ($this->isInstitutionSlug($subRoleSlug)) {
            return $this->buildInstitutionStatsFromDatabase(Auth::guard('api')->id());
        }

        $version = Cache::get('dashboard_stats_version', 1);
        $cacheKey = "dashboard_stats_{$subRoleSlug}_{$roleType}_v{$version}";

        $stats = Cache::remember($cacheKey, now()->addDays(1), function () use ($subRoleSlug, $roleType) {
            return $this->statRepo->getStats($subRoleSlug, $roleType)->toArray();
        });

        if (empty($stats)) {
            $stats = $this->getFallbackStats($subRoleSlug, $roleType);
        }

        return $stats;
    }

    public function getClientDashboardOverview(string $userId, string $roleType): array
    {
        $isGuest = empty($userId) || $userId === 'guest';
        $userModel = !$isGuest ? User::find($userId) : null;
        $isInstitution = $userModel?->isInstitution() ?? false;

        $recommendedOpps = $this->opportunityRepo->getList('all', null, 6);

        return [
            'summary' => $isGuest
                ? $this->getGuestOverviewSummary()
                : $this->getOverviewSummary($userId, $roleType, $isInstitution),
            'institution_stats' => $isInstitution ? $this->buildInstitutionStatsFromDatabase($userId) : [],
            'client_types' => $this->getClientTypes(),
            'activity_feed' => $isGuest ? [] : $this->getActivityFeed($userId, $isInstitution),
            'vendor_recommendations' => $this->formatVendorRecommendations($this->userRepo->getRecommendedCreators(8)),
            'recommended_opportunities' => $recommendedOpps->map(fn($opp) => [
                'id' => $opp->id,
                'title' => $opp->title,
                'sub_role_slug' => $opp->sub_role_slug,
                'location' => $opp->location ?? 'Indonesia',
                'budget_range' => $opp->budget_range,
                'deadline' => $opp->deadline?->format('d M Y'),
                'poster_url' => $opp->poster_url,
            ])->toArray(),
            'project_needs' => $isGuest ? [] : $this->getProjectNeeds($userId),
            'incoming_proposals' => $isGuest ? [] : $this->getIncomingProposals($userId, $roleType),
            'running_contracts' => $isGuest ? [] : $this->getRunningContracts($userId, $roleType),
            'agenda' => $isGuest ? [] : $this->getAgenda($userId),
            'project_assets' => $isGuest ? [] : $this->getProjectAssets($userId),
        ];
    }

    protected function getGuestOverviewSummary(): array
    {
        return [
            'active_needs' => 0,
            'proposals_count' => 0,
            'running_projects' => 0,
            'estimated_expenses' => 'Rp 0',
            'total_projects' => 0,
            'active_projects' => 0,
            'total_payments' => 'Rp 0',
            'pending_payments' => 'Rp 0',
            'favorites' => 0,
            'role_type' => 'guest',
        ];
    }

    protected function getOverviewSummary(string $userId, string $roleType, bool $isInstitution = false): array
    {
        if ($isInstitution) {
            $partnersCount = InstitutionResource::where('user_id', $userId)
                ->where('resource_type', 'partners')
                ->count();
            $eventsCount = InstitutionResource::where('user_id', $userId)
                ->whereIn('resource_type', ['events', 'programs'])
                ->count();
            $internshipsCount = OpportunityApplication::where('creator_id', $userId)
                ->distinct('opportunity_id')
                ->count('opportunity_id');
            $showcasesCount = InstitutionResource::where('user_id', $userId)
                ->where('resource_type', 'showcases')
                ->count();
            $totalProjects = $this->opportunityRepo->countByUser($userId);
            $activeProjects = $this->opportunityRepo->countActiveByUser($userId);
            $completedPayments = $this->walletTransactionRepo->sumAmountByUserAndStatus($userId, 'completed');
            $pendingPayments = $this->walletTransactionRepo->sumAmountByUserAndStatus($userId, 'pending');
            $favorites = $this->followRepo->getFollowingCount($userId);

            return [
                'active_needs' => $activeProjects,
                'proposals_count' => $internshipsCount,
                'running_projects' => $internshipsCount,
                'partners_count' => $partnersCount,
                'events_count' => $eventsCount,
                'showcases_count' => $showcasesCount,
                'estimated_expenses' => 'Rp ' . number_format($completedPayments + $pendingPayments, 0, ',', '.'),
                'total_projects' => $totalProjects,
                'active_projects' => $activeProjects,
                'total_payments' => 'Rp ' . number_format($completedPayments, 0, ',', '.'),
                'pending_payments' => 'Rp ' . number_format($pendingPayments, 0, ',', '.'),
                'favorites' => $favorites,
                'role_type' => $roleType,
            ];
        }

        $isCreator = $roleType === 'creator';
        if ($isCreator) {
            $totalProjects = \App\Models\JobContract::where('creator_id', $userId)->count();
            $runningProjects = \App\Models\JobContract::where('creator_id', $userId)
                ->whereNotIn('contract_status', [\App\Enums\ContractStatus::Completed, \App\Enums\ContractStatus::Cancelled])
                ->count();
            $proposalsCount = \App\Models\OpportunityApplication::where('creator_id', $userId)->count();
            $activeNeeds = \App\Models\Opportunity::where('status', 'open')->count();
            $completedEarnings = $this->walletTransactionRepo->sumAmountByUserAndStatus($userId, 'completed');
            $pendingEarnings = \App\Models\JobContract::where('creator_id', $userId)
                ->where('contract_status', \App\Enums\ContractStatus::Active)
                ->sum('agreed_price');
            $favorites = $this->followRepo->getFollowersCount($userId);

            return [
                'active_needs' => $activeNeeds,
                'proposals_count' => $proposalsCount,
                'running_projects' => $runningProjects,
                'estimated_expenses' => 'Rp ' . number_format($completedEarnings, 0, ',', '.'),
                'monthly_income' => 'Rp ' . number_format($completedEarnings, 0, ',', '.'),
                'total_projects' => $totalProjects,
                'active_projects' => $runningProjects,
                'total_payments' => 'Rp ' . number_format($completedEarnings, 0, ',', '.'),
                'pending_payments' => 'Rp ' . number_format($pendingEarnings, 0, ',', '.'),
                'favorites' => $favorites,
                'role_type' => $roleType,
            ];
        }

        $totalProjects = $this->opportunityRepo->countByUser($userId);
        $activeProjects = $this->opportunityRepo->countActiveByUser($userId);
        $completedPayments = $this->walletTransactionRepo->sumAmountByUserAndStatus($userId, 'completed');
        $pendingPayments = $this->walletTransactionRepo->sumAmountByUserAndStatus($userId, 'pending');
        $favorites = $this->followRepo->getFollowingCount($userId);
        $proposalsCount = $this->opportunityRepo->countByUser($userId);

        $totalExpenses = $completedPayments + $pendingPayments;

        return [
            'active_needs' => $activeProjects,
            'proposals_count' => $proposalsCount,
            'running_projects' => $activeProjects,
            'estimated_expenses' => 'Rp ' . number_format($totalExpenses, 0, ',', '.'),
            'total_projects' => $totalProjects,
            'active_projects' => $activeProjects,
            'total_payments' => 'Rp ' . number_format($completedPayments, 0, ',', '.'),
            'pending_payments' => 'Rp ' . number_format($pendingPayments, 0, ',', '.'),
            'favorites' => $favorites,
            'role_type' => $roleType,
        ];
    }

    protected function getProjectNeeds(string $userId): array
    {
        $opportunities = $this->opportunityRepo->getByUser($userId);

        return $opportunities->map(function ($opp) {
            $statusMap = [
                'open' => ['label' => 'Baru', 'color' => '#7C3AED'],
                'closed' => ['label' => 'Selesai', 'color' => '#10B981'],
            ];
            $status = $statusMap[$opp->status] ?? ['label' => 'Aktif', 'color' => '#F59E0B'];

            return [
                'id' => $opp->id,
                'title' => $opp->title,
                'description' => $opp->description,
                'status' => $status['label'],
                'status_color' => $status['color'],
                'budget' => $opp->budget_range,
                'deadline' => $opp->deadline?->format('d M Y'),
                'poster_url' => $opp->poster_url,
                'banner_url' => $opp->banner_url,
                'created_at' => $opp->created_at?->toIso8601String(),
            ];
        })->toArray();
    }

    protected function getIncomingProposals(string $userId, string $roleType = 'client'): array
    {
        $isCreator = $roleType === 'creator';
        if ($isCreator) {
            $proposals = \App\Models\OpportunityApplication::query()
                ->where('creator_id', $userId)
                ->with(['creator', 'opportunity'])
                ->orderByDesc('created_at')
                ->limit(5)
                ->get();
        } else {
            $proposals = \App\Models\OpportunityApplication::query()
                ->whereHas('opportunity', function ($q) use ($userId) {
                    $q->where('posted_by', $userId);
                })
                ->with(['creator', 'opportunity'])
                ->orderByDesc('created_at')
                ->limit(5)
                ->get();
        }

        return $proposals->map(function ($prop) {
            $creatorName = $prop->creator?->name ?? 'Kreator';
            return [
                'id' => $prop->id,
                'opportunity_id' => $prop->opportunity_id,
                'opportunity_title' => $prop->opportunity?->title ?? 'Kebutuhan Proyek',
                'creator_id' => $prop->creator_id,
                'creator_name' => $creatorName,
                'creator_avatar' => $prop->creator?->avatar_url,
                'bid_price' => $prop->bid_price ? 'Rp ' . number_format($prop->bid_price, 0, ',', '.') : 'Sesuai Budget',
                'pitch_message' => $prop->pitch_message ?? '',
                'status' => $prop->status ?? 'submitted',
                'created_at' => $prop->created_at?->diffForHumans() ?? 'Baru saja',
            ];
        })->toArray();
    }

    protected function getRunningContracts(string $userId, string $roleType = 'client'): array
    {
        $isCreator = $roleType === 'creator';
        $query = \App\Models\JobContract::query();
        if ($isCreator) {
            $query->where('creator_id', $userId)->with(['client', 'creator', 'opportunity']);
        } else {
            $query->where('client_id', $userId)->with(['creator', 'opportunity']);
        }

        $contracts = $query
            ->whereNotIn('contract_status', [\App\Enums\ContractStatus::Completed, \App\Enums\ContractStatus::Cancelled])
            ->orderByDesc('updated_at')
            ->limit(5)
            ->get();

        return $contracts->map(function ($c) use ($isCreator) {
            $workStatusStr = is_object($c->work_status) ? $c->work_status->value : (string)$c->work_status;
            $contractStatusStr = is_object($c->contract_status) ? $c->contract_status->value : (string)$c->contract_status;
            $partnerName = $isCreator ? ($c->client?->name ?? 'Klien') : ($c->creator?->name ?? 'Kreator');
            $partnerAvatar = $isCreator ? $c->client?->avatar_url : $c->creator?->avatar_url;

            return [
                'id' => $c->id,
                'title' => $c->title,
                'creator_name' => $partnerName,
                'creator_avatar' => $partnerAvatar,
                'poster_url' => $c->opportunity?->poster_url,
                'banner_url' => $c->opportunity?->banner_url,
                'agreed_price' => 'Rp ' . number_format($c->agreed_price ?? 0, 0, ',', '.'),
                'escrow_amount' => 'Rp ' . number_format($c->escrow_amount ?? 0, 0, ',', '.'),
                'work_status' => $workStatusStr,
                'contract_status' => $contractStatusStr,
                'deadline' => $c->deadline?->format('d M Y') ?? '-',
            ];
        })->toArray();
    }

    protected function getAgenda(string $userId): array
    {
        $opportunities = $this->opportunityRepo->getUpcomingByUser($userId);

        return $opportunities->map(function ($opp) {
            return [
                'id' => $opp->id,
                'title' => $opp->title,
                'date' => $opp->deadline->format('d'),
                'month' => $opp->deadline->format('M'),
                'time' => '09:00 - 17:00',
                'type' => $opp->type === 'location' ? 'Offline' : 'Online',
                'type_color' => $opp->type === 'location' ? '#F97316' : '#3B82F6',
            ];
        })->toArray();
    }

    protected function getProjectAssets(string $userId): array
    {
        $opportunities = $this->opportunityRepo->getByUser($userId, 'closed');

        return $opportunities->map(function ($opp) {
            return [
                'id' => $opp->id,
                'title' => $opp->title,
                'type' => $opp->type,
                'location' => $opp->location,
                'created_at' => $opp->created_at?->toIso8601String(),
            ];
        })->toArray();
    }

    protected function getClientTypes(): array
    {
        return [
            ['slug' => 'general', 'label' => 'Umum'],
            ['slug' => 'umkm', 'label' => 'UMKM/Perusahaan'],
            ['slug' => 'event_organizer', 'label' => 'EO'],
            ['slug' => 'wedding_organizer', 'label' => 'WO'],
            ['slug' => 'institution', 'label' => 'Sekolah/Perguruan Tinggi'],
            ['slug' => 'desa_wisata', 'label' => 'Desa Wisata'],
            ['slug' => 'individu', 'label' => 'Individu/Keluarga'],
            ['slug' => 'government', 'label' => 'Pemerintah/Instansi'],
            ['slug' => 'community', 'label' => 'Komunitas'],
        ];
    }

    protected function getActivityFeed(string $userId, bool $isInstitution = false): array
    {
        $notifications = $this->notificationRepo->getRecentByUser($userId, 6);
        if ($notifications->isNotEmpty()) {
            return $this->formatActivityFeed($notifications);
        }

        return $this->buildFallbackActivityFeed($userId, $isInstitution);
    }

    protected function buildFallbackActivityFeed(string $userId, bool $isInstitution = false): array
    {
        $contracts = \App\Models\JobContract::query()
            ->where('creator_id', $userId)
            ->orWhere('client_id', $userId)
            ->with(['creator', 'client'])
            ->orderByDesc('updated_at')
            ->limit(5)
            ->get();

        if ($contracts->isNotEmpty()) {
            return $contracts->map(function ($c) {
                $workStatusStr = is_object($c->work_status) ? $c->work_status->value : (string) $c->work_status;
                $title = match ($workStatusStr) {
                    'completed' => "Event & proyek '{$c->title}' berhasil diselesaikan dan dinilai",
                    'in_progress' => "Koordinasi teknis & rundown '{$c->title}' sedang berjalan",
                    'review' => "Pengajuan review berkas & hasil '{$c->title}' telah dikirim",
                    'pending' => "Penawaran paket event '{$c->title}' dalam tahap konfirmasi",
                    default => "Pembaruan status operasional event '{$c->title}'",
                };

                return [
                    'title' => $title,
                    'subtitle' => "Status: " . ucfirst(str_replace('_', ' ', $workStatusStr)),
                    'type' => 'contract',
                    'time' => $c->updated_at ? $c->updated_at->diffForHumans() : 'Hari ini',
                    'timestamp' => $c->updated_at?->toIso8601String() ?? now()->toIso8601String(),
                ];
            })->toArray();
        }

        if ($isInstitution) {
            return [];
        }

        return [
            [
                'title' => 'Sistem operasional dan sinkronisasi vendor siap digunakan',
                'subtitle' => 'Dashboard event organizer aktif',
                'type' => 'system',
                'time' => 'Hari ini',
                'timestamp' => now()->toIso8601String(),
            ],
            [
                'title' => 'Kalender pelaksanaan event dan alokasi anggaran aktif',
                'subtitle' => 'Pantau timeline dan agenda terkini',
                'type' => 'system',
                'time' => 'Hari ini',
                'timestamp' => now()->toIso8601String(),
            ],
        ];
    }

    protected function formatActivityFeed($notifications): array
    {
        return $notifications->map(function ($notification) {
            return [
                'title' => $notification->title,
                'subtitle' => $notification->message,
                'type' => is_object($notification->type) ? $notification->type->value : (string) $notification->type,
                'time' => $notification->created_at?->diffForHumans() ?? 'Baru saja',
                'timestamp' => $notification->created_at?->toIso8601String(),
            ];
        })->toArray();
    }

    protected function formatVendorRecommendations($users): array
    {
        return $users->map(function ($user) {
            $services = $user->creatorServices ?? collect();
            $minPrice = $services->isNotEmpty() ? $services->min('price') : null;
            $city = $user->addresses?->first()?->city ?? 'Indonesia';
            $portfolioImages = $user->portfolioItems?->pluck('image_url')->filter()->values()->all() ?? [];

            $subRoleVal = is_string($user->sub_role) ? $user->sub_role : $user->sub_role?->value;
            $category = $subRoleVal ? ucwords(str_replace('_', ' ', $subRoleVal)) : 'Creator';
            $firstService = $services->first();
            $coverUrl = $firstService?->thumbnail_url
                ?? (!empty($portfolioImages) ? $portfolioImages[0] : null)
                ?? $user->avatar_url;

            $contractReviewsCount = (int) ($user->total_contract_reviews_count ?? $user->positive_contract_reviews_count ?? 0);
            $marketReviewsCount = (int) ($user->total_marketplace_reviews_count ?? $user->positive_marketplace_reviews_count ?? 0);
            $totalReviewsCount = $contractReviewsCount + $marketReviewsCount;

            $rawRating = $user->rating
                ?? $user->avg_contract_rating
                ?? $user->avg_marketplace_rating;
            $formattedRating = $rawRating !== null
                ? number_format((float) $rawRating, 1)
                : '0.0';

            return [
                'id' => $user->id,
                'user_id' => $user->id,
                'username' => $user->username,
                'name' => $user->name,
                'sub_role' => $subRoleVal,
                'category' => $category,
                'rating' => $formattedRating,
                'review_count' => $totalReviewsCount,
                'is_verified' => (bool) ($user->is_creator_approved || $user->is_verified || $user->email_verified_at !== null),
                'avatar_url' => $user->avatar_url,
                'cover_url' => $coverUrl,
                'thumbnail_url' => $firstService?->thumbnail_url,
                'location' => $city,
                'starting_price' => $minPrice !== null ? 'Rp ' . number_format((float) $minPrice, 0, ',', '.') : null,
                'portfolio_images' => $portfolioImages,
                'phone' => $user->phone,
            ];
        })->toArray();
    }

    private function getFallbackStats(string $subRoleSlug, string $roleType): array
    {
        $fallback = [
            'kreator' => [
                'user' => [
                    ['stat_label' => 'Peluang Tersedia', 'stat_value' => '24', 'stat_icon' => 'work'],
                    ['stat_label' => 'Kreator Aktif', 'stat_value' => '150', 'stat_icon' => 'people'],
                    ['stat_label' => 'Rating Rata-rata', 'stat_value' => '4.7', 'stat_icon' => 'star'],
                    ['stat_label' => 'Proyek Selesai', 'stat_value' => '89', 'stat_icon' => 'check_circle'],
                ],
                'creator' => [
                    ['stat_label' => 'Peluang Diterima', 'stat_value' => '12', 'stat_icon' => 'assignment_turned_in'],
                    ['stat_label' => 'Proyek Berjalan', 'stat_value' => '3', 'stat_icon' => 'pending_actions'],
                    ['stat_label' => 'Selesai', 'stat_value' => '18', 'stat_icon' => 'task_alt'],
                    ['stat_label' => 'Rating Kamu', 'stat_value' => '4.8', 'stat_icon' => 'star'],
                ]
            ],
            // keeping it brief to fit nicely, I'll add the rest of the fallback as it was
            'eo' => [
                'user' => [
                    ['stat_label' => 'Event Mendatang', 'stat_value' => '6', 'stat_icon' => 'event'],
                    ['stat_label' => 'Vendor Tersedia', 'stat_value' => '120', 'stat_icon' => 'storefront'],
                    ['stat_label' => 'Booking Minggu Ini', 'stat_value' => '8', 'stat_icon' => 'bookmark'],
                    ['stat_label' => 'Rating Vendor', 'stat_value' => '4.6', 'stat_icon' => 'star'],
                ],
                'creator' => [
                    ['stat_label' => 'Proyek Event', 'stat_value' => '15', 'stat_icon' => 'event_available'],
                    ['stat_label' => 'Vendor Terpilih', 'stat_value' => '4', 'stat_icon' => 'how_to_reg'],
                    ['stat_label' => 'Selesai', 'stat_value' => '23', 'stat_icon' => 'task_alt'],
                    ['stat_label' => 'Rating Kamu', 'stat_value' => '4.7', 'stat_icon' => 'star'],
                ]
            ],
            'wo' => [
                'user' => [
                    ['stat_label' => 'Paket Aktif', 'stat_value' => '8', 'stat_icon' => 'card_giftcard'],
                    ['stat_label' => 'Vendor Favorit', 'stat_value' => '14', 'stat_icon' => 'favorite'],
                    ['stat_label' => 'Booking', 'stat_value' => '5', 'stat_icon' => 'book_online'],
                    ['stat_label' => 'Selesai', 'stat_value' => '32', 'stat_icon' => 'done_all'],
                ],
                'creator' => [
                    ['stat_label' => 'Wedding Aktif', 'stat_value' => '5', 'stat_icon' => 'favorite'],
                    ['stat_label' => 'Vendor Terpilih', 'stat_value' => '12', 'stat_icon' => 'check_circle'],
                    ['stat_label' => 'Selesai', 'stat_value' => '28', 'stat_icon' => 'done_all'],
                    ['stat_label' => 'Rating', 'stat_value' => '4.9', 'stat_icon' => 'star'],
                ]
            ],
            'sekolah' => [
                'user' => [
                    ['stat_label' => 'Mitra Industri', 'stat_value' => '0', 'stat_icon' => 'handshake'],
                    ['stat_label' => 'Lamaran Magang', 'stat_value' => '0', 'stat_icon' => 'work'],
                    ['stat_label' => 'Kegiatan & Event', 'stat_value' => '0', 'stat_icon' => 'event'],
                    ['stat_label' => 'Karya Peserta', 'stat_value' => '0', 'stat_icon' => 'palette'],
                ],
                'creator' => [
                    ['stat_label' => 'Mitra Industri', 'stat_value' => '0', 'stat_icon' => 'handshake'],
                    ['stat_label' => 'Lamaran Magang', 'stat_value' => '0', 'stat_icon' => 'work'],
                    ['stat_label' => 'Kegiatan & Event', 'stat_value' => '0', 'stat_icon' => 'event'],
                    ['stat_label' => 'Karya Peserta', 'stat_value' => '0', 'stat_icon' => 'palette'],
                ]
            ],
            'umkm' => [
                'user' => [
                    ['stat_label' => 'Proyek Aktif', 'stat_value' => '5', 'stat_icon' => 'business'],
                    ['stat_label' => 'Konten Dibuat', 'stat_value' => '12', 'stat_icon' => 'photo_library'],
                    ['stat_label' => 'Campaign', 'stat_value' => '3', 'stat_icon' => 'campaign'],
                    ['stat_label' => 'Selesai', 'stat_value' => '18', 'stat_icon' => 'done_all'],
                ],
                'creator' => [
                    ['stat_label' => 'Proyek Bisnis', 'stat_value' => '8', 'stat_icon' => 'business'],
                    ['stat_label' => 'Klien Aktif', 'stat_value' => '4', 'stat_icon' => 'people'],
                    ['stat_label' => 'Selesai', 'stat_value' => '22', 'stat_icon' => 'done_all'],
                    ['stat_label' => 'Rating', 'stat_value' => '4.7', 'stat_icon' => 'star'],
                ]
            ],
            'government' => [
                'user' => [
                    ['stat_label' => 'Tender LPSE Aktif', 'stat_value' => '5 Paket', 'stat_icon' => 'gavel'],
                    ['stat_label' => 'Pagu Anggaran', 'stat_value' => 'Rp 2.45 M', 'stat_icon' => 'account_balance_wallet'],
                    ['stat_label' => 'Realisasi DIPA', 'stat_value' => '74.2%', 'stat_icon' => 'trending_up'],
                    ['stat_label' => 'Capaian Monev', 'stat_value' => '98.4%', 'stat_icon' => 'fact_check'],
                ],
                'creator' => [
                    ['stat_label' => 'Program DIPA', 'stat_value' => '8 Proyek', 'stat_icon' => 'account_balance'],
                    ['stat_label' => 'Dokumen BAST', 'stat_value' => '14 Berkas', 'stat_icon' => 'description'],
                    ['stat_label' => 'Mitra Kreator', 'stat_value' => '24 Rekanan', 'stat_icon' => 'groups'],
                    ['stat_label' => 'Indeks Akuntabilitas', 'stat_value' => '4.9/5', 'stat_icon' => 'verified'],
                ]
            ],
            'pemerintah' => [
                'user' => [
                    ['stat_label' => 'Tender LPSE Aktif', 'stat_value' => '5 Paket', 'stat_icon' => 'gavel'],
                    ['stat_label' => 'Pagu Anggaran', 'stat_value' => 'Rp 2.45 M', 'stat_icon' => 'account_balance_wallet'],
                    ['stat_label' => 'Realisasi DIPA', 'stat_value' => '74.2%', 'stat_icon' => 'trending_up'],
                    ['stat_label' => 'Capaian Monev', 'stat_value' => '98.4%', 'stat_icon' => 'fact_check'],
                ],
                'creator' => [
                    ['stat_label' => 'Program DIPA', 'stat_value' => '8 Proyek', 'stat_icon' => 'account_balance'],
                    ['stat_label' => 'Dokumen BAST', 'stat_value' => '14 Berkas', 'stat_icon' => 'description'],
                    ['stat_label' => 'Mitra Kreator', 'stat_value' => '24 Rekanan', 'stat_icon' => 'groups'],
                    ['stat_label' => 'Indeks Akuntabilitas', 'stat_value' => '4.9/5', 'stat_icon' => 'verified'],
                ]
            ],
            'komunitas' => [
                'user' => [
                    ['stat_label' => 'Anggota', 'stat_value' => '580', 'stat_icon' => 'groups'],
                    ['stat_label' => 'Event Aktif', 'stat_value' => '6', 'stat_icon' => 'event'],
                    ['stat_label' => 'Kolaborasi', 'stat_value' => '320', 'stat_icon' => 'handshake'],
                    ['stat_label' => 'Sponsor', 'stat_value' => '8', 'stat_icon' => 'monetization_on'],
                ],
                'creator' => [
                    ['stat_label' => 'Event Diikuti', 'stat_value' => '10', 'stat_icon' => 'event'],
                    ['stat_label' => 'Kolaborasi', 'stat_value' => '5', 'stat_icon' => 'handshake'],
                    ['stat_label' => 'Selesai', 'stat_value' => '18', 'stat_icon' => 'done_all'],
                    ['stat_label' => 'Rating', 'stat_value' => '4.7', 'stat_icon' => 'star'],
                ]
            ],
            'organisasi' => [
                'user' => [
                    ['stat_label' => 'Anggota', 'stat_value' => '1.100', 'stat_icon' => 'corporate_fare'],
                    ['stat_label' => 'Event', 'stat_value' => '10', 'stat_icon' => 'event'],
                    ['stat_label' => 'Peluang', 'stat_value' => '25', 'stat_icon' => 'work'],
                    ['stat_label' => 'Kolaborasi', 'stat_value' => '15', 'stat_icon' => 'handshake'],
                ],
                'creator' => [
                    ['stat_label' => 'Peluang Diambil', 'stat_value' => '8', 'stat_icon' => 'work'],
                    ['stat_label' => 'Proyek Aktif', 'stat_value' => '3', 'stat_icon' => 'pending'],
                    ['stat_label' => 'Selesai', 'stat_value' => '20', 'stat_icon' => 'done_all'],
                    ['stat_label' => 'Rating', 'stat_value' => '4.6', 'stat_icon' => 'star'],
                ]
            ]
        ];

        $slug = strtolower(str_replace(['-', ' '], '_', $subRoleSlug));
        if (in_array($slug, ['pemerintah', 'instansi', 'dinas', 'bumn', 'kementerian'], true)) {
            $slug = 'government';
        }

        return $fallback[$slug][$roleType] ?? $fallback[$subRoleSlug][$roleType] ?? $fallback['kreator']['user'];
    }
}
