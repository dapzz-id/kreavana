<?php

namespace App\Models;

// use Illuminate\Contracts\Auth\MustVerifyEmail;
use Database\Factories\UserFactory;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Attributes\Hidden;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;

use Tymon\JWTAuth\Contracts\JWTSubject;
use Illuminate\Database\Eloquent\Concerns\HasUuids;

#[Fillable(['id', 'name', 'username', 'referral_code', 'referred_by_user_id', 'referred_at', 'institution_code', 'affiliated_institution_id', 'affiliated_at', 'allow_member_unlink', 'email', 'avatar_url', 'phone', 'role', 'sub_role', 'is_creator_approved', 'is_suspended', 'suspended_until', 'suspend_reason', 'is_verified', 'verification_type', 'verified_at', 'nik', 'full_name_ktp', 'ktp_photo_url', 'selfie_photo_url', 'nib_number', 'nib_file_url', 'company_legal_status', 'company_npwp', 'company_legal_doc_url', 'company_verified_at', 'company_rejection_reason', 'photography_gear', 'photography_niches', 'photography_service_areas', 'eo_event_types', 'eo_audience_scale', 'eo_service_areas', 'video_gear', 'video_capabilities', 'video_niches', 'video_service_areas', 'wo_styles', 'wo_guest_scale', 'wo_service_types', 'wo_service_areas', 'institution_level', 'institution_majors', 'institution_partnership_focus', 'institution_region', 'editor_software', 'editor_specialties', 'editor_turnaround_sla', 'editor_output_formats', 'max_work_capacity', 'balance', 'last_online', 'used_storage_bytes', 'public_key', 'performance_boost', 'email_verified_at', 'email_verification_code_hash', 'email_verification_expires_at', 'email_verification_attempts', 'two_factor_enabled', 'two_factor_confirmed_at'])]
#[Hidden(['remember_token', 'wallet_pin'])]
class User extends Authenticatable implements JWTSubject
{
    /** @use HasFactory<UserFactory> */
    use HasFactory, Notifiable, HasUuids;

    /**
     * Get the attributes that should be cast.
     *
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'email_verified_at' => 'datetime',
            'email_verification_expires_at' => 'datetime',
            'referred_at' => 'datetime',
            'affiliated_at' => 'datetime',
            'allow_member_unlink' => 'boolean',
            'verified_at' => 'datetime',
            'last_online' => 'datetime',
            'max_work_capacity' => 'integer',
            'role' => \App\Enums\RoleType::class,
            'is_verified' => 'boolean',
            'is_creator_approved' => 'boolean',
            'is_suspended' => 'boolean',
            'suspended_until' => 'datetime',
            'two_factor_enabled' => 'boolean',
            'two_factor_confirmed_at' => 'datetime',
            'company_verified_at' => 'datetime',
            'photography_gear' => 'array',
            'photography_niches' => 'array',
            'photography_service_areas' => 'array',
            'eo_event_types' => 'array',
            'eo_service_areas' => 'array',
            'video_gear' => 'array',
            'video_capabilities' => 'array',
            'video_niches' => 'array',
            'video_service_areas' => 'array',
            'wo_styles' => 'array',
            'wo_service_types' => 'array',
            'wo_service_areas' => 'array',
            'institution_majors' => 'array',
            'institution_partnership_focus' => 'array',
            'editor_software' => 'array',
            'editor_specialties' => 'array',
            'editor_output_formats' => 'array',
        ];
    }

    /**
     * Check if user is currently suspended in Kreavana.
     */
    public function isSuspended(): bool
    {
        if ($this->is_suspended) {
            return true;
        }

        if ($this->suspended_until && $this->suspended_until->isFuture()) {
            return true;
        }

        return false;
    }

    /**
     * Check if user is a corporate / company entity account.
     */
    public function isCorporate(): bool
    {
        $rawSub = $this->sub_role;
        $subRole = is_object($rawSub) && isset($rawSub->value) 
            ? strtolower(trim($rawSub->value)) 
            : strtolower(trim((string)$rawSub));
        $role = is_object($this->role) && isset($this->role->value)
            ? strtolower(trim($this->role->value))
            : strtolower(trim((string)$this->role));
        
        $keywords = ['corporate', 'company', 'business', 'perusahaan', 'bisnis', 'enterprise', 'b2b'];
        return in_array($subRole, $keywords)
            || in_array($role, $keywords)
            || $this->username === 'corporate_demo'
            || $this->username === 'transforma_alam'
            || str_starts_with($this->email ?? '', 'corporate@');
    }

