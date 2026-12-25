<?php

namespace App\Services;

use App\Repositories\UserRepository;
use App\Repositories\CreatorApplicationRepository;
use App\Repositories\SubRoleCategoryRepository;
use App\Repositories\NotificationRepository;
use App\Repositories\FollowRepository;
use Illuminate\Support\Facades\DB;
use Exception;

class ProfileService extends BaseService
{
    protected UserRepository $userRepo;
    protected CreatorApplicationRepository $creatorAppRepo;
    protected SubRoleCategoryRepository $subRoleCategoryRepo;
    protected NotificationRepository $notificationRepo;
    protected FollowRepository $followRepo;

    public function __construct(
        UserRepository $userRepo,
        CreatorApplicationRepository $creatorAppRepo,
        SubRoleCategoryRepository $subRoleCategoryRepo,
        NotificationRepository $notificationRepo,
        FollowRepository $followRepo
    ) {
        $this->userRepo = $userRepo;
        $this->creatorAppRepo = $creatorAppRepo;
        $this->subRoleCategoryRepo = $subRoleCategoryRepo;
        $this->notificationRepo = $notificationRepo;
        $this->followRepo = $followRepo;
    }

    public function getProfileData(string $userId): array
    {
        $user = $this->userRepo->find($userId);
        $user->ensureReferralCode();
        if ($user->isOrganizationAccount()) {
            $user->ensureInstitutionCode();
        }
        $application = $this->creatorAppRepo->findLatestByUserId($userId);

        $userData = $user->toArray();
        if ($application) {
            $userData['application'] = $application;
        }

        if ($user->affiliated_institution_id) {
            $inst = \App\Models\User::select(['id', 'name', 'username', 'avatar_url', 'institution_code', 'role', 'sub_role'])
                ->find($user->affiliated_institution_id);
            if ($inst) {
                $userData['affiliated_institution'] = [
                    'id' => $inst->id,
                    'name' => $inst->name,
                    'username' => $inst->username,
                    'avatar_url' => $inst->avatar_url,
                    'institution_code' => $inst->institution_code,
                    'organization_type' => app(\App\Services\AffiliationRatingService::class)->resolveOrganizationType($inst),
                ];
            }
            $userData['affiliation_unlink_policy'] = $user->resolveAffiliationUnlinkPolicy();
        }

        if ($user->isOrganizationAccount()) {
            $userData['allow_member_unlink'] = (bool) ($user->allow_member_unlink ?? true);
            $userData['institution_rating_summary'] = app(\App\Services\AffiliationRatingService::class)
                ->getReputationSummary($user, 5);
        }

        $userData['followers_count'] = $this->followRepo->getFollowersCount($userId);
        $userData['following_count'] = $this->followRepo->getFollowingCount($userId);
        
        $authUser = auth('api')->user();
        if ($authUser && $authUser->id !== $userId) {
            $userData['is_following'] = $this->followRepo->isFollowing($authUser->id, $userId);
        }

        return $userData;
    }

