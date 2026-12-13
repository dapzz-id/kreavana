<?php

namespace Tests\Feature;

use App\Enums\CreatorSubRole;
use App\Enums\RoleType;
use App\Models\InstitutionResource;
use App\Models\Opportunity;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class InstitutionPortalDashboardTest extends TestCase
{
    use RefreshDatabase;

    public function test_institution_dashboard_overview_returns_real_database_portal_workspace(): void
    {
        $inst = User::factory()->create([
            'name' => 'SMK Negeri 1 Kreasi Nusantara',
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::INSTITUTION->value,
            'is_creator_approved' => true,
            'institution_level' => 'SMK / Vokasi',
            'institution_majors' => ['DKV', 'Broadcasting & Film'],
            'institution_partnership_focus' => ['Magang / PKL Industri', 'Teaching Factory (TEFA)'],
            'institution_region' => 'Kota Bekasi, Jawa Barat',
        ]);

        InstitutionResource::create([
            'user_id' => $inst->id,
            'resource_type' => 'programs',
            'title' => 'Program Magang PKL Industri Kreatif 2026',
            'status' => 'open',
            'metadata' => ['partner_name' => 'PT Studio Nusantara', 'quota' => 25],
        ]);

        InstitutionResource::create([
            'user_id' => $inst->id,
            'resource_type' => 'events',
            'title' => 'Pameran Karya Akhir DKV & Perfilman',
            'status' => 'open',
            'metadata' => [
                'location' => 'Aula SMK Negeri 1',
                'event_date' => now()->startOfDay()->addDays(7)->toDateString(),
            ],
        ]);

        InstitutionResource::create([
            'user_id' => $inst->id,
            'resource_type' => 'partners',
            'title' => 'PT Studio Nusantara',
            'status' => 'active',
        ]);

        InstitutionResource::create([
            'user_id' => $inst->id,
            'resource_type' => 'documents',
            'title' => 'MoU Kemitraan PKL 2026',
            'status' => 'active',
        ]);

        InstitutionResource::create([
            'user_id' => $inst->id,
            'resource_type' => 'showcases',
            'title' => 'Film Pendek — Langkah Pertama',
            'status' => 'published',
            'metadata' => ['student_name' => 'Raka Pratama', 'major' => 'Broadcasting'],
        ]);

        InstitutionResource::create([
            'user_id' => $inst->id,
            'resource_type' => 'showcases',
            'title' => 'Poster Kampanye Lingkungan',
            'status' => 'pending',
            'metadata' => ['student_name' => 'Siti Aisyah', 'major' => 'DKV'],
        ]);

        Opportunity::factory()->open()->forUser($inst->id)->create([
            'title' => 'Kolaborasi Produksi Film Antar SMK',
            'sub_role_slug' => 'institution',
        ]);

        $res = $this->actingAsApi($inst)
            ->getJson('/api/client-dashboard/overview?role_type=creator');

        $res->assertStatus(200);
        $ws = $res->json('data.institution_workspace');
        $this->assertNotNull($ws);

        $this->assertSame(2, $ws['summary']['active_programs_count']); // 1 resource + 1 opp
        $this->assertSame(1, $ws['summary']['active_events_count']);
        $this->assertSame(7, $ws['summary']['next_event_countdown_days']);
        $this->assertSame(1, $ws['summary']['partners_count']);
        $this->assertSame(1, $ws['summary']['documents_count']);
        $this->assertSame(1, $ws['summary']['showcases_published_count']);
        $this->assertSame(1, $ws['summary']['showcases_pending_count']);

        // Pending showcase prioritized first in curation queue
        $this->assertSame('Poster Kampanye Lingkungan', $ws['showcases_queue'][0]['title']);
        $this->assertFalse($ws['showcases_queue'][0]['is_published']);
        $this->assertSame('H-7', $ws['events_agenda'][0]['countdown_label']);
        $this->assertTrue($ws['academic_profile']['can_edit']);
        $this->assertSame('SMK / Vokasi', $ws['academic_profile']['institution_level']);
    }

    public function test_institution_academic_profile_enforces_rbac_multi_tenant_staff_and_validation(): void
    {
        $nonInst = User::factory()->create([
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::PHOTOGRAPHER->value,
            'is_creator_approved' => true,
        ]);

        $this->actingAsApi($nonInst)->getJson('/api/institution/academic-profile')->assertStatus(403);
        $this->actingAsApi($nonInst)->putJson('/api/institution/academic-profile', [
            'institution_level' => 'SMK / Vokasi',
        ])->assertStatus(403);

        $instOwner = User::factory()->create([
            'name' => 'Politeknik Kreatif Indonesia',
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::INSTITUTION->value,
            'is_creator_approved' => true,
            'institution_level' => 'Universitas / Politeknik',
        ]);

        // Create a non-admin staff member linked to parent institution
        $staff = User::factory()->create([
            'name' => 'Pembimbing Magang',
            'email' => 'pembimbing@poltek.ac.id',
            'role' => RoleType::User,
        ]);

        InstitutionResource::create([
            'user_id' => $instOwner->id,
            'resource_type' => 'members',
            'title' => 'Pembimbing Magang',
            'status' => 'active',
            'metadata' => [
                'user_id' => $staff->id,
                'email' => $staff->email,
                'role' => 'staf',
                'permissions' => ['program_magang', 'karya_siswa'],
            ],
        ]);

        // Staff can READ parent institution workspace, with can_edit = false
        $staffGet = $this->actingAsApi($staff)->getJson('/api/institution/academic-profile');
        $staffGet->assertStatus(200);
        $this->assertSame('Universitas / Politeknik', $staffGet->json('data.academic_profile.institution_level'));
        $this->assertFalse($staffGet->json('data.academic_profile.can_edit'));

        // Staff CANNOT modify parent institution academic profile (403)
        $this->actingAsApi($staff)->putJson('/api/institution/academic-profile', [
            'institution_region' => 'Bandung',
        ])->assertStatus(403);

        // Invalid level rejected (422)
        $this->actingAsApi($instOwner)->putJson('/api/institution/academic-profile', [
            'institution_level' => 'Unknown Level',
        ])->assertStatus(422);

        // Institution owner updates & deduplicates cleanly
        $updateRes = $this->actingAsApi($instOwner)->putJson('/api/institution/academic-profile', [
            'institution_level' => 'Universitas / Politeknik',
            'institution_majors' => ['Desain Komunikasi Visual', 'Film & Televisi', 'Desain Komunikasi Visual'],
            'institution_partnership_focus' => ['Magang / PKL Industri', 'Kolaborasi Antar-Institusi', 'Magang / PKL Industri'],
            'institution_region' => 'Jakarta Selatan',
        ]);

        $updateRes->assertStatus(200);
        $fresh = $instOwner->fresh();
        $this->assertSame(['Desain Komunikasi Visual', 'Film & Televisi'], $fresh->institution_majors);
        $this->assertSame(['Magang / PKL Industri', 'Kolaborasi Antar-Institusi'], $fresh->institution_partnership_focus);
        $this->assertSame('Jakarta Selatan', $fresh->institution_region);
    }
}
