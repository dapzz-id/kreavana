<?php

namespace App\Http\Controllers;

use Illuminate\Http\Request;
use App\Contracts\DashboardServiceInterface;
use App\Services\EditorDashboardService;
use App\Services\EoDashboardService;
use App\Services\InstitutionDashboardService;
use App\Services\OpportunityService;
use App\Services\PhotographerDashboardService;
use App\Services\VideographerDashboardService;
use App\Services\WoDashboardService;
use App\Traits\ApiResponse;

class DashboardController extends Controller
{
    use ApiResponse;

    protected DashboardServiceInterface $dashboardService;
    protected OpportunityService $opportunityService;
    protected EoDashboardService $eoDashboardService;
    protected PhotographerDashboardService $photographerDashboardService;
    protected VideographerDashboardService $videographerDashboardService;
    protected WoDashboardService $woDashboardService;
    protected InstitutionDashboardService $institutionDashboardService;
    protected EditorDashboardService $editorDashboardService;

    public function __construct(
        DashboardServiceInterface $dashboardService,
        OpportunityService $opportunityService,
        ?EoDashboardService $eoDashboardService = null,
        ?PhotographerDashboardService $photographerDashboardService = null,
        ?VideographerDashboardService $videographerDashboardService = null,
        ?WoDashboardService $woDashboardService = null,
        ?InstitutionDashboardService $institutionDashboardService = null,
        ?EditorDashboardService $editorDashboardService = null
    ) {
        $this->dashboardService = $dashboardService;
        $this->opportunityService = $opportunityService;
        $this->eoDashboardService = $eoDashboardService ?? app(EoDashboardService::class);
        $this->photographerDashboardService = $photographerDashboardService ?? app(PhotographerDashboardService::class);
        $this->videographerDashboardService = $videographerDashboardService ?? app(VideographerDashboardService::class);
        $this->woDashboardService = $woDashboardService ?? app(WoDashboardService::class);
        $this->institutionDashboardService = $institutionDashboardService ?? app(InstitutionDashboardService::class);
        $this->editorDashboardService = $editorDashboardService ?? app(EditorDashboardService::class);
    }

    public function stats(Request $request)
    {
        $subRoleSlug = $request->query('sub_role_slug');
        $roleType = $request->query('role_type');

        if (!$subRoleSlug || !$roleType) {
            return $this->errorResponse('Parameter sub_role_slug dan role_type wajib diisi.', 400);
        }

        $stats = $this->dashboardService->getStats($subRoleSlug, $roleType);

        return $this->successResponse('Statistik berhasil diambil', $stats);
    }

    public function opportunities(Request $request)
    {
        $subRoleSlug = $request->query('sub_role_slug', 'all');
        if ($subRoleSlug === 'general') {
            $subRoleSlug = 'all';
        }
        $type = $request->query('type');
        $limit = (int) $request->query('limit', 50);

        // Uses the same service to fetch the lightweight list without eager loading full users
        $opportunities = $this->opportunityService->getList($subRoleSlug, $type, $limit);

        return $this->successResponse('Peluang berhasil diambil', $opportunities->toArray());
    }

    public function overview(Request $request)
    {
        $user = auth('api')->user();
        $userId = $user ? $user->id : 'guest';
        $roleType = $user ? ($request->query('role_type', $user->role->value ?? 'user')) : 'guest';

        $overview = $this->dashboardService->getClientDashboardOverview($userId, $roleType);

        if ($user && $this->eoDashboardService->isEventOrganizer($user)) {
            $eoWorkspace = $this->eoDashboardService->getWorkspaceForUser($user);
            $overview['summary'] = array_merge($overview['summary'] ?? [], $eoWorkspace['summary']);
            $overview['eo_workspace'] = $eoWorkspace;
        }

        if ($user && $this->photographerDashboardService->isPhotographer($user)) {
            $photoWorkspace = $this->photographerDashboardService->getWorkspaceForUser($user);
            $overview['summary'] = array_merge($overview['summary'] ?? [], $photoWorkspace['summary']);
            $overview['photographer_workspace'] = $photoWorkspace;
        }

        if ($user && $this->videographerDashboardService->isVideographer($user)) {
            $videoWorkspace = $this->videographerDashboardService->getWorkspaceForUser($user);
            $overview['summary'] = array_merge($overview['summary'] ?? [], $videoWorkspace['summary']);
            $overview['videographer_workspace'] = $videoWorkspace;
        }

        if ($user && $this->woDashboardService->isWeddingOrganizer($user)) {
            $woWorkspace = $this->woDashboardService->getWorkspaceForUser($user);
            $overview['summary'] = array_merge($overview['summary'] ?? [], $woWorkspace['summary']);
            $overview['wo_workspace'] = $woWorkspace;
        }

        if ($user && $this->institutionDashboardService->isInstitution($user)) {
            $instWorkspace = $this->institutionDashboardService->getWorkspaceForUser($user);
            $overview['summary'] = array_merge($overview['summary'] ?? [], $instWorkspace['summary']);
            $overview['institution_workspace'] = $instWorkspace;
        }

        if ($user && $this->editorDashboardService->isEditor($user)) {
            $editorWorkspace = $this->editorDashboardService->getWorkspaceForUser($user);
            $overview['summary'] = array_merge($overview['summary'] ?? [], $editorWorkspace['summary']);
            $overview['editor_workspace'] = $editorWorkspace;
        }

        return $this->successResponse('Ringkasan dashboard klien berhasil diambil', $overview);
    }
}