    public function updateProfile(string $userId, array $data): \App\Models\User
    {
        $user = $this->userRepo->find($userId);

        $lookupContext = [
            'user_id' => $user->id,
            'current_email' => $user->email,
            'current_username' => $user->username,
        ];

        $resolvedAvatarUrl = null;
        $hasAvatarUpdate = array_key_exists('avatar_url', $data) && $data['avatar_url'] !== null;
        if ($hasAvatarUpdate) {
            $avatarUrl = (string) $data['avatar_url'];
            if (str_starts_with($avatarUrl, 'data:image')) {
                if (!preg_match('/^data:image\/(jpg|jpeg|png|gif|webp);base64,/i', $avatarUrl, $type)) {
                    throw new Exception('Format gambar avatar tidak diizinkan. Gunakan JPG, PNG, GIF, atau WEBP.', 422);
                }

                $imageData = substr($avatarUrl, strpos($avatarUrl, ',') + 1);
                $ext = strtolower($type[1]);
                if ($ext === 'jpeg') $ext = 'jpg';

                $imageData = str_replace(' ', '+', $imageData);
                $decoded = base64_decode($imageData, true);
                if ($decoded === false || strlen($decoded) > 5 * 1024 * 1024) {
                    throw new Exception('Data gambar avatar tidak valid atau melebihi batas 5 MB.', 422);
                }

                $finfo = new \finfo(FILEINFO_MIME_TYPE);
                $detectedMime = strtolower((string) $finfo->buffer($decoded));
                if (!in_array($detectedMime, ['image/jpeg', 'image/png', 'image/gif', 'image/webp'], true)) {
                    throw new Exception('Konten berkas avatar bukan gambar yang valid.', 422);
                }

                $fileName = 'avatar_' . $user->id . '_' . time() . '.' . $ext;
                $tempPath = sys_get_temp_dir() . '/' . $fileName;
                file_put_contents($tempPath, $decoded);

                try {
                    $uploadedFile = new \Illuminate\Http\UploadedFile($tempPath, $fileName, $detectedMime, null, true);

                    /** @var \App\Services\StorageService $storageService */
                    $storageService = app(\App\Services\StorageService::class);
                    $storageFile = $storageService->store($user, $uploadedFile, 'avatar', 'public');

                    $resolvedAvatarUrl = $storageFile->url;
                } finally {
                    @unlink($tempPath);
                }
            } else {
                $resolvedAvatarUrl = $avatarUrl;
            }
        }

        $identityPayload = [];
        if (isset($data['name']) && trim((string) $data['name']) !== '') {
            $identityPayload['name'] = trim((string) $data['name']);
        }
        if (array_key_exists('phone', $data)) {
            $trimmedPhone = trim((string) ($data['phone'] ?? ''));
            $identityPayload['phone'] = $trimmedPhone !== '' ? $trimmedPhone : null;
        }
        if (isset($data['username']) && trim((string) $data['username']) !== '') {
            $identityPayload['username'] = strtolower(trim((string) $data['username']));
        }
        if (isset($data['email']) && trim((string) $data['email']) !== '') {
            $identityPayload['email'] = strtolower(trim((string) $data['email']));
        }
        if ($hasAvatarUpdate && $resolvedAvatarUrl !== null) {
            $identityPayload['avatar_url'] = $resolvedAvatarUrl;
        }

        $isSubAccount = $user->isInstitutionSubAccount();

        // Primary accounts synchronize identity fields to users_api first (Fail-Closed).
        // Institution sub-accounts are app-local to Kreavana and managed solely in backend.
        if (!$isSubAccount && !empty($identityPayload)) {
            if (!UsersApiClient::isEnabled()) {
                throw new Exception('Layanan Universal Identity sedang tidak dapat dijangkau.', 503);
            }

            $iamResult = UsersApiClient::updateProfile($user, $identityPayload, $lookupContext);
            if (!$iamResult['success']) {
                $status = (int) ($iamResult['status'] ?? 503);
                if ($status === 422 && !empty($iamResult['errors'])) {
                    throw \Illuminate\Validation\ValidationException::withMessages($iamResult['errors']);
                }
                throw new Exception(
                    $iamResult['message'] ?? 'Gagal memperbarui identitas pada Universal Identity.',
                    $status >= 400 && $status <= 599 ? $status : 503
                );
            }

            $iamUser = $iamResult['data']['user'] ?? [];
            if (!empty($iamUser['full_name'])) {
                $identityPayload['name'] = $iamUser['full_name'];
            }
            if (!empty($iamUser['username'])) {
                $identityPayload['username'] = strtolower(trim((string) $iamUser['username']));
            }
            if (!empty($iamUser['email'])) {
                $identityPayload['email'] = strtolower(trim((string) $iamUser['email']));
            }
            if (array_key_exists('phone', $iamUser)) {
                $identityPayload['phone'] = $iamUser['phone'] ?: null;
            }
            if (!empty($iamUser['avatar_url'])) {
                $identityPayload['avatar_url'] = $iamUser['avatar_url'];
            }
        }

        return DB::transaction(function () use ($user, $data, $identityPayload, $isSubAccount, $lookupContext) {
            if (array_key_exists('name', $identityPayload)) {
                $user->name = $identityPayload['name'];
            }
            if (array_key_exists('phone', $identityPayload)) {
                $user->phone = $identityPayload['phone'];
            }
            if (array_key_exists('username', $identityPayload)) {
                $user->username = $identityPayload['username'];
            }
            if (array_key_exists('email', $identityPayload)) {
                $user->email = $identityPayload['email'];
            }
            if (array_key_exists('avatar_url', $identityPayload)) {
                $user->avatar_url = $identityPayload['avatar_url'];
            }
            if (isset($data['sub_role'])) {
                $user->sub_role = $data['sub_role'];
            }
            if (array_key_exists('max_work_capacity', $data)) {
                $user->max_work_capacity = $data['max_work_capacity'];
            }

            $user->save();

            // Keep linked InstitutionResource member record synchronized for institution sub-accounts
            if ($isSubAccount && !empty($identityPayload)) {
                $memberRecords = \App\Models\InstitutionResource::where('resource_type', 'members')
                    ->where('user_id', '!=', $user->id)
                    ->where(function ($q) use ($user, $lookupContext) {
                        $q->where('metadata->user_id', $user->id)
                          ->orWhere('metadata->email', $lookupContext['current_email'])
                          ->orWhere('metadata->username', $lookupContext['current_username']);
                    })
                    ->get();

                foreach ($memberRecords as $memberRecord) {
                    $meta = is_array($memberRecord->metadata) ? $memberRecord->metadata : [];
                    $meta['user_id'] = $user->id;
                    $meta['email'] = $user->email;
                    $meta['username'] = $user->username;
                    if ($user->phone !== null) {
                        $meta['phone'] = $user->phone;
                    }
                    $memberRecord->update([
                        'title' => $user->name,
                        'metadata' => $meta,
                    ]);
                }
            }

            return $user->fresh();
        });
    }

