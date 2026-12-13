<?php

namespace App\Services;

use App\Enums\RoleType;
use App\Models\InstitutionResource;
use App\Models\Opportunity;
use App\Models\OpportunityApplication;
use App\Models\User;
use Carbon\Carbon;

class InstitutionDashboardService
{
    public function isInstitution(?User $user): bool
    {
        if (!$user) {
            return false;
        }
        if ($user->role === RoleType::Admin) {
            return false;
        }
        if ($user->isInstitution()) {
            return true;
        }

        // Staff accounts linked via InstitutionResource(members) also belong to an institution
        $member = InstitutionResource::findCachedMemberRecord($user);
        if ($member) {
            $owner = User::find($member->user_id);
            return $owner !== null && $owner->isInstitution();
        }

        return false;
    }

    /**
     * Resolve multi-tenant institution context: ensures staff accounts read their parent
     * institution's data without leaking across tenants and enforces admin-only writes.
     *
     * @return array{owner: User, is_admin: bool}
     */
    public function resolveTenantContext(User $user): array
    {
        $member = InstitutionResource::findCachedMemberRecord($user);
        if ($member && (string) $member->user_id !== (string) $user->id) {
            $owner = User::find($member->user_id);
            if ($owner) {
                $meta = is_array($member->metadata) ? $member->metadata : [];
                $rawRole = strtolower(trim((string) ($meta['role'] ?? 'staf')));
                return [
                    'owner' => $owner,
                    'is_admin' => $rawRole === 'admin',
                ];
            }
        }

        return [
            'owner' => $user,
            'is_admin' => true,
        ];
    }

