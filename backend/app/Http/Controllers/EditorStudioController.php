<?php

namespace App\Http\Controllers;

use App\Enums\RoleType;
use App\Services\EditorDashboardService;
use App\Traits\ApiResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;

class EditorStudioController extends Controller
{
    use ApiResponse;

    public function __construct(
        protected EditorDashboardService $editorDashboardService
    ) {}

    /**
     * GET /api/editor/studio-profile
     * Returns Editor Post-Production Suite workspace & profile from DB.
     */
    public function show()
    {
        $user = Auth::guard('api')->user();
        if (!$user) {
            return $this->errorResponse('Unauthenticated.', 401);
        }

        if (!$this->editorDashboardService->isEditor($user) && $user->role !== RoleType::Admin) {
            return $this->errorResponse('Fitur studio editing hanya tersedia untuk sub-role Editor.', 403);
        }

        return $this->successResponse(
            'Data studio editor berhasil diambil.',
            $this->editorDashboardService->getWorkspaceForUser($user)
        );
    }

    /**
     * PUT /api/editor/studio-profile
     * Updates editor software suite, specialties, turnaround SLA, & output formats.
     */
    public function update(Request $request)
    {
        $user = Auth::guard('api')->user();
        if (!$user) {
            return $this->errorResponse('Unauthenticated.', 401);
        }

        if (!$this->editorDashboardService->isEditor($user) && $user->role !== RoleType::Admin) {
            return $this->errorResponse('Hanya akun Editor yang dapat mengubah profil studio editing.', 403);
        }

        $validated = $request->validate([
            'editor_software' => 'sometimes|array|list|max:15',
            'editor_software.*' => 'required|string|max:80',
            'editor_specialties' => 'sometimes|array|list|max:12',
            'editor_specialties.*' => 'required|string|max:80',
            'editor_turnaround_sla' => 'sometimes|nullable|string|max:80',
            'editor_output_formats' => 'sometimes|array|list|max:12',
            'editor_output_formats.*' => 'required|string|max:80',
        ]);

        $cleanList = static function (array $items): array {
            return array_values(array_unique(array_filter(
                array_map(static fn ($v) => trim((string) $v), $items),
                static fn ($v) => $v !== ''
            )));
        };

        $updatePayload = [];
        foreach (['editor_software', 'editor_specialties', 'editor_output_formats'] as $field) {
            if (array_key_exists($field, $validated)) {
                $updatePayload[$field] = $cleanList($validated[$field]);
            }
        }
        if (array_key_exists('editor_turnaround_sla', $validated)) {
            $updatePayload['editor_turnaround_sla'] = $validated['editor_turnaround_sla'] !== null
                ? trim((string) $validated['editor_turnaround_sla'])
                : null;
        }

        if (!empty($updatePayload)) {
            $user->update($updatePayload);
        }

        $fresh = $user->fresh();

        return $this->successResponse('Profil studio editor berhasil diperbarui.', [
            'editor_software' => is_array($fresh->editor_software) ? array_values($fresh->editor_software) : [],
            'editor_specialties' => is_array($fresh->editor_specialties) ? array_values($fresh->editor_specialties) : [],
            'editor_turnaround_sla' => (string) ($fresh->editor_turnaround_sla ?? ''),
            'editor_output_formats' => is_array($fresh->editor_output_formats) ? array_values($fresh->editor_output_formats) : [],
        ]);
    }
}