    public function applyCreator(string $userId, array $data): \App\Models\User
    {
        $user = $this->userRepo->find($userId);

        $existing = $this->creatorAppRepo->findPendingByUserId($userId);
        if ($existing) {
            throw new Exception('Anda sudah memiliki pengajuan kreator yang sedang diproses.', 422);
        }

        // Anti-fake document guard: block permanently blacklisted NIK or NIB
        if (!empty($data['nik']) && \App\Services\IdentityBlacklistService::isBlacklisted('nik', (string) $data['nik'])) {
            throw new Exception('NIK ini diblokir secara permanen karena indikasi pemalsuan dokumen sebelumnya.', 403);
        }
        if (!empty($data['nib_number']) && \App\Services\IdentityBlacklistService::isBlacklisted('nib', (string) $data['nib_number'])) {
            throw new Exception('NIB ini diblokir secara permanen karena indikasi pemalsuan dokumen sebelumnya.', 403);
        }

        try {
            DB::beginTransaction();

            $reuseKtp = filter_var($data['reuse_ktp'] ?? false, FILTER_VALIDATE_BOOLEAN);
            $ktpPhotoUrl = null;
            $selfiePhotoUrl = null;
            $nik = $data['nik'] ?? null;
            $fullNameKtp = $data['full_name_ktp'] ?? null;
            $birthPlace = $data['birth_place'] ?? null;
            $birthDate = $data['birth_date'] ?? null;
            $addressKtp = $data['address_ktp'] ?? null;

            if ($reuseKtp) {
                // Gunakan riwayat KTP yang sudah pernah diverifikasi
                $latest = $this->creatorAppRepo->findLatestByUserId($userId);
                $nik = $user->nik ?? $latest?->nik;
                $fullNameKtp = $user->full_name_ktp ?? $latest?->full_name_ktp;
                $birthPlace = $data['birth_place'] ?? $latest?->birth_place;
                $birthDate = $data['birth_date'] ?? $latest?->birth_date;
                $addressKtp = $data['address_ktp'] ?? $latest?->address_ktp;
                $ktpPhotoUrl = $user->ktp_photo_url ?? $latest?->ktp_photo_url;
                $selfiePhotoUrl = $user->selfie_photo_url ?? $latest?->selfie_photo_url;

                if (empty($ktpPhotoUrl) || empty($nik)) {
                    throw new Exception('Data KTP riwayat tidak ditemukan. Silakan upload KTP baru.', 422);
                }
            } else {
                if (empty($data['ktp_photo_url'])) {
                    throw new Exception('Foto KTP wajib diupload.', 422);
                }
                $ktpPhotoUrl = $this->savePhoto($user->id, $data['ktp_photo_url'], 'ktp');
                $selfiePhotoUrl = !empty($data['selfie_photo_url']) ? $this->savePhoto($user->id, $data['selfie_photo_url'], 'selfie') : null;

                if (!$ktpPhotoUrl) {
                    throw new Exception('Foto KTP gagal diupload. Pastikan format JPG/PNG dan ukuran tidak terlalu besar.', 422);
                }
            }

            // Simpan NIB jika dilampirkan (untuk EO / Agensi / Studio / Lembaga)
            $nibFileUrl = null;
            if (!empty($data['nib_file_url'])) {
                $nibFileUrl = $this->savePhoto($user->id, $data['nib_file_url'], 'nib');
            }

            $this->creatorAppRepo->create([
                'user_id' => $user->id,
                'type' => 'creator_upgrade',
                'sub_role_slug' => $data['sub_role_category'],
                'skill_description' => $data['skill_description'],
                'portfolio_link' => $data['portfolio_link'],
                'experience' => $data['experience'] ?? null,
                'ktp_photo_url' => $ktpPhotoUrl,
                'selfie_photo_url' => $selfiePhotoUrl,
                'nik' => $nik,
                'full_name_ktp' => $fullNameKtp,
                'birth_place' => $birthPlace,
                'birth_date' => $birthDate,
                'address_ktp' => $addressKtp,
                'nib_number' => $data['nib_number'] ?? null,
                'nib_file_url' => $nibFileUrl,
                'reused_ktp' => $reuseKtp,
                'status' => 'pending',
                'applied_at' => now(),
            ]);

            $cat = $this->subRoleCategoryRepo->findBySlug($data['sub_role_category']);
            $pihakName = $cat ? $cat->name : ucfirst($data['sub_role_category']);

            $this->notificationRepo->create([
                'user_id' => $user->id,
                'title' => 'Pengajuan Kreator Dikirim',
                'message' => "Pengajuan Anda sebagai Kreator kategori {$pihakName} berhasil dikirim dan sedang ditinjau oleh Admin.",
                'type' => 'creator_applied',
                'is_read' => false,
                'created_at' => now(),
            ]);

            DB::commit();

            return $user;

        } catch (Exception $e) {
            DB::rollBack();
            throw $e;
        }
    }