    /**
     * Compute 100% database-backed Institution Portal workspace:
     * programs & internships, student showcase curation queue, academic events countdown,
     * partners/MoU documents, team headcount, & academic profile.
     *
     * @return array<string, mixed>
     */
    public function getWorkspaceForUser(User $user): array
    {
        $ctx = $this->resolveTenantContext($user);
        $owner = $ctx['owner'];
        $ownerId = (string) $owner->id;
        $today = Carbon::today();

        $resources = InstitutionResource::where('user_id', $ownerId)
            ->latest()
            ->get();

        $programTypes = ['programs', 'internships', 'tenders'];
        $programResources = $resources->filter(fn (InstitutionResource $r) => in_array($r->resource_type, $programTypes, true));
        $eventResources = $resources->filter(fn (InstitutionResource $r) => $r->resource_type === 'events');
        $partnerResources = $resources->filter(fn (InstitutionResource $r) => $r->resource_type === 'partners');
        $showcaseResources = $resources->filter(fn (InstitutionResource $r) => $r->resource_type === 'showcases');
        $documentResources = $resources->filter(fn (InstitutionResource $r) => $r->resource_type === 'documents');
        $memberResources = $resources->filter(fn (InstitutionResource $r) => in_array($r->resource_type, ['members', 'team'], true));

        // Opportunities posted by institution (inter-institution collabs & industry internships)
        $ownedOpps = Opportunity::withCount([
            'applications as pending_apps_count' => fn ($q) => $q->whereIn('status', ['pending', 'under_consideration']),
            'applications as approved_apps_count' => fn ($q) => $q->where('status', 'approved'),
        ])
            ->where('posted_by', $ownerId)
            ->latest('created_at')
            ->get();

        $activeOpps = $ownedOpps->filter(fn (Opportunity $o) => in_array(strtolower((string) $o->status), ['open', 'in_progress', 'ongoing'], true));
        $pendingApplicationsCount = (int) OpportunityApplication::whereIn('opportunity_id', $ownedOpps->pluck('id')->all())
            ->whereIn('status', ['pending', 'under_consideration'])
            ->count();

        // Build Programs & Collaborations list (max 6)
        $programsList = [];
        foreach ($programResources->take(6) as $prog) {
            $meta = is_array($prog->metadata) ? $prog->metadata : [];
            $programsList[] = [
                'id' => (string) $prog->id,
                'source' => 'resource',
                'resource_type' => (string) $prog->resource_type,
                'title' => (string) $prog->title,
                'status' => strtolower((string) ($prog->status ?? 'open')),
                'partner_or_unit' => (string) ($meta['partner_name'] ?? $meta['major'] ?? $meta['category'] ?? 'Program Institusi'),
                'quota' => isset($meta['quota']) ? (int) $meta['quota'] : null,
                'deadline' => isset($meta['deadline']) ? (string) $meta['deadline'] : null,
            ];
        }
        foreach ($activeOpps as $opp) {
            if (count($programsList) >= 6) {
                break;
            }
            $programsList[] = [
                'id' => (string) $opp->id,
                'source' => 'opportunity',
                'resource_type' => 'opportunity',
                'title' => (string) $opp->title,
                'status' => strtolower((string) ($opp->status ?? 'open')),
                'partner_or_unit' => (string) ($opp->location ?? 'Kolaborasi Terbuka'),
                'pending_applicants' => (int) ($opp->pending_apps_count ?? 0),
                'approved_applicants' => (int) ($opp->approved_apps_count ?? 0),
                'deadline' => $opp->deadline?->toDateString(),
            ];
        }

        // Student Showcases curation queue (prioritize pending/draft first, max 6)
        $publishedShowcasesCount = $showcaseResources->filter(fn (InstitutionResource $s) => in_array(strtolower((string) $s->status), ['published', 'approved', 'active'], true))->count();
        $pendingShowcasesCount = $showcaseResources->filter(fn (InstitutionResource $s) => in_array(strtolower((string) $s->status), ['pending', 'draft'], true))->count();

        $sortedShowcases = $showcaseResources->sortBy(function (InstitutionResource $s) {
            $st = strtolower((string) $s->status);
            return in_array($st, ['pending', 'draft'], true) ? 0 : 1;
        });

        $showcasesQueue = $sortedShowcases->take(6)->map(function (InstitutionResource $s) {
            $meta = is_array($s->metadata) ? $s->metadata : [];
            $status = strtolower((string) ($s->status ?? 'draft'));
            $isPublished = in_array($status, ['published', 'approved', 'active'], true);
            return [
                'id' => (string) $s->id,
                'title' => (string) $s->title,
                'student_name' => (string) ($meta['student_name'] ?? $meta['creator_name'] ?? 'Peserta Didik'),
                'major' => (string) ($meta['major'] ?? $meta['category'] ?? 'Karya Kreatif'),
                'status' => $status,
                'status_label' => $isPublished ? 'Tayang Publik' : 'Menunggu Kurasi',
                'is_published' => $isPublished,
                'thumbnail_url' => (string) ($meta['thumbnail_url'] ?? $meta['image_url'] ?? ''),
            ];
        })->values()->all();

        // Academic Events & Exhibitions agenda with H-X countdown (max 6)
        $nearestDays = null;
        $eventsAgenda = $eventResources->take(6)->map(function (InstitutionResource $ev) use ($today, &$nearestDays) {
            $meta = is_array($ev->metadata) ? $ev->metadata : [];
            $status = strtolower((string) ($ev->status ?? 'open'));
            $isActive = !in_array($status, ['completed', 'closed', 'inactive'], true);
            $rawDate = $meta['event_date'] ?? $meta['date'] ?? $meta['start_date'] ?? null;

            $daysRemaining = null;
            $countdownLabel = $isActive ? 'Terjadwal' : 'Selesai';
            if ($rawDate) {
                try {
                    $evDay = Carbon::parse((string) $rawDate)->startOfDay();
                    $daysRemaining = (int) $today->diffInDays($evDay, false);
                    if (!$isActive) {
                        $countdownLabel = 'Selesai';
                    } elseif ($daysRemaining > 0) {
                        $countdownLabel = 'H-' . $daysRemaining;
                        if ($nearestDays === null || $daysRemaining < $nearestDays) {
                            $nearestDays = $daysRemaining;
                        }
                    } elseif ($daysRemaining === 0) {
                        $countdownLabel = 'Hari Ini';
                        $nearestDays = 0;
                    } else {
                        $countdownLabel = 'Lewat H+' . abs($daysRemaining);
                    }
                } catch (\Throwable) {
                }
            }

            return [
                'id' => (string) $ev->id,
                'title' => (string) $ev->title,
                'location' => (string) ($meta['location'] ?? 'Lingkungan Institusi'),
                'event_date' => $rawDate ? (string) $rawDate : null,
                'days_remaining' => $daysRemaining,
                'countdown_label' => $countdownLabel,
                'status' => $status,
            ];
        })->values()->all();

        $activeProgramsCount = $programResources
            ->filter(fn (InstitutionResource $r) => !in_array(strtolower((string) $r->status), ['closed', 'completed', 'inactive', 'rejected'], true))
            ->count() + $activeOpps->count();

        $activeEventsCount = $eventResources
            ->filter(fn (InstitutionResource $r) => !in_array(strtolower((string) $r->status), ['closed', 'completed', 'inactive'], true))
            ->count();

        return [
            'summary' => [
                'active_programs_count' => $activeProgramsCount,
                'pending_applications_count' => $pendingApplicationsCount,
                'active_events_count' => $activeEventsCount,
                'events_count' => $eventResources->count(),
                'next_event_countdown_days' => $nearestDays,
                'partners_count' => $partnerResources->count(),
                'documents_count' => $documentResources->count(),
                'showcases_count' => $showcaseResources->count(),
                'showcases_published_count' => $publishedShowcasesCount,
                'showcases_pending_count' => $pendingShowcasesCount,
                'team_members_count' => $memberResources->count(),
            ],
            'programs_list' => $programsList,
            'showcases_queue' => $showcasesQueue,
            'events_agenda' => $eventsAgenda,
            'academic_profile' => [
                'institution_level' => (string) ($owner->institution_level ?? ''),
                'institution_majors' => is_array($owner->institution_majors) ? array_values($owner->institution_majors) : [],
                'institution_partnership_focus' => is_array($owner->institution_partnership_focus) ? array_values($owner->institution_partnership_focus) : [],
                'institution_region' => (string) ($owner->institution_region ?? ''),
                'can_edit' => $ctx['is_admin'] || $user->role === RoleType::Admin,
            ],
        ];
    }
}
