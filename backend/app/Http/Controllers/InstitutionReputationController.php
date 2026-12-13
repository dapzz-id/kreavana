<?php

namespace App\Http\Controllers;

use App\Models\User;
use App\Services\AffiliationRatingService;
use App\Traits\ApiResponse;
use Illuminate\Http\Request;

class InstitutionReputationController extends Controller
{
    use ApiResponse;

    protected AffiliationRatingService $ratingService;

    public function __construct(AffiliationRatingService $ratingService)
    {
        $this->ratingService = $ratingService;
    }

    /**
     * Public endpoint: get accumulated institution/agency rating and top members.
     * GET /api/institutions/{id}/reputation
     */
    public function show(Request $request, string $id)
    {
        $validated = $request->validate([
            'top_limit' => 'nullable|integer|min:1|max:20',
        ]);

        $institution = User::find($id);
        if (!$institution || !$institution->isOrganizationAccount()) {
            return $this->errorResponse('Akun institusi atau instansi tidak ditemukan.', 404);
        }

        $topLimit = (int) ($validated['top_limit'] ?? 10);
        $summary = $this->ratingService->getReputationSummary($institution, $topLimit);

        return $this->successResponse('Reputasi institusi/instansi berhasil diambil.', $summary);
    }

    /**
     * Public rate-limited lookup for institution/agency code during registration.
     * Returns only non-sensitive public organization name & type (never personal user PII).
     * GET /api/auth/institution-code/lookup?code=...
     */
    public function lookupCode(Request $request)
    {
        $validated = $request->validate([
            'code' => ['required', 'string', 'max:24', 'regex:/^[A-Za-z0-9\-_]+$/'],
        ]);

        $normalized = strtoupper(trim($validated['code']));
        $institution = User::whereRaw('UPPER(institution_code) = ?', [$normalized])->first();

        if (!$institution || !$institution->isOrganizationAccount()) {
            return $this->errorResponse('Kode instansi/institusi tidak ditemukan.', 404);
        }

        return $this->successResponse('Kode instansi/institusi valid.', [
            'institution_id' => $institution->id,
            'name' => $institution->name,
            'institution_code' => $institution->institution_code,
            'organization_type' => $this->ratingService->resolveOrganizationType($institution),
            'avatar_url' => $institution->avatar_url,
            'is_verified' => (bool) $institution->is_verified,
        ]);
    }
}