    public function applyClientVerification(string $userId, array $data): \App\Models\CreatorApplication
    {
        $user = $this->userRepo->find($userId);

        $existing = $this->creatorAppRepo->findPendingByUserId($userId);
        if ($existing) {
            throw new Exception('Anda sudah memiliki pengajuan verifikasi yang sedang diproses. Mohon tunggu peninjauan dari Admin.', 422);
        }

        if ($user->role->value === 'creator' || ($user->is_verified && $user->verification_type === 'creator')) {
            throw new Exception('Akun Anda telah terdaftar sebagai Kreator. Verifikasi KTP Klien dinonaktifkan.', 422);
        }
        if ($user->isCorporate()) {
            throw new Exception('Akun Anda telah berstatus Corporate. Verifikasi KTP Klien tidak diperlukan untuk akun Corporate.', 422);
        }
        if ($user->is_verified && $user->verification_type === 'client') {
            throw new Exception('Identitas KTP Anda sudah terverifikasi.', 422);
        }

        if (!empty($data['nik']) && \App\Services\IdentityBlacklistService::isBlacklisted('nik', (string) $data['nik'])) {
            throw new Exception('NIK ini diblokir secara permanen karena indikasi pemalsuan dokumen sebelumnya.', 403);
        }

        try {
            DB::beginTransaction();

            $ktpPhotoUrl = $this->savePhoto($user->id, $data['ktp_photo_url'], 'ktp');
            $selfiePhotoUrl = !empty($data['selfie_photo_url']) ? $this->savePhoto($user->id, $data['selfie_photo_url'], 'selfie') : null;

            if (!$ktpPhotoUrl) {
                throw new Exception('Foto KTP gagal diupload. Pastikan format JPG/PNG.', 422);
            }
            if (!$selfiePhotoUrl) {
                throw new Exception('Foto selfie sambil memegang KTP wajib diupload untuk memverifikasi kepemilikan KTP.', 422);
            }

            $app = $this->creatorAppRepo->create([
                'user_id' => $user->id,
                'type' => 'client_verification',
                'sub_role_slug' => 'client',
                'skill_description' => 'Verifikasi Identitas Klien / Pemilik Proyek (KTP)',
                'portfolio_link' => null,
                'experience' => null,
                'ktp_photo_url' => $ktpPhotoUrl,
                'selfie_photo_url' => $selfiePhotoUrl,
                'nik' => $data['nik'],
                'full_name_ktp' => $data['full_name_ktp'],
                'birth_place' => $data['birth_place'] ?? null,
                'birth_date' => $data['birth_date'] ?? null,
                'address_ktp' => $data['address_ktp'] ?? null,
                'status' => 'pending',
                'applied_at' => now(),
            ]);

            $this->notificationRepo->create([
                'user_id' => $user->id,
                'title' => 'Pengajuan Verifikasi Klien Dikirim',
                'message' => 'Pengajuan verifikasi KTP Anda berhasil dikirim dan sedang ditinjau oleh Admin. Setelah disetujui, Anda akan mendapatkan centang biru dan dapat membuat proyek.',
                'type' => 'client_verification_applied',
                'is_read' => false,
                'created_at' => now(),
            ]);

            DB::commit();

            return $app;

        } catch (Exception $e) {
            DB::rollBack();
            throw $e;
        }
    }

