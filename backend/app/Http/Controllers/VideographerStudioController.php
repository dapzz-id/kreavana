<?php

namespace App\Http\Controllers;

use App\Enums\RoleType;
use App\Services\VideographerDashboardService;
use App\Traits\ApiResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;

class VideographerStudioController extends Controller
{
    use ApiResponse;

    public function __construct(
        protected VideographerDashboardService $videographerDashboardService
    ) {}

    /**
     * GET /api/videographer/studio-profile
     * Returns videographer rig/gear, capabilities, niches, service areas, & real DB workspace metrics.
     */
    public function show()
    {
        $user = Auth::guard('api')->user();
        if (!$user) {
            return $this->errorResponse('Unauthenticated.', 401);
        }

        if (!$this->videographerDashboardService->isVideographer($user) && $user->role !== RoleType::Admin) {
            return $this->errorResponse('Fitur studio videografi hanya tersedia untuk sub-role Videografer.', 403);
        }

        return $this->successResponse(
            'Data studio videografer berhasil diambil.',
            $this->videographerDashboardService->getWorkspaceForUser($user)
        );
    }

    /**
     * PUT /api/videographer/studio-profile
     * Updates videographer camera rig, capabilities/output formats, niches, & operational coverage areas.
     */
    public function update(Request $request)
    {
        $user = Auth::guard('api')->user();
        if (!$user) {
            return $this->errorResponse('Unauthenticated.', 401);
        }

        if (!$this->videographerDashboardService->isVideographer($user) && $user->role !== RoleType::Admin) {
            return $this->errorResponse('Hanya akun Videografer yang dapat mengubah profil studio videografi.', 403);
        }

        $validated = $request->validate([
            'video_gear' => 'sometimes|array|list|max:20',
            'video_gear.*' => 'required|string|max:120',
            'video_capabilities' => 'sometimes|array|list|max:12',
            'video_capabilities.*' => 'required|string|max:80',
            'video_niches' => 'sometimes|array|list|max:12',
            'video_niches.*' => 'required|string|max:60',
            'video_service_areas' => 'sometimes|array|list|max:15',
            'video_service_areas.*' => 'required|string|max:80',
        ]);

        $cleanList = static function (array $items): array {
            return array_values(array_unique(array_filter(
                array_map(static fn ($v) => trim((string) $v), $items),
                static fn ($v) => $v !== ''
            )));
        };

        $updatePayload = [];
        foreach (['video_gear', 'video_capabilities', 'video_niches', 'video_service_areas'] as $field) {
            if (array_key_exists($field, $validated)) {
                $updatePayload[$field] = $cleanList($validated[$field]);
            }
        }

        if (!empty($updatePayload)) {
            $user->update($updatePayload);
        }

        $fresh = $user->fresh();

        return $this->successResponse('Profil studio videografer berhasil diperbarui.', [
            'video_gear' => is_array($fresh->video_gear) ? array_values($fresh->video_gear) : [],
            'video_capabilities' => is_array($fresh->video_capabilities) ? array_values($fresh->video_capabilities) : [],
            'video_niches' => is_array($fresh->video_niches) ? array_values($fresh->video_niches) : [],
            'video_service_areas' => is_array($fresh->video_service_areas) ? array_values($fresh->video_service_areas) : [],
        ]);
    }
}
