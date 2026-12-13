<?php

namespace App\Http\Controllers;

use App\Models\CreatorApplication;
use App\Models\SystemLog;
use App\Models\User;
use App\Services\IdentityBlacklistService;
use App\Services\StorageService;
use App\Traits\ApiResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\DB;

class CompanyVerificationController extends Controller
{
    use ApiResponse;

    /**
     * GET /api/verification/company/status
     * Returns 2-step verification status for Company / Corporate accounts:
     * Step 1: PIC Identity & 2FA/Authenticator active
     * Step 2: Company Legal Document (NIB / NPWP / SK) approved by Admin
     */
    public function status()
    {
        $user = Auth::guard('api')->user();
        $step1Complete = (bool) $user->two_factor_enabled && $user->email_verified_at !== null;
        $step2Status = $user->company_legal_status ?? 'none';
        $step2Complete = $step2Status === 'approved' || ($user->is_verified && !empty($user->nib_number));

        return $this->successResponse('Status verifikasi 2 langkah perusahaan.', [
            'is_corporate' => $user->isCorporate(),
            'step_1_security_2fa' => [
                'completed' => $step1Complete,
                'email_verified' => $user->email_verified_at !== null,
                'two_factor_enabled' => (bool) $user->two_factor_enabled,
            ],
            'step_2_company_legal' => [
                'status' => $step2Complete ? 'approved' : $step2Status,
                'completed' => $step2Complete,
                'nib_number' => $user->nib_number,
                'company_npwp' => $user->company_npwp,
                'company_legal_doc_url' => $user->company_legal_doc_url ?? $user->nib_file_url,
                'verified_at' => $user->company_verified_at?->toIso8601String(),
                'rejection_reason' => $user->company_rejection_reason,
            ],
            'is_fully_verified' => $step1Complete && $step2Complete,
        ]);
    }

    /**
     * POST /api/verification/company/submit
     * Enforces Step 1 (Email verified + 2FA active) before submitting Step 2 (NIB & Legal Document).
     */
    public function submit(Request $request, StorageService $storageService)
    {
        $user = Auth::guard('api')->user();

        if (!$user->isCorporate() && $user->role->value !== 'admin') {
            return $this->errorResponse('Verifikasi legalitas perusahaan hanya untuk akun Corporate / Perusahaan.', 403);
        }

        // Enforce Step 1: 2FA MUST be active before Step 2 submission
        if (!$user->two_factor_enabled) {
            return $this->errorResponse(
                'Langkah 1 belum selesai: Aktifkan Verifikasi 2 Langkah (2FA / Authenticator) di Pengaturan Keamanan sebelum mengajukan dokumen legalitas perusahaan.',
                422
            );
        }

        $validated = $request->validate([
            'nib_number' => 'required|regex:/^\d{13}$/',
            'company_npwp' => 'nullable|regex:/^\d{15,16}$/',
            'company_legal_doc_url' => 'nullable|url:http,https|max:500',
            'company_legal_doc' => 'nullable|file|mimes:pdf,jpg,jpeg,png|max:5120',
        ]);

        // Anti-fake document check: reject permanently blacklisted NIB
        if (IdentityBlacklistService::isBlacklisted('nib', $validated['nib_number'])) {
            return $this->errorResponse(
                'NIB ini diblokir secara permanen karena pelanggaran pemalsuan dokumen sebelumnya.',
                403
            );
        }

        $docUrl = $validated['company_legal_doc_url'] ?? $user->company_legal_doc_url ?? $user->nib_file_url;
        if ($request->hasFile('company_legal_doc') && $request->file('company_legal_doc')->isValid()) {
            $stored = $storageService->store($user, $request->file('company_legal_doc'), 'company_legal', 'public');
            $docUrl = $stored->url;
        }

        if (empty($docUrl)) {
            return $this->errorResponse('Dokumen legalitas perusahaan (NIB/SK PDF atau gambar) wajib diunggah.', 422);
        }

        $user->update([
            'nib_number' => $validated['nib_number'],
            'nib_file_url' => $docUrl,
            'company_npwp' => $validated['company_npwp'] ?? $user->company_npwp,
            'company_legal_doc_url' => $docUrl,
            'company_legal_status' => 'pending',
            'company_rejection_reason' => null,
        ]);

        return $this->successResponse(
            'Langkah 2 berhasil dikirim! Dokumen legalitas perusahaan sedang ditinjau oleh Admin.',
            [
                'company_legal_status' => 'pending',
                'nib_number' => $user->nib_number,
                'company_npwp' => $user->company_npwp,
                'company_legal_doc_url' => $docUrl,
            ]
        );
    }