    public function getVerificationStatus(string $userId): array
    {
        $user = $this->userRepo->find($userId);
        $latest = $this->creatorAppRepo->findLatestByUserId($userId);
        $pending = $this->creatorAppRepo->findPendingByUserId($userId);

        $canReuseKtp = false;
        $reusableKtp = null;

        if ($user->is_verified && !empty($user->nik) && !empty($user->ktp_photo_url)) {
            $canReuseKtp = true;
            $reusableKtp = [
                'nik' => $user->nik,
                'full_name_ktp' => $user->full_name_ktp,
                'birth_place' => $user->birth_place,
                'birth_date' => $user->birth_date ? (is_string($user->birth_date) ? $user->birth_date : $user->birth_date->format('Y-m-d')) : null,
                'address_ktp' => $user->address_ktp,
                'ktp_photo_url' => $user->ktp_photo_url,
                'selfie_photo_url' => $user->selfie_photo_url,
            ];
        } elseif ($latest && $latest->status === 'approved' && !empty($latest->nik)) {
            $canReuseKtp = true;
            $reusableKtp = [
                'nik' => $latest->nik,
                'full_name_ktp' => $latest->full_name_ktp,
                'birth_place' => $latest->birth_place,
                'birth_date' => $latest->birth_date ? (is_string($latest->birth_date) ? $latest->birth_date : $latest->birth_date->format('Y-m-d')) : null,
                'address_ktp' => $latest->address_ktp,
                'ktp_photo_url' => $latest->ktp_photo_url,
                'selfie_photo_url' => $latest->selfie_photo_url,
            ];
        }

        $isCorporate = method_exists($user, 'isCorporate') ? $user->isCorporate() : false;

        return [
            'is_verified' => $isCorporate ? true : (bool) $user->is_verified,
            'verification_type' => $isCorporate ? ($user->verification_type ?? 'corporate') : $user->verification_type,
            'verified_at' => $user->verified_at?->toISOString() ?? ($isCorporate ? now()->toISOString() : null),
            'has_pending' => $pending !== null,
            'pending_application' => $pending,
            'latest_application' => $latest,
            'can_reuse_ktp' => $canReuseKtp,
            'reusable_ktp' => $reusableKtp,
        ];
    }

