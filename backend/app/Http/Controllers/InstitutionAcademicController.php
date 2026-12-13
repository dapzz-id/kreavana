<?php

namespace App\Http\Controllers;

use App\Enums\RoleType;
use App\Services\InstitutionDashboardService;
use App\Traits\ApiResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;

class InstitutionAcademicController extends Controller
{
    use ApiResponse;

    public function __construct(
        protected InstitutionDashboardService $institutionDashboardService
    ) {}

    /**
     * GET /api/institution/academic-profile
     * Returns multi-tenant Institution Portal workspace & academic profile from DB.
     */
    public function show()
    {
        $user = Auth::guard('api')->user();
        if (!$user) {
            return $this->errorResponse('Unauthenticated.', 401);
        }

        if (!$this->institutionDashboardService->isInstitution($user) && $user->role !== RoleType::Admin) {
            return $this->errorResponse('Portal akademik hanya tersedia untuk akun Institusi Pendidikan.', 403);
        }

        return $this->successResponse(
            'Data portal institusi pendidikan berhasil diambil.',
            $this->institutionDashboardService->getWorkspaceForUser($user)
        );
    }

    /**
     * PUT /api/institution/academic-profile
     * Updates institution level, majors, partnership focus, and region.
     * Restricted strictly to Institution Admin (owner/admin staff) or Platform Admin.
     */
    public function update(Request $request)
    {
        $user = Auth::guard('api')->user();
        if (!$user) {
            return $this->errorResponse('Unauthenticated.', 401);
        }

        if (!$this->institutionDashboardService->isInstitution($user) && $user->role !== RoleType::Admin) {
            return $this->errorResponse('Hanya akun Institusi Pendidikan yang dapat mengubah profil akademik.', 403);
        }

        $ctx = $this->institutionDashboardService->resolveTenantContext($user);
        if (!$ctx['is_admin'] && $user->role !== RoleType::Admin) {
            return $this->errorResponse('Hanya Admin Institusi yang diizinkan mengubah profil akademik institusi.', 403);
        }

        $validated = $request->validate([
            'institution_level' => 'sometimes|nullable|string|in:SMK / Vokasi,SMA / MA,Universitas / Politeknik,Lembaga Kursus / Sanggar,Sekolah Menengah & Umum',
            'institution_majors' => 'sometimes|array|list|max:15',
            'institution_majors.*' => 'required|string|max:80',
            'institution_partnership_focus' => 'sometimes|array|list|max:10',
            'institution_partnership_focus.*' => 'required|string|max:80',
            'institution_region' => 'sometimes|nullable|string|max:100',
        ]);

        $cleanList = static function (array $items): array {
            return array_values(array_unique(array_filter(
                array_map(static fn ($v) => trim((string) $v), $items),
                static fn ($v) => $v !== ''
            )));
        };

        $updatePayload = [];
        if (array_key_exists('institution_level', $validated)) {
            $updatePayload['institution_level'] = $validated['institution_level'] !== null
                ? trim((string) $validated['institution_level'])
                : null;
        }
        if (array_key_exists('institution_majors', $validated)) {
            $updatePayload['institution_majors'] = $cleanList($validated['institution_majors']);
        }
        if (array_key_exists('institution_partnership_focus', $validated)) {
            $updatePayload['institution_partnership_focus'] = $cleanList($validated['institution_partnership_focus']);
        }
        if (array_key_exists('institution_region', $validated)) {
            $updatePayload['institution_region'] = $validated['institution_region'] !== null
                ? trim((string) $validated['institution_region'])
                : null;
        }

        $owner = $ctx['owner'];
        if (!empty($updatePayload)) {
            $owner->update($updatePayload);
        }

        $fresh = $owner->fresh();

        return $this->successResponse('Profil akademik institusi berhasil diperbarui.', [
            'institution_level' => (string) ($fresh->institution_level ?? ''),
            'institution_majors' => is_array($fresh->institution_majors) ? array_values($fresh->institution_majors) : [],
            'institution_partnership_focus' => is_array($fresh->institution_partnership_focus) ? array_values($fresh->institution_partnership_focus) : [],
            'institution_region' => (string) ($fresh->institution_region ?? ''),
        ]);
    }
}
