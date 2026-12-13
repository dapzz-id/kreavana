<?php

namespace App\Http\Controllers;

use Illuminate\Http\Request;
use App\Services\AdminService;
use App\Http\Requests\RejectApplicationRequest;
use App\Traits\ApiResponse;
use Exception;

class AdminController extends Controller
{
    use ApiResponse;

    protected AdminService $adminService;

    public function __construct(AdminService $adminService)
    {
        $this->adminService = $adminService;
    }

    public function getApplications(Request $request)
    {
        $status = $request->query('status');
        $applications = $this->adminService->getApplications($status);

        return $this->successResponse('Data pengajuan berhasil diambil', $applications->toArray());
    }

    public function approveApplication($id)
    {
        try {
            $this->adminService->approveApplication($id);
            return $this->successResponse('Pengajuan berhasil disetujui.', [
                'id' => $id,
                'status' => 'approved',
            ]);
        } catch (Exception $e) {
            return $this->errorResponse($e->getMessage(), $e->getCode() ?: 500);
        }
    }

    public function rejectApplication(RejectApplicationRequest $request, $id)
    {
        try {
            $this->adminService->rejectApplication($id, $request->admin_note);
            return $this->successResponse('Pengajuan berhasil ditolak.', [
                'id' => $id,
                'status' => 'rejected',
            ]);
        } catch (Exception $e) {
            return $this->errorResponse($e->getMessage(), $e->getCode() ?: 500);
        }
    }

    public function getSystemLogs()
    {
        $logs = \App\Models\SystemLog::orderBy('created_at', 'desc')->take(10)->get();
        return $this->successResponse('System logs berhasil diambil', $logs->toArray());
    }

    public function getDashboardSummary()
    {
        try {
            $totalUsers = \App\Models\User::count();
            $totalCreators = \App\Models\User::where('role', 'creator')
                ->where('is_creator_approved', true)
                ->count();
            $completedProjects = \App\Models\JobContract::whereIn('contract_status', ['completed'])
                ->count();
            $pendingApplications = \App\Models\CreatorApplication::where('status', 'pending')
                ->count();
            $activeOpportunities = \App\Models\Opportunity::where('status', 'open')
                ->count();
            $totalDisputes = \App\Models\DisputeCase::where('status', '!=', 'resolved')
                ->count();
            $walletVolume = (float) \App\Models\WalletTransaction::whereIn('type', ['topup', 'transfer', 'payment'])
                ->whereIn('status', ['completed', 'success'])
                ->sum('amount');
            $newUsersThisWeek = \App\Models\User::where('created_at', '>=', now()->subDays(7))
                ->count();

            return $this->successResponse('Dashboard summary berhasil diambil', [
                'total_users'              => $totalUsers,
                'active_creators'          => $totalCreators,
                'completed_projects'       => $completedProjects,
                'pending_applications'     => $pendingApplications,
                'active_opportunities'     => $activeOpportunities,
                'open_disputes'            => $totalDisputes,
                'wallet_volume_idr'        => $walletVolume,
                'new_users_this_week'      => $newUsersThisWeek,
                'total_referrals'          => \App\Models\ReferralLog::count(),
            ]);
        } catch (Exception $e) {
            return $this->errorResponse($e->getMessage(), 500);
        }
    }

    /**
     * Admin: list recorded user referrals (paginated, database-backed).
     * GET /api/admin/referrals
     */
    public function getReferrals(Request $request)
    {
        $validated = $request->validate([
            'search' => 'nullable|string|max:100',
            'per_page' => 'nullable|integer|min:1|max:50',
            'page' => 'nullable|integer|min:1',
        ]);

        $perPage = (int) ($validated['per_page'] ?? 15);
        $search = trim((string) ($validated['search'] ?? ''));

        $query = \App\Models\ReferralLog::query()
            ->with([
                'referrer:id,name,username,email,avatar_url,referral_code,role',
                'referredUser:id,name,username,email,avatar_url,role,affiliated_institution_id,created_at',
                'referredUser.affiliatedInstitution:id,name,institution_code',
            ])
            ->orderByDesc('created_at');

        if ($search !== '') {
            $pattern = '%' . strtolower($search) . '%';
            $query->where(function ($q) use ($pattern) {
                $q->whereRaw('LOWER(referral_code_used) LIKE ?', [$pattern])
                    ->orWhereHas('referrer', function ($rq) use ($pattern) {
                        $rq->whereRaw('LOWER(name) LIKE ?', [$pattern])
                            ->orWhereRaw('LOWER(username) LIKE ?', [$pattern])
                            ->orWhereRaw('LOWER(email) LIKE ?', [$pattern]);
                    })
                    ->orWhereHas('referredUser', function ($uq) use ($pattern) {
                        $uq->whereRaw('LOWER(name) LIKE ?', [$pattern])
                            ->orWhereRaw('LOWER(username) LIKE ?', [$pattern])
                            ->orWhereRaw('LOWER(email) LIKE ?', [$pattern]);
                    });
            });
        }

        $paginated = $query->paginate($perPage);

        $items = collect($paginated->items())->map(function (\App\Models\ReferralLog $log) {
            $referrer = $log->referrer;
            $referred = $log->referredUser;
            $institution = $referred?->affiliatedInstitution;

            return [
                'id' => $log->id,
                'referral_code_used' => $log->referral_code_used,
                'status' => $log->status,
                'created_at' => $log->created_at?->toIso8601String(),
                'referrer' => $referrer ? [
                    'id' => $referrer->id,
                    'name' => $referrer->name,
                    'username' => $referrer->username,
                    'email' => $referrer->email,
                    'avatar_url' => $referrer->avatar_url,
                    'referral_code' => $referrer->referral_code,
                    'role' => $referrer->role instanceof \BackedEnum ? $referrer->role->value : (string) $referrer->role,
                ] : null,
                'referred_user' => $referred ? [
                    'id' => $referred->id,
                    'name' => $referred->name,
                    'username' => $referred->username,
                    'email' => $referred->email,
                    'avatar_url' => $referred->avatar_url,
                    'role' => $referred->role instanceof \BackedEnum ? $referred->role->value : (string) $referred->role,
                    'affiliated_institution' => $institution ? [
                        'id' => $institution->id,
                        'name' => $institution->name,
                        'institution_code' => $institution->institution_code,
                    ] : null,
                ] : null,
            ];
        })->values()->all();

        $totalReferrals = \App\Models\ReferralLog::count();
        $uniqueReferrers = \App\Models\ReferralLog::distinct('referrer_id')->count('referrer_id');
        $referralsThisMonth = \App\Models\ReferralLog::where('created_at', '>=', now()->startOfMonth())->count();

        return $this->successResponse('Catatan referral berhasil diambil.', [
            'summary' => [
                'total_referrals' => $totalReferrals,
                'unique_referrers' => $uniqueReferrers,
                'referrals_this_month' => $referralsThisMonth,
            ],
            'items' => $items,
            'pagination' => [
                'current_page' => $paginated->currentPage(),
                'last_page' => $paginated->lastPage(),
                'per_page' => $paginated->perPage(),
                'total' => $paginated->total(),
            ],
        ]);
    }
}