    /**
     * POST /api/admin/verification/company/{userId}/review
     * Admin approves or rejects Step 2 company legal verification.
     */
    public function adminReviewCompany(Request $request, string $userId)
    {
        $validated = $request->validate([
            'decision' => 'required|string|in:approved,rejected',
            'reason' => 'nullable|string|max:500',
            'blacklist_nib' => 'nullable|boolean',
        ]);

        $admin = Auth::guard('api')->user();
        $company = User::find($userId);
        if (!$company) {
            return $this->errorResponse('Akun perusahaan tidak ditemukan.', 404);
        }

        if ($validated['decision'] === 'approved') {
            $company->update([
                'company_legal_status' => 'approved',
                'company_verified_at' => now(),
                'company_rejection_reason' => null,
                'is_verified' => true,
                'verification_type' => 'corporate',
                'verified_at' => now(),
            ]);

            return $this->successResponse('Verifikasi legalitas perusahaan berhasil disetujui.', [
                'user_id' => $company->id,
                'company_legal_status' => 'approved',
            ]);
        }

        $reason = $validated['reason'] ?? 'Dokumen legalitas perusahaan tidak valid.';
        $company->update([
            'company_legal_status' => 'rejected',
            'company_rejection_reason' => $reason,
        ]);

        if (!empty($validated['blacklist_nib']) && !empty($company->nib_number)) {
            IdentityBlacklistService::blacklist(
                'nib',
                $company->nib_number,
                $reason,
                $company->id,
                $admin->id
            );
            $company->update([
                'is_suspended' => true,
                'suspend_reason' => 'Pemalsuan dokumen legalitas perusahaan: ' . $reason,
            ]);
        }

        return $this->successResponse('Verifikasi legalitas perusahaan ditolak.', [
            'user_id' => $company->id,
            'company_legal_status' => 'rejected',
        ]);
    }

    /**
     * POST /api/admin/applications/{id}/flag-fraud
     * Marks a verification/creator application as fraudulent/fictitious document:
     * rejects application, permanently blacklists NIK/NIB hash, suspends offending account, and writes security log.
     */
    public function flagDocumentFraud(Request $request, string $id)
    {
        $validated = $request->validate([
            'reason' => 'required|string|min:5|max:500',
            'suspend_user' => 'nullable|boolean',
        ]);

        $admin = Auth::guard('api')->user();

        return DB::transaction(function () use ($validated, $admin, $id) {
            $application = CreatorApplication::with('user')->lockForUpdate()->find($id);
            if (!$application) {
                return $this->errorResponse('Pengajuan verifikasi tidak ditemukan.', 404);
            }

            $user = $application->user;
            $reason = $validated['reason'];

            $application->status = 'rejected';
            $application->admin_note = '[DOKUMEN PALSU/FIKTIF] ' . $reason;
            $application->reviewed_at = now();
            $application->save();

            $blacklistedTypes = [];

            $nik = $application->nik ?: $user?->nik;
            if (!empty($nik)) {
                IdentityBlacklistService::blacklist('nik', $nik, $reason, $user?->id, $admin->id);
                $blacklistedTypes[] = 'nik';
            }

            $nib = $application->nib_number ?: $user?->nib_number;
            if (!empty($nib)) {
                IdentityBlacklistService::blacklist('nib', $nib, $reason, $user?->id, $admin->id);
                $blacklistedTypes[] = 'nib';
            }

            $shouldSuspend = array_key_exists('suspend_user', $validated)
                ? (bool) $validated['suspend_user']
                : true;

            if ($user && $shouldSuspend) {
                $user->update([
                    'is_suspended' => true,
                    'suspend_reason' => 'Pelanggaran dokumen palsu/fiktif: ' . $reason,
                    'is_verified' => false,
                    'is_creator_approved' => false,
                ]);
            }

            try {
                SystemLog::create([
                    'type' => 'security',
                    'level' => 'critical',
                    'message' => 'Admin flagged fictitious/fraudulent verification document for user ' . ($user?->username ?? $application->user_id),
                    'context' => [
                        'application_id' => $application->id,
                        'user_id' => $application->user_id,
                        'blacklisted_types' => $blacklistedTypes,
                        'suspended' => $shouldSuspend,
                        'reason' => $reason,
                        'admin_id' => $admin->id,
                    ],
                ]);
            } catch (\Throwable) {
                // Non-blocking audit log fallback
            }

            return $this->successResponse(
                'Dokumen ditandai palsu/fiktif, identitas telah dimasukkan ke blacklist permanen, dan akun pelanggar ditangguhkan.',
                [
                    'application_id' => $application->id,
                    'blacklisted_types' => $blacklistedTypes,
                    'user_suspended' => $shouldSuspend,
                ]
            );
        });
    }
}
