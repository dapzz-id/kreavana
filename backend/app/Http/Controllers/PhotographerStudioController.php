<?php

namespace App\Http\Controllers;

use App\Enums\RoleType;
use App\Services\PhotographerDashboardService;
use App\Traits\ApiResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;

class PhotographerStudioController extends Controller
{
    use ApiResponse;

    public function __construct(
        protected PhotographerDashboardService $photographerDashboardService
    ) {}

    /**
     * GET /api/photographer/studio-profile
     * Returns photographer gear, niches, service areas, and real DB workspace metrics.
     */
    public function show()
    {
        $user = Auth::guard('api')->user();
        if (!$user) {
            return $this->errorResponse('Unauthenticated.', 401);
        }

        if (!$this->photographerDashboardService->isPhotographer($user) && $user->role !== RoleType::Admin) {
            return $this->errorResponse('Fitur studio fotografi hanya tersedia untuk sub-role Fotografer.', 403);
        }

        return $this->successResponse(
            'Data studio fotografer berhasil diambil.',
            $this->photographerDashboardService->getWorkspaceForUser($user)
        );
    }

    /**
     * PUT /api/photographer/studio-profile
     * Saves photographer equipment (gear), photography niches, and coverage areas.
     */
    public function update(Request $request)
    {
        $user = Auth::guard('api')->user();
        if (!$user) {
            return $this->errorResponse('Unauthenticated.', 401);
        }

        if (!$this->photographerDashboardService->isPhotographer($user) && $user->role !== RoleType::Admin) {
            return $this->errorResponse('Hanya akun Fotografer yang dapat mengubah profil studio fotografi.', 403);
        }

        $validated = $request->validate([
            'photography_gear' => 'sometimes|array|list|max:20',
            'photography_gear.*' => 'required|string|max:120',
            'photography_niches' => 'sometimes|array|list|max:12',
            'photography_niches.*' => 'required|string|max:60',
            'photography_service_areas' => 'sometimes|array|list|max:15',
            'photography_service_areas.*' => 'required|string|max:80',
        ]);

        $cleanList = static function (array $items): array {
            return array_values(array_unique(array_filter(
                array_map(static fn ($v) => trim((string) $v), $items),
                static fn ($v) => $v !== ''
            )));
        };

        $updatePayload = [];
        if (array_key_exists('photography_gear', $validated)) {
            $updatePayload['photography_gear'] = $cleanList($validated['photography_gear']);
        }
        if (array_key_exists('photography_niches', $validated)) {
            $updatePayload['photography_niches'] = $cleanList($validated['photography_niches']);
        }
        if (array_key_exists('photography_service_areas', $validated)) {
            $updatePayload['photography_service_areas'] = $cleanList($validated['photography_service_areas']);
        }

        if (!empty($updatePayload)) {
            $user->update($updatePayload);
        }

        $fresh = $user->fresh();

        return $this->successResponse('Profil studio fotografer berhasil diperbarui.', [
            'photography_gear' => is_array($fresh->photography_gear) ? array_values($fresh->photography_gear) : [],
            'photography_niches' => is_array($fresh->photography_niches) ? array_values($fresh->photography_niches) : [],
            'photography_service_areas' => is_array($fresh->photography_service_areas) ? array_values($fresh->photography_service_areas) : [],
        ]);
    }
}