    /**
     * Check if user is an institution / school entity account.
     */
    public function isInstitution(): bool
    {
        $rawSub = $this->sub_role;
        $subRole = is_object($rawSub) && isset($rawSub->value) 
            ? strtolower(trim($rawSub->value)) 
            : strtolower(trim((string)$rawSub));
        $role = is_object($this->role) && isset($this->role->value)
            ? strtolower(trim($this->role->value))
            : strtolower(trim((string)$this->role));
        $uname = strtolower((string) ($this->username ?? ''));
        $email = strtolower((string) ($this->email ?? ''));
        $verifType = strtolower((string) ($this->attributes['verification_type'] ?? ''));

        $keywords = ['institution', 'institusi', 'school', 'sekolah', 'kampus', 'campus', 'education', 'universitas', 'smk'];
        return in_array($subRole, $keywords, true)
            || in_array($role, $keywords, true)
            || $verifType === 'institution'
            || str_contains($uname, 'institution')
            || str_contains($uname, 'sekolah')
            || str_contains($uname, 'smk')
            || str_contains($uname, 'kampus')
            || str_contains($uname, 'universitas')
            || str_starts_with($email, 'institution@')
            || str_starts_with($email, 'smk@')
            || str_starts_with($email, 'sekolah@');
    }

    /**
     * Check if user is a government / public agency (instansi) entity account.
     */
    public function isGovernment(): bool
    {
        $rawSub = $this->sub_role;
        $subRole = is_object($rawSub) && isset($rawSub->value)
            ? strtolower(trim($rawSub->value))
            : strtolower(trim((string) $rawSub));
        $role = is_object($this->role) && isset($this->role->value)
            ? strtolower(trim($this->role->value))
            : strtolower(trim((string) $this->role));
        $uname = strtolower((string) ($this->username ?? ''));
        $email = strtolower((string) ($this->email ?? ''));

        $keywords = ['government', 'govt', 'pemerintah', 'instansi', 'dinas', 'bumn', 'kementerian'];
        return in_array($subRole, $keywords, true)
            || in_array($role, $keywords, true)
            || str_contains($uname, 'instansi')
            || str_contains($uname, 'pemerintah')
            || str_contains($uname, 'dinas')
            || str_starts_with($email, 'government@')
            || str_starts_with($email, 'instansi@')
            || str_starts_with($email, 'pemerintah@');
    }

    /**
     * Check if a given sub_role slug belongs to an Institution (sekolah/kampus/universitas)
     * or Government Agency (instansi/pemerintahan).
     */
    public static function isInstitutionOrAgencySlug(?string $slug): bool
    {
        if ($slug === null || trim($slug) === '') {
            return false;
        }
        $normalized = strtolower(trim($slug));
        return in_array($normalized, [
            'institution', 'institusi', 'school', 'sekolah', 'kampus', 'campus', 'education', 'universitas', 'smk',
            'government', 'govt', 'pemerintah', 'instansi', 'dinas', 'bumn', 'kementerian',
        ], true);
    }

    /**
     * Check if a given sub_role slug belongs to any eligible organization
     * (Institusi Pendidikan, Instansi Pemerintah, atau Corporate).
     */
    public static function isOrganizationSlug(?string $slug): bool
    {
        if (static::isInstitutionOrAgencySlug($slug)) {
            return true;
        }
        if ($slug === null || trim($slug) === '') {
            return false;
        }
        return in_array(strtolower(trim($slug)), [
            'corporate', 'company', 'business', 'perusahaan', 'bisnis', 'enterprise', 'b2b',
        ], true);
    }

    /**
     * Check if user is eligible for an Institution / Agency code (Institusi Pendidikan atau Instansi Pemerintahan).
     */
    public function isInstitutionOrAgency(): bool
    {
        return $this->isInstitution() || $this->isGovernment();
    }

