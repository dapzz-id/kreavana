<?php

namespace Tests\Feature;

use App\Enums\ContractStatus;
use App\Enums\CreatorSubRole;
use App\Enums\RoleType;
use App\Enums\WorkStatus;
use App\Models\CreatorService;
use App\Models\JobContract;
use App\Models\Opportunity;
use App\Models\OpportunityApplication;
use App\Models\PortfolioItem;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class EditorPostProductionSuiteTest extends TestCase
{
    use RefreshDatabase;

    public function test_editor_dashboard_overview_returns_real_queue_sorted_by_sla_and_revisions(): void
    {
        $editor = User::factory()->create([
            'name' => 'Rizal Post-Pro',
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::EDITOR->value,
            'is_creator_approved' => true,
            'is_verified' => true,
            'used_storage_bytes' => 209715200, // 200 MB
            'editor_software' => ['DaVinci Resolve', 'Adobe Premiere Pro'],
            'editor_specialties' => ['Reels / TikTok Short-Form', 'Color Grading Cinema'],
            'editor_turnaround_sla' => '2 - 3 Hari Kerja',
            'editor_output_formats' => ['4K H.265 / ProRes', 'Vertical 9:16 Reels'],
        ]);

        $client = User::factory()->create(['role' => RoleType::User]);

        $oppLater = Opportunity::factory()->open()->forUser($client->id)->create([
            'title' => 'Edit Highlight Wedding 15 Menit',
            'sub_role_slug' => 'editor',
            'deadline' => now()->startOfDay()->addDays(5)->toDateString(),
        ]);

        $oppUrgent = Opportunity::factory()->open()->forUser($client->id)->create([
            'title' => 'Reels Campaign Brand Skincare (Revisi)',
            'sub_role_slug' => 'editor',
            'deadline' => now()->startOfDay()->addDays(1)->toDateString(),
        ]);

        OpportunityApplication::create([
            'opportunity_id' => $oppLater->id,
            'creator_id' => $editor->id,
            'sub_role_slug' => 'editor',
            'pitch_message' => 'Siap cutting & color grading.',
            'status' => 'approved',
            'worker_status' => 'in_progress',
            'worker_progress' => 65, // Color Grading & Finishing
        ]);

        OpportunityApplication::create([
            'opportunity_id' => $oppUrgent->id,
            'creator_id' => $editor->id,
            'sub_role_slug' => 'editor',
            'pitch_message' => 'Siap revisi cepat 24 jam.',
            'status' => 'approved',
            'worker_status' => 'revision',
            'worker_progress' => 80,
        ]);

        JobContract::create([
            'creator_id' => $editor->id,
            'client_id' => $client->id,
            'opportunity_id' => $oppUrgent->id,
            'title' => 'Kontrak Reels Skincare',
            'agreed_price' => 3500000,
            'escrow_amount' => 3500000,
            'contract_status' => ContractStatus::Active,
            'work_status' => WorkStatus::Revision,
            'payment_status' => 'escrow_held',
        ]);

        JobContract::create([
            'creator_id' => $editor->id,
            'client_id' => $client->id,
            'title' => 'Retouch Katalog Produk (Selesai)',
            'agreed_price' => 2000000,
            'escrow_amount' => 0,
            'contract_status' => ContractStatus::Active,
            'work_status' => WorkStatus::Completed,
            'payment_status' => 'released',
        ]);

        PortfolioItem::create([
            'user_id' => $editor->id,
            'title' => 'Before / After Color Grading TVC',
            'category' => 'color_grading',
            'image_url' => 'https://cdn.kreavana.com/editor/tvc-grade.jpg',
        ]);

        CreatorService::create([
            'creator_id' => $editor->id,
            'title' => 'Paket Edit 10 Video Reels + Subtitle',
            'description' => 'Turnaround 3 hari dengan 2x revisi.',
            'category' => 'creator_package',
            'package_type' => 'edit_harga',
            'price' => 1800000,
            'status' => 'active',
        ]);

        $res = $this->actingAsApi($editor)
            ->getJson('/api/client-dashboard/overview?role_type=creator');

        $res->assertStatus(200);
        $ws = $res->json('data.editor_workspace');
        $this->assertNotNull($ws);

        $this->assertSame(2, $ws['summary']['active_queue_count']);
        $this->assertSame(1, $ws['summary']['revisions_pending_count']);
        $this->assertSame(1, $ws['summary']['nearest_deadline_days']);
        $this->assertSame('H-1', $ws['summary']['nearest_deadline_label']);
        $this->assertSame(1, $ws['summary']['completed_projects_count']);
        $this->assertSame(1, $ws['summary']['portfolio_count']);
        $this->assertSame(1, $ws['summary']['active_packages_count']);
        $this->assertSame(3500000, $ws['summary']['escrow_held_amount']);
        $this->assertSame('Rp 3.500.000', $ws['summary']['escrow_held_formatted']);

        // Queue sorted by nearest deadline (H-1 first, then H-5)
        $this->assertSame('Reels Campaign Brand Skincare (Revisi)', $ws['editing_queue'][0]['title']);
        $this->assertTrue($ws['editing_queue'][0]['needs_revision']);
        $this->assertSame('H-1', $ws['editing_queue'][0]['countdown_label']);
        $this->assertSame('Color Grading & Finishing', $ws['editing_queue'][1]['stage_label']);

        // Delivered history contains completed contract
        $this->assertCount(1, $ws['delivered_history']);
        $this->assertSame('Retouch Katalog Produk (Selesai)', $ws['delivered_history'][0]['title']);
    }

    public function test_editor_studio_profile_supports_photo_editor_and_enforces_rbac(): void
    {
        $nonEditor = User::factory()->create([
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::MC->value,
            'is_creator_approved' => true,
        ]);

        $this->actingAsApi($nonEditor)->getJson('/api/editor/studio-profile')->assertStatus(403);
        $this->actingAsApi($nonEditor)->putJson('/api/editor/studio-profile', [
            'editor_software' => ['Premiere Pro'],
        ])->assertStatus(403);

        // Verify photo_editor alias also gets full access
        $photoEditor = User::factory()->create([
            'role' => RoleType::Creator,
            'sub_role' => 'photo_editor',
            'is_creator_approved' => true,
        ]);

        // Over max:15 software rejected (422)
        $this->actingAsApi($photoEditor)->putJson('/api/editor/studio-profile', [
            'editor_software' => array_map(fn ($i) => "App $i", range(1, 16)),
        ])->assertStatus(422);

        $res = $this->actingAsApi($photoEditor)->putJson('/api/editor/studio-profile', [
            'editor_software' => ['Adobe Lightroom', 'Adobe Photoshop', 'Adobe Lightroom'],
            'editor_specialties' => ['Photo Retouching & Beauty', 'Color Grading Cinema'],
            'editor_turnaround_sla' => 'Express 24 Jam',
            'editor_output_formats' => ['Hi-Res JPEG / TIFF', 'Hi-Res JPEG / TIFF'],
        ]);

        $res->assertStatus(200);
        $fresh = $photoEditor->fresh();
        $this->assertSame(['Adobe Lightroom', 'Adobe Photoshop'], $fresh->editor_software);
        $this->assertSame('Express 24 Jam', $fresh->editor_turnaround_sla);
        $this->assertSame(['Hi-Res JPEG / TIFF'], $fresh->editor_output_formats);

        $getRes = $this->actingAsApi($photoEditor)->getJson('/api/editor/studio-profile');
        $getRes->assertStatus(200);
        $this->assertSame('Express 24 Jam', $getRes->json('data.studio_profile.editor_turnaround_sla'));
    }

    public function test_creator_service_persists_structured_editing_package_specs(): void
    {
        $editor = User::factory()->create([
            'role' => RoleType::Creator,
            'sub_role' => CreatorSubRole::EDITOR->value,
            'is_creator_approved' => true,
        ]);

        $res = $this->actingAsApi($editor)->postJson('/api/creator-services', [
            'title' => 'Paket Editing YouTube Long-Form + Color Grade',
            'description' => 'Cut rapi, color grading DaVinci, subtitle dinamis, & 3x revisi.',
            'category' => 'creator_package',
            'package_type' => 'edit_harga',
            'price' => 2500000,
            'thumbnail_url' => 'https://cdn.kreavana.com/thumbs/edit-yt.jpg',
            'package_specs' => json_encode([
                'edit_media_type' => 'Video Long-Form',
                'delivery_days' => 3,
                'revisions_count' => 3,
                'includes_color_grading' => true,
                'includes_subtitles' => true,
                'includes_licensed_audio' => true,
                'includes_project_file' => false,
            ]),
        ]);

        $res->assertStatus(201);
        $service = CreatorService::find($res->json('data.id'));
        $this->assertNotNull($service);
        $this->assertSame('Video Long-Form', $service->package_specs['edit_media_type']);
        $this->assertSame(3, $service->package_specs['delivery_days']);
        $this->assertSame(3, $service->package_specs['revisions_count']);
        $this->assertTrue($service->package_specs['includes_color_grading']);
        $this->assertTrue($service->package_specs['includes_subtitles']);
        $this->assertTrue($service->package_specs['includes_licensed_audio']);
        $this->assertFalse($service->package_specs['includes_project_file']);
    }
}
