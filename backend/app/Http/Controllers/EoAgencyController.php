<?php

namespace App\Http\Controllers;

use App\Enums\RoleType;
use App\Services\EoDashboardService;
use App\Traits\ApiResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;

class EoAgencyController extends Controller
{
    use ApiResponse;

    public function __construct(
        protected EoDashboardService $eoDashboardService
    ) {}

    /**
     * GET /api/eo/agency-profile
     * Returns Event Organizer Command Center workspace & agency profile from DB.
     */
    public function show()
    {
        $user = Auth::guard('api')->user();
        if (!$user) {
            return $this->errorResponse('Unauthenticated.', 401);
        }

        if (!$this->eoDashboardService->isEventOrganizer($user) && $user->role !== RoleType::Admin) {
            return $this->errorResponse('Profil agensi EO hanya tersedia untuk sub-role Event Organizer.', 403);
        }

        return $this->successResponse(
            'Data agensi Event Organizer berhasil diambil.',
            $this->eoDashboardService->getWorkspaceForUser($user)
        );
    }

    /**
     * PUT /api/eo/agency-profile
     * Updates EO event types, audience capacity scale, and operational service areas.
     */
    public function update(Request $request)
    {
        $user = Auth::guard('api')->user();
        if (!$user) {
            return $this->errorResponse('Unauthenticated.', 401);
        }

        if (!$this->eoDashboardService->isEventOrganizer($user) && $user->role !== RoleType::Admin) {
            return $this->errorResponse('Hanya akun Event Organizer yang dapat mengubah profil agensi EO.', 403);
        }

        $validated = $request->validate([
            'eo_event_types' => 'sometimes|array|list|max:12',
            'eo_event_types.*' => 'required|string|max:60',
            'eo_audience_scale' => 'sometimes|nullable|string|max:80',
            'eo_service_areas' => 'sometimes|array|list|max:15',
            'eo_service_areas.*' => 'required|string|max:80',
        ]);

        $cleanList = static function (array $items): array {
            return array_values(array_unique(array_filter(
                array_map(static fn ($v) => trim((string) $v), $items),
                static fn ($v) => $v !== ''
            )));
        };

        $updatePayload = [];
        if (array_key_exists('eo_event_types', $validated)) {
            $updatePayload['eo_event_types'] = $cleanList($validated['eo_event_types']);
        }
        if (array_key_exists('eo_audience_scale', $validated)) {
            $updatePayload['eo_audience_scale'] = $validated['eo_audience_scale'] !== null
                ? trim((string) $validated['eo_audience_scale'])
                : null;
        }
        if (array_key_exists('eo_service_areas', $validated)) {
            $updatePayload['eo_service_areas'] = $cleanList($validated['eo_service_areas']);
        }

        if (!empty($updatePayload)) {
            $user->update($updatePayload);
        }

        $fresh = $user->fresh();

        return $this->successResponse('Profil agensi Event Organizer berhasil diperbarui.', [
            'eo_event_types' => is_array($fresh->eo_event_types) ? array_values($fresh->eo_event_types) : [],
            'eo_audience_scale' => (string) ($fresh->eo_audience_scale ?? ''),
            'eo_service_areas' => is_array($fresh->eo_service_areas) ? array_values($fresh->eo_service_areas) : [],
        ]);
    }
}
