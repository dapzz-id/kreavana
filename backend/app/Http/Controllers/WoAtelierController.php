<?php

namespace App\Http\Controllers;

use App\Enums\RoleType;
use App\Services\WoDashboardService;
use App\Traits\ApiResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;

class WoAtelierController extends Controller
{
    use ApiResponse;

    public function __construct(
        protected WoDashboardService $woDashboardService
    ) {}

    /**
     * GET /api/wo/atelier-profile
     * Returns Wedding Organizer Atelier Command Center workspace & profile from DB.
     */
    public function show()
    {
        $user = Auth::guard('api')->user();
        if (!$user) {
            return $this->errorResponse('Unauthenticated.', 401);
        }

        if (!$this->woDashboardService->isWeddingOrganizer($user) && $user->role !== RoleType::Admin) {
            return $this->errorResponse('Profil atelier WO hanya tersedia untuk sub-role Wedding Organizer.', 403);
        }

        return $this->successResponse(
            'Data atelier Wedding Organizer berhasil diambil.',
            $this->woDashboardService->getWorkspaceForUser($user)
        );
    }

    /**
     * PUT /api/wo/atelier-profile
     * Updates WO wedding styles, guest scale, service types, and operational service areas.
     */
    public function update(Request $request)
    {
        $user = Auth::guard('api')->user();
        if (!$user) {
            return $this->errorResponse('Unauthenticated.', 401);
        }

        if (!$this->woDashboardService->isWeddingOrganizer($user) && $user->role !== RoleType::Admin) {
            return $this->errorResponse('Hanya akun Wedding Organizer yang dapat mengubah profil atelier WO.', 403);
        }

        $validated = $request->validate([
            'wo_styles' => 'sometimes|array|list|max:12',
            'wo_styles.*' => 'required|string|max:60',
            'wo_guest_scale' => 'sometimes|nullable|string|max:80',
            'wo_service_types' => 'sometimes|array|list|max:10',
            'wo_service_types.*' => 'required|string|max:60',
            'wo_service_areas' => 'sometimes|array|list|max:15',
            'wo_service_areas.*' => 'required|string|max:80',
        ]);

        $cleanList = static function (array $items): array {
            return array_values(array_unique(array_filter(
                array_map(static fn ($v) => trim((string) $v), $items),
                static fn ($v) => $v !== ''
            )));
        };

        $updatePayload = [];
        foreach (['wo_styles', 'wo_service_types', 'wo_service_areas'] as $field) {
            if (array_key_exists($field, $validated)) {
                $updatePayload[$field] = $cleanList($validated[$field]);
            }
        }
        if (array_key_exists('wo_guest_scale', $validated)) {
            $updatePayload['wo_guest_scale'] = $validated['wo_guest_scale'] !== null
                ? trim((string) $validated['wo_guest_scale'])
                : null;
        }

        if (!empty($updatePayload)) {
            $user->update($updatePayload);
        }

        $fresh = $user->fresh();

        return $this->successResponse('Profil atelier Wedding Organizer berhasil diperbarui.', [
            'wo_styles' => is_array($fresh->wo_styles) ? array_values($fresh->wo_styles) : [],
            'wo_guest_scale' => (string) ($fresh->wo_guest_scale ?? ''),
            'wo_service_types' => is_array($fresh->wo_service_types) ? array_values($fresh->wo_service_types) : [],
            'wo_service_areas' => is_array($fresh->wo_service_areas) ? array_values($fresh->wo_service_areas) : [],
        ]);
    }
}