    public function getPublicProfile(string $userId): array
    {
        $user = $this->userRepo->find($userId);
        if (!$user) {
            throw new Exception('Pengguna tidak ditemukan.', 404);
        }

        $roleVal = $user->role instanceof \BackedEnum ? $user->role->value : (string) $user->role;
        $isCreator = $roleVal === 'creator';
        $authUser = auth('api')->user();

        $data = [
            'id' => $user->id,
            'name' => $user->name,
            'username' => $user->username,
            'avatar_url' => $user->avatar_url,
            'role' => $roleVal,
            'sub_role' => $user->sub_role instanceof \BackedEnum ? $user->sub_role->value : $user->sub_role,
            'sub_role_label' => $user->sub_role_label,
            'is_verified' => (bool) $user->is_verified,
            'verification_type' => $user->verification_type,
            'bio' => $user->bio,
            'location' => $user->location,
            'created_at' => $user->created_at?->toISOString(),
            'followers_count' => $this->followRepo->getFollowersCount($userId),
            'following_count' => $this->followRepo->getFollowingCount($userId),
            'is_following' => $authUser ? $this->followRepo->isFollowing($authUser->id, $userId) : false,
        ];

        if ($user->affiliated_institution_id) {
            $affInst = \App\Models\User::select(['id', 'name', 'username', 'avatar_url', 'institution_code'])
                ->find($user->affiliated_institution_id);
            if ($affInst) {
                $data['affiliated_institution'] = [
                    'id' => $affInst->id,
                    'name' => $affInst->name,
                    'username' => $affInst->username,
                    'avatar_url' => $affInst->avatar_url,
                    'institution_code' => $affInst->institution_code,
                ];
            }
        }

        if ($user->isOrganizationAccount()) {
            $data['is_organization'] = true;
            $data['is_government'] = $user->isGovernment();
            $data['is_corporate'] = $user->isCorporate();
            $data['institution_code'] = $user->ensureInstitutionCode();
            $data['allow_member_unlink'] = (bool) ($user->allow_member_unlink ?? true);
            $data['institution_rating_summary'] = app(\App\Services\AffiliationRatingService::class)
                ->getReputationSummary($user, 10);
        }

        $subRoleLower = strtolower((string) ($data['sub_role'] ?? ''));
        $roleLower = strtolower((string) $roleVal);
        $unameLower = strtolower((string) $user->username);
        $isInstitution = in_array($subRoleLower, ['school', 'sekolah', 'universitas', 'institution', 'kampus', 'smk', 'education', 'institusi', 'campus'])
            || in_array($roleLower, ['school', 'institution', 'institusi'])
            || str_contains($unameLower, 'institution')
            || str_contains($unameLower, 'sekolah')
            || str_contains($unameLower, 'smk');

        if ($isInstitution) {
            $data['is_institution'] = true;
            $data['role_label'] = 'Institusi Pendidikan / Vokasi' . ($user->sub_role_label ? ' - ' . $user->sub_role_label : '');

            $instResource = \App\Models\InstitutionResource::where('user_id', $userId)
                ->where('resource_type', 'profile')
                ->first();

            if ($instResource) {
                $meta = is_array($instResource->metadata) ? $instResource->metadata : [];
                $data['institution_profile'] = [
                    'id' => $instResource->id,
                    'title' => $instResource->title,
                    'description' => $instResource->description,
                    'npsn' => $meta['npsn'] ?? null,
                    'institution_type' => $meta['institution_type'] ?? null,
                    'accreditation' => $meta['accreditation'] ?? null,
                    'permit_number' => $meta['permit_number'] ?? null,
                    'headmaster_name' => $meta['headmaster_name'] ?? null,
                    'headmaster_nip' => $meta['headmaster_nip'] ?? null,
                    'official_phone' => $meta['official_phone'] ?? null,
                    'official_email' => $meta['official_email'] ?? null,
                    'website' => $meta['website'] ?? null,
                    'city' => $meta['city'] ?? null,
                    'address' => $meta['address'] ?? null,
                ];
            } else {
                $data['institution_profile'] = [
                    'id' => null,
                    'title' => $user->name,
                    'description' => $user->bio,
                    'npsn' => null,
                    'institution_type' => null,
                    'accreditation' => null,
                    'permit_number' => null,
                    'headmaster_name' => null,
                    'headmaster_nip' => null,
                    'official_phone' => $user->phone,
                    'official_email' => $user->email,
                    'website' => null,
                    'city' => $user->location,
                    'address' => $user->location,
                ];
            }

            $docs = \App\Models\InstitutionResource::where('user_id', $userId)
                ->whereIn('resource_type', ['mou', 'document', 'announcements'])
                ->where('status', 'published')
                ->orderBy('created_at', 'desc')
                ->get();
            $data['institution_documents'] = $docs->toArray();
        }

        if ($isCreator) {
            // 1. Portofolio Pribadi / Institusi (Karya dan item portofolio)
            $portfolio = \App\Models\PortfolioItem::where('user_id', $userId)
                ->where(function ($q) {
                    $q->where('source', '!=', 'external')->orWhereNull('source');
                })
                ->orderBy('sort_order')
                ->orderBy('created_at', 'desc')
                ->get();
            $data['portfolio_pribadi'] = $portfolio->toArray();

            // 2. Proyek di App Ini (Internal): Kontrak pekerjaan di Kreavana
            $contracts = \App\Models\JobContract::where('creator_id', $userId)
                ->with('client:id,name,username,avatar_url')
                ->orderBy('created_at', 'desc')
                ->get()
                ->map(function ($c) {
                    return [
                        'id' => $c->id,
                        'title' => $c->title,
                        'description' => $c->description,
                        'client_name' => $c->client?->name ?? 'Klien Kreavana',
                        'client_avatar' => $c->client?->avatar_url,
                        'agreed_price' => $c->agreed_price,
                        'status' => $c->contract_status?->value ?? $c->contract_status,
                        'work_status' => $c->work_status?->value ?? $c->work_status,
                        'completed_at' => $c->completed_at?->toISOString(),
                        'created_at' => $c->created_at?->toISOString(),
                    ];
                });
            $data['proyek_internal'] = $contracts->toArray();

            // 3. Proyek di Luar App (Eksternal): Pengalaman atau portofolio eksternal
            $external = \App\Models\PortfolioItem::where('user_id', $userId)
                ->where('source', 'external')
                ->orderBy('sort_order')
                ->orderBy('created_at', 'desc')
                ->get();
            
            $app = $this->creatorAppRepo->findLatestByUserId($userId);
            $data['proyek_eksternal'] = $external->toArray();
            $data['external_experience_text'] = $app?->experience;
            $data['portfolio_link'] = $app?->portfolio_link;
            $data['skill_description'] = $app?->skill_description;
            if (!$isInstitution) {
                $data['role_label'] = 'Kreator' . ($user->sub_role_label ? ' - ' . $user->sub_role_label : '');
            } else {
                $data['role_label'] = 'Institusi Pendidikan / Vokasi' . ($user->sub_role_label ? ' - ' . $user->sub_role_label : '');
            }
        } else {
            // Klien: Proyek yang pernah dibuat/dipublikasikan di Kreavana
            $opps = \App\Models\Opportunity::where('posted_by', $userId)
                ->orderBy('created_at', 'desc')
                ->get(['id', 'title', 'description', 'budget_range', 'status', 'created_at', 'sub_role_slug']);
            $data['proyek_klien'] = $opps->toArray();
            if (!$isInstitution) {
                $data['role_label'] = 'Klien / Pemilik Proyek';
            }
        }

        return $data;
    }