    /**
     * Check if user is an eligible organization (Institusi Pendidikan, Instansi Pemerintah, atau Corporate).
     */
    public function isOrganizationAccount(): bool
    {
        return $this->isInstitution() || $this->isGovernment() || $this->isCorporate();
    }

    /**
     * Generate a cryptographically secure, human-readable unique code with given prefix.
     */
    public static function generateUniqueCode(string $column, string $prefix, int $randomLength = 7): string
    {
        $alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
        $maxIndex = strlen($alphabet) - 1;

        for ($attempt = 0; $attempt < 20; $attempt++) {
            $suffix = '';
            for ($i = 0; $i < $randomLength; $i++) {
                $suffix .= $alphabet[random_int(0, $maxIndex)];
            }
            $candidate = strtoupper($prefix) . '-' . $suffix;
            if (!static::where($column, $candidate)->exists()) {
                return $candidate;
            }
        }

        return strtoupper($prefix) . '-' . strtoupper(bin2hex(random_bytes(4)));
    }

    /**
     * Ensure the user has a unique referral code persisted in the database.
     */
    public function ensureReferralCode(): string
    {
        if (!empty($this->referral_code)) {
            return (string) $this->referral_code;
        }

        $code = static::generateUniqueCode('referral_code', 'KRV', 7);
        $this->referral_code = $code;
        if ($this->exists) {
            $this->saveQuietly();
        }

        return $code;
    }

    /**
     * Resolve the institution_code prefix based on organization type.
     */
    public function resolveInstitutionCodePrefix(): string
    {
        if ($this->isInstitution()) {
            return 'INST';
        }
        if ($this->isGovernment()) {
            return 'GOV';
        }
        if ($this->isCorporate()) {
            return 'CORP';
        }
        return 'ORG';
    }

    /**
     * Ensure an eligible organization (institusi, instansi pemerintah, atau corporate)
     * has a unique institution_code persisted in the database.
     */
    public function ensureInstitutionCode(): ?string
    {
        if (!$this->isOrganizationAccount()) {
            return null;
        }

        if (!empty($this->institution_code)) {
            return (string) $this->institution_code;
        }

        $code = static::generateUniqueCode('institution_code', $this->resolveInstitutionCodePrefix(), 7);
        $this->institution_code = $code;
        if ($this->exists) {
            $this->saveQuietly();
        }

        return $code;
    }

    protected static function booted(): void
    {
        static::creating(function (User $user) {
            if (empty($user->referral_code)) {
                $user->referral_code = static::generateUniqueCode('referral_code', 'KRV', 7);
            }
            if ($user->isOrganizationAccount() && empty($user->institution_code)) {
                $user->institution_code = static::generateUniqueCode('institution_code', $user->resolveInstitutionCodePrefix(), 7);
            }
        });
    }

    public function getIsVerifiedAttribute($value): bool
    {
        if ($this->isCorporate() || $this->isInstitution()) {
            return true;
        }
        return (bool) $value;
    }

    public function getVerificationTypeAttribute($value): ?string
    {
        if ($this->isCorporate()) {
            return $value ?: 'corporate';
        }
        if ($this->isInstitution()) {
            return $value ?: 'institution';
        }
        return $value;
    }

    protected function castAttribute($key, $value)
    {
        if ($key === 'sub_role') {
            if ($value === null) {
                return \App\Models\UserSubRole::where('user_id', $this->id)->where('is_active', true)->value('sub_role_slug');
            }
            return \App\Enums\CreatorSubRole::tryFrom($value) ?? $value;
        }
        return parent::castAttribute($key, $value);
    }

    public function getSubRoleAttribute($value)
    {
        if (!empty($value)) {
            return $value;
        }
        return \App\Models\UserSubRole::where('user_id', $this->id)->where('is_active', true)->value('sub_role_slug');
    }

    public function getSubRoleLabelAttribute(): ?string
    {
        $enum = \App\Enums\CreatorSubRole::tryFrom($this->attributes['sub_role'] ?? '');
        return $enum?->label();
    }

    public function communityMembers()
    {
        return $this->hasMany(\App\Models\CommunityMember::class, 'community_id');
    }