    private function savePhoto(string $userId, string $photoUrl, string $prefix): ?string
    {
        if (!str_starts_with($photoUrl, 'data:image')) {
            return $photoUrl;
        }

        if (preg_match('/^data:image\/(\w+);base64,/', $photoUrl, $type)) {
            $data = substr($photoUrl, strpos($photoUrl, ',') + 1);
            $ext = strtolower($type[1]);
            if (in_array($ext, ['jpg', 'jpeg', 'gif', 'png'])) {
                $data = str_replace(' ', '+', $data);
                $decoded = base64_decode($data);
                if ($decoded !== false) {
                    $fileName = $prefix . '_' . $userId . '_' . time() . '.' . $ext;
                    $tempPath = sys_get_temp_dir() . '/' . $fileName;
                    file_put_contents($tempPath, $decoded);
                    
                    $uploadedFile = new \Illuminate\Http\UploadedFile($tempPath, $fileName, 'image/' . $ext, null, true);
                    
                    $user = \App\Models\User::find($userId);
                    /** @var \App\Services\StorageService $storageService */
                    $storageService = app(\App\Services\StorageService::class);
                    $storageFile = $storageService->store($user, $uploadedFile, $prefix, 'public');
                    
                    @unlink($tempPath);
                    return $storageFile->url;
                }
            }
        }

        return null;
    }
}