    public function communityActivities()
    {
        return $this->hasMany(\App\Models\CommunityActivity::class, 'community_id');
    }

    public function communityAnnouncements()
    {
        return $this->hasMany(\App\Models\CommunityAnnouncement::class, 'community_id');
    }

    /**
     * Get the identifier that will be stored in the subject claim of the JWT.
     *
     * @return mixed
     */
    public function getJWTIdentifier()
    {
        return $this->getKey();
    }

    /**
     * Return a key value array, containing any custom claims to be added to the JWT.
     *
     * @return array
     */
    public function getSelectedSubRoleAttribute()
    {
        return $this->sub_role;
    }

    protected $appends = ['subscription_tier', 'storage_limit_bytes', 'max_voice_call_duration_seconds', 'max_video_call_duration_seconds', 'performance_boost', 'selected_sub_role'];

    public function getJWTCustomClaims()
    {
        return [
            'role' => $this->role->value,
            'permissions' => config('permissions.' . $this->role->value, []),
        ];
    }

    public function getSubscriptionTierAttribute()
    {
        $active = $this->activeSubscription;
        return $active ? $active->tier : 'free';
    }

    public function getStorageLimitBytesAttribute()
    {
        $tier = $this->subscription_tier;
        if ($tier === 'super') return 20 * 1024 * 1024 * 1024; // 20GB
        if ($tier === 'pro') return 10 * 1024 * 1024 * 1024; // 10GB
        if ($tier === 'plus') return 3 * 1024 * 1024 * 1024; // 3GB
        return 512 * 1024 * 1024; // 512MB free
    }

    public function getMaxVoiceCallDurationSecondsAttribute()
    {
        $tier = $this->subscription_tier;
        if ($tier === 'super') return 7200;
        if ($tier === 'pro') return 6000;
        if ($tier === 'plus') return 4800;
        return 3600;
    }

    public function getMaxVideoCallDurationSecondsAttribute()
    {
        $tier = $this->subscription_tier;
        if ($tier === 'super') return 4500;
        if ($tier === 'pro') return 3600;
        if ($tier === 'plus') return 2700;
        return 1800;
    }

    public function getPerformanceBoostAttribute()
    {
        return (float) ($this->attributes['performance_boost'] ?? 0.0);
    }

    public function updatePerformanceBoost()
    {
        \Illuminate\Support\Facades\DB::transaction(function () {
            // Lock the user row for update to prevent concurrent lost updates
            $user = User::where('id', $this->id)->lockForUpdate()->first();

            $tier = $user->subscription_tier;
            $base = 1.0;
            if ($tier === 'super') $base = 5.0;
            elseif ($tier === 'pro') $base = 2.0;
            elseif ($tier === 'plus') $base = 1.5;

            $totalBonusPercentage = \App\Models\CreatorPerformanceEvent::where('user_id', $user->id)
                                    ->where('is_active', true)
                                    ->sum('bonus_percentage');

            $finalBoost = $totalBonusPercentage * $base;

            $user->update(['performance_boost' => $finalBoost]);
        });
    }

    public function isInstitutionSubAccount(): bool
    {
        if ($this->institutionSubAccount()->exists()) {
            return true;
        }

        $memberRecord = \App\Models\InstitutionResource::where('resource_type', 'members')
            ->where(function ($q) {
                $q->where('metadata->user_id', $this->id)
                  ->orWhere('metadata->email', $this->email)
                  ->orWhere('metadata->username', $this->username);
            })->first();

        return $memberRecord !== null && $memberRecord->user_id !== $this->id;
    }

    public function institutionSubAccount()
    {
        return $this->hasOne(\App\Models\InstitutionSubAccount::class, 'user_id');
    }

    /**
     * Resolve whether this user is allowed to self-unlink from their affiliated organization.
     *
     * Regular users who linked via institution_code may always self-unlink (e.g. resign).
     * Sub-accounts created by a corporate/institution follow the per-member override
     * (`allow_self_unlink`) or the parent organization's `allow_member_unlink` policy.
     */
    public function resolveAffiliationUnlinkPolicy(): array
    {
        if (empty($this->affiliated_institution_id)) {
            return [
                'can_unlink' => false,
                'is_sub_account' => false,
                'policy_source' => null,
                'reason' => 'Akun Anda belum terhubung dengan institusi atau corporate.',
            ];
        }

        $subAccount = \App\Models\InstitutionSubAccount::where('user_id', $this->id)
            ->where('institution_id', $this->affiliated_institution_id)
            ->where('is_active', true)
            ->first();

        $isSubAccount = $subAccount !== null;
        if (!$isSubAccount) {
            $legacyMember = \App\Models\InstitutionResource::where('resource_type', 'members')
                ->where('user_id', $this->affiliated_institution_id)
                ->where(function ($q) {
                    $q->where('metadata->user_id', $this->id)
                        ->orWhere('metadata->email', $this->email)
                        ->orWhere('metadata->username', $this->username);
                })
                ->exists();
            $isSubAccount = $legacyMember;
        }

        if (!$isSubAccount) {
            return [
                'can_unlink' => true,
                'is_sub_account' => false,
                'policy_source' => 'self_linked',
                'reason' => null,
            ];
        }

        if ($subAccount && $subAccount->allow_self_unlink !== null) {
            $allowed = (bool) $subAccount->allow_self_unlink;
        } else {
            $org = static::select(['id', 'allow_member_unlink'])->find($this->affiliated_institution_id);
            $allowed = $org ? (bool) ($org->allow_member_unlink ?? true) : true;
        }

        return [
            'can_unlink' => $allowed,
            'is_sub_account' => true,
            'policy_source' => $allowed ? 'organization_allowed' : 'organization_locked',
            'reason' => $allowed
                ? null
                : 'Akun ini dibuat oleh corporate/institusi dan kebijakan organisasi mengunci pelepasan tautan mandiri. Hubungi admin organisasi Anda.',
        ];
    }

    public function subscriptions()
    {
        return $this->hasMany(Subscription::class);
    }

    public function activeSubscription()
    {
        return $this->hasOne(Subscription::class)->where(function ($q) {
            $q->whereNull('expires_at')->orWhere('expires_at', '>', now());
        })->latest();
    }

    public function userFiles()
    {
        return $this->hasMany(UserFile::class);
    }

    public function addresses()
    {
        return $this->hasMany(UserAddress::class);
    }

    public function userSubRoles()
    {
        return $this->hasMany(\App\Models\UserSubRole::class, 'user_id');
    }

    public function marketplaceItems()
    {
        return $this->hasMany(MarketplaceItem::class);
    }

    public function creatorServices()
    {
        return $this->hasMany(CreatorService::class, 'creator_id');
    }

    public function jobContractsAsCreator()
    {
        return $this->hasMany(JobContract::class, 'creator_id');
    }

    public function marketplaceReviews()
    {
        return $this->hasManyThrough(MarketplaceReview::class, MarketplaceItem::class);
    }

    public function portfolioItems()
    {
        return $this->hasMany(PortfolioItem::class, 'user_id');
    }

    public function opportunities()
    {
        return $this->hasMany(Opportunity::class, 'posted_by');
    }

    public function creatorApplications()
    {
        return $this->hasMany(CreatorApplication::class, 'user_id');
    }

    public function opportunityReviewsReceived()
    {
        return $this->hasMany(OpportunityReview::class, 'creator_id');
    }

    public function opportunityReviewsGiven()
    {
        return $this->hasMany(OpportunityReview::class, 'reviewer_id');
    }

    public function referrer()
    {
        return $this->belongsTo(User::class, 'referred_by_user_id');
    }

    public function referrals()
    {
        return $this->hasMany(User::class, 'referred_by_user_id');
    }

    public function referralLogsGiven()
    {
        return $this->hasMany(ReferralLog::class, 'referrer_id');
    }

    public function referralLogReceived()
    {
        return $this->hasOne(ReferralLog::class, 'referred_user_id');
    }

    public function affiliatedInstitution()
    {
        return $this->belongsTo(User::class, 'affiliated_institution_id');
    }

    public function affiliatedMembers()
    {
        return $this->hasMany(User::class, 'affiliated_institution_id');
    }
}
