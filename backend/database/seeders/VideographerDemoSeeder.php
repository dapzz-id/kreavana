<?php

namespace Database\Seeders;

use App\Enums\ContractStatus;
use App\Enums\ConversationType;
use App\Enums\MessageType;
use App\Enums\NotificationType;
use App\Enums\RoleType;
use App\Enums\WorkStatus;
use App\Models\Chat;
use App\Models\Collaboration;
use App\Models\CollaborationMember;
use App\Models\CreatorCapacitySchedule;
use App\Models\CreatorService;
use App\Models\JobContract;
use App\Models\JobStatusHistory;
use App\Models\Message;
use App\Models\Notification;
use App\Models\Opportunity;
use App\Models\OpportunityApplication;
use App\Models\OpportunityRequirement;
use App\Models\PortfolioItem;
use App\Models\StorageFile;
use App\Models\User;
use Carbon\Carbon;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;

class VideographerDemoSeeder extends Seeder
{
    public function run(): void
    {
        $videographer = User::where('email', 'videographer@kreavana.id')->first();
        if (!$videographer) {
            $this->command?->warn('VideographerDemoSeeder: videographer@kreavana.id tidak ditemukan. Lewati.');
            return;
        }

        $client = User::where('email', 'client@kreavana.id')->first();
        $corporate = User::where('email', 'corporate@kreavana.id')->first();
        $eoDemo = User::where('email', 'eo@kreavana.id')->first()
            ?? User::where('email', 'event.organizer@kreavana.id')->first();
        $institution = User::where('email', 'institution@kreavana.id')->first();

        $primaryClient = $corporate ?? $client ?? $eoDemo;

        // 1. Studio Profile (Rig Kamera, Format Output, Genre Video, & Area Syuting)
        $videographer->update([
            'is_creator_approved' => true,
            'is_verified' => true,
            'verification_type' => $videographer->verification_type ?: 'creator',
            'max_work_capacity' => max(2, (int) ($videographer->max_work_capacity ?? 2)),
            'video_gear' => [
                'Sony FX3 Cinema Line',
                'Sony FX6 Full-Frame',
                'Sony FE 24-70mm f/2.8 GM II',
                'DJI RS4 Pro Gimbal',
                'DJI Mavic 3 Pro Cine',
                'Sennheiser MKH 416 + Zoom F6',
                'Aputure 300d II + Softbox',
            ],
            'video_capabilities' => [
                '4K 60fps 10-bit',
                'S-Log3 / DaVinci Grading',
                'Vertical Reels (9:16)',
                'Multi-Cam Setup',
                'Drone Aerial 4K',
                'Wireless Audio Pro',
            ],
            'video_niches' => [
                'Company Profile',
                'TVC / Iklan Komersial',
                'Aftermovie Event',
                'Wedding Cinema',
                'Dokumenter',
            ],
            'video_service_areas' => [
                'Jabodetabek',
                'Bandung',
                'Yogyakarta',
                'Surabaya',
                'Bali',
            ],
        ]);

        // 2. Paket Harga Videographer (package_type = video_paket)
        $packages = [
            [
                'title' => 'Paket Video Company Profile 4K',
                'description' => 'Produksi video profil korporat 4K multi-angle dengan wawancara eksekutif, aerial drone, dan color grading cinema.',
                'price' => 15000000.00,
                'duration_info' => '8 jam syuting',
                'status' => 'active',
                'thumbnail_url' => 'https://images.unsplash.com/photo-1579632652768-6cb9dcf85912?auto=format&fit=crop&w=1200&q=80',
                'package_specs' => [
                    'shoot_duration_hours' => 8,
                    'final_video_minutes' => 5,
                    'resolution' => '4K 60fps Cinema',
                    'delivery_days' => 14,
                    'revisions_count' => 2,
                    'includes_color_grading' => true,
                    'includes_drone' => true,
                    'includes_vertical_reels' => false,
                    'includes_raw_footage' => false,
                ],
            ],
            [
                'title' => 'Paket Aftermovie Event & Festival + Reels',
                'description' => 'Liputan acara 1 hari penuh dengan gimbal cinema rig, audio direct mixer, dan bonus 2 video reels vertikal siap tayang.',
                'price' => 8500000.00,
                'duration_info' => '8 jam syuting',
                'status' => 'active',
                'thumbnail_url' => 'https://images.unsplash.com/photo-1492691527719-9d1e07e534b4?auto=format&fit=crop&w=1200&q=80',
                'package_specs' => [
                    'shoot_duration_hours' => 8,
                    'final_video_minutes' => 3,
                    'resolution' => '4K UHD',
                    'delivery_days' => 7,
                    'revisions_count' => 2,
                    'includes_color_grading' => true,
                    'includes_drone' => false,
                    'includes_vertical_reels' => true,
                    'includes_raw_footage' => false,
                ],
            ],
            [
                'title' => 'Paket Iklan Komersial / TVC Produk Brand',
                'description' => 'Produksi iklan produk studio & outdoor dengan pencahayaan Aputure, storyboard, talent direction, dan master grading.',
                'price' => 12000000.00,
                'duration_info' => '10 jam syuting',
                'status' => 'active',
                'thumbnail_url' => 'https://images.unsplash.com/photo-1485846234645-a62644f84728?auto=format&fit=crop&w=1200&q=80',
                'package_specs' => [
                    'shoot_duration_hours' => 10,
                    'final_video_minutes' => 2,
                    'resolution' => '4K 60fps Cinema',
                    'delivery_days' => 10,
                    'revisions_count' => 3,
                    'includes_color_grading' => true,
                    'includes_drone' => false,
                    'includes_vertical_reels' => true,
                    'includes_raw_footage' => true,
                ],
            ],
            [
                'title' => 'Paket Cinematic Wedding Full-Day Highlight',
                'description' => 'Dokumentasi akad & resepsi dua kamera cinema, rekaman suara jernih, teaser H+2, dan film highlight 6 menit.',
                'price' => 9500000.00,
                'duration_info' => '12 jam syuting',
                'status' => 'active',
                'thumbnail_url' => 'https://images.unsplash.com/photo-1519741497674-611481863552?auto=format&fit=crop&w=1200&q=80',
                'package_specs' => [
                    'shoot_duration_hours' => 12,
                    'final_video_minutes' => 6,
                    'resolution' => '4K UHD',
                    'delivery_days' => 14,
                    'revisions_count' => 2,
                    'includes_color_grading' => true,
                    'includes_drone' => true,
                    'includes_vertical_reels' => true,
                    'includes_raw_footage' => false,
                ],
            ],
            [
                'title' => 'Paket Dokumenter Ekspedisi & CSR Korporat',
                'description' => 'Liputan dokumenter lapangan 2 hari lengkap dengan aerial footage, sound recording wawancara, dan arsip raw terorganisir.',
                'price' => 22000000.00,
                'duration_info' => '24 jam syuting',
                'status' => 'pending',
                'thumbnail_url' => 'https://images.unsplash.com/photo-1536240478700-b869070f9279?auto=format&fit=crop&w=1200&q=80',
                'package_specs' => [
                    'shoot_duration_hours' => 24,
                    'final_video_minutes' => 12,
                    'resolution' => '4K 60fps Cinema',
                    'delivery_days' => 21,
                    'revisions_count' => 3,
                    'includes_color_grading' => true,
                    'includes_drone' => true,
                    'includes_vertical_reels' => false,
                    'includes_raw_footage' => true,
                ],
            ],
        ];

        $primaryVideoPackage = null;
        foreach ($packages as $pkg) {
            $service = CreatorService::updateOrCreate(
                [
                    'creator_id' => $videographer->id,
                    'title' => $pkg['title'],
                ],
                [
                    'description' => $pkg['description'],
                    'category' => 'creator_package',
                    'package_type' => 'video_paket',
                    'price' => $pkg['price'],
                    'duration_info' => $pkg['duration_info'],
                    'thumbnail_url' => $pkg['thumbnail_url'],
                    'status' => $pkg['status'],
                    'package_specs' => $pkg['package_specs'],
                ]
            );
            if ($primaryVideoPackage === null && $pkg['status'] === 'active') {
                $primaryVideoPackage = $service;
            }
        }

        // 3. Equipment & Rig (category/package_type = video_equipment)
        $equipmentItems = [
            [
                'title' => 'Sony FX3 + FX6 Dual Cinema Camera Rig',
                'description' => 'Dual full-frame cinema line 4K 120fps 10-bit S-Log3 dengan CFexpress Type A & V-Mount power system.',
                'price' => 2500000.00,
                'duration_info' => 'Tersedia • Cinema A-Cam & B-Cam',
                'thumbnail_url' => 'https://images.unsplash.com/photo-1516035069371-29a1b244cc32?auto=format&fit=crop&w=1200&q=80',
            ],
            [
                'title' => 'Sony G Master Lens Trio (16-35, 24-70, 70-200mm f/2.8)',
                'description' => 'Set lensa prima dan zoom cepat f/2.8 GM II lengkap dengan filter ND variable & Black Pro-Mist 1/4.',
                'price' => 1500000.00,
                'duration_info' => 'Tersedia • Optik Komersial',
                'thumbnail_url' => 'https://images.unsplash.com/photo-1502982720700-bfff97f2ecac?auto=format&fit=crop&w=1200&q=80',
            ],
            [
                'title' => 'DJI RS4 Pro 3-Axis Gimbal + Wireless Follow Focus',
                'description' => 'Stabilizer motor torsi tinggi dengan LiDAR range finder, monitor SDI/HDMI wireless Hollyland Mars 4K.',
                'price' => 750000.00,
                'duration_info' => 'Tersedia • Stabilizer & Monitoring',
                'thumbnail_url' => 'https://images.unsplash.com/photo-1533750349088-cd871a92f312?auto=format&fit=crop&w=1200&q=80',
            ],
            [
                'title' => 'DJI Mavic 3 Pro Cine Aerial Drone (Apple ProRes)',
                'description' => 'Drone tri-kamera Hasselblad dengan pilot bersertifikat dan rekaman udara 5.1K untuk landscape & venue.',
                'price' => 1800000.00,
                'duration_info' => 'Tersedia • Aerial 5.1K',
                'thumbnail_url' => 'https://images.unsplash.com/photo-1508614589041-895b88991e3e?auto=format&fit=crop&w=1200&q=80',
            ],
            [
                'title' => 'Audio & Key Light Kit (Sennheiser MKH 416 + Aputure 300d II)',
                'description' => 'Shotgun mic broadcast, 32-bit float field recorder Zoom F6, dan LED key light 300W + Light Dome II.',
                'price' => 1200000.00,
                'duration_info' => 'Tersedia • Audio & Lighting',
                'thumbnail_url' => 'https://images.unsplash.com/photo-1598488035139-bdbb2231ce04?auto=format&fit=crop&w=1200&q=80',
            ],
        ];

        foreach ($equipmentItems as $gear) {
            CreatorService::updateOrCreate(
                [
                    'creator_id' => $videographer->id,
                    'title' => $gear['title'],
                ],
                [
                    'description' => $gear['description'],
                    'category' => 'video_equipment',
                    'package_type' => 'video_equipment',
                    'price' => $gear['price'],
                    'duration_info' => $gear['duration_info'],
                    'thumbnail_url' => $gear['thumbnail_url'],
                    'status' => 'active',
                ]
            );
        }

        // 4. Showreel & Galeri (PortfolioItem dengan image_url valid)
        $showreels = [
            [
                'title' => 'Company Profile Video',
                'category' => 'Corporate',
                'description' => 'Video profil perusahaan manufaktur & teknologi ramah lingkungan dengan visual pabrik, drone aerial, dan wawancara direksi.',
                'image_url' => 'https://images.unsplash.com/photo-1579632652768-6cb9dcf85912?auto=format&fit=crop&w=1200&q=80',
                'location' => 'Jakarta Selatan',
                'client_name' => 'PT Transforma Alam Nusantara',
                'event_date' => Carbon::now()->subDays(28)->toDateString(),
                'sort_order' => 0,
            ],
            [
                'title' => 'Wedding Cinematic Video',
                'category' => 'Wedding',
                'description' => 'Film pernikahan sinematik bernuansa hangat dengan audio narasi janji suci dan color grading film look.',
                'image_url' => 'https://images.unsplash.com/photo-1519741497674-611481863552?auto=format&fit=crop&w=1200&q=80',
                'location' => 'Bandung, Jawa Barat',
                'client_name' => 'Raka & Nadia',
                'event_date' => Carbon::now()->subDays(21)->toDateString(),
                'sort_order' => 1,
            ],
            [
                'title' => 'Aftermovie Festival Musik Indie Jakarta 2026',
                'category' => 'Aftermovie',
                'description' => 'Highlight energi panggung utama, transisi ritmis multi-kamera 4K 60fps, dan crowd ambience malam hari.',
                'image_url' => 'https://images.unsplash.com/photo-1492691527719-9d1e07e534b4?auto=format&fit=crop&w=1200&q=80',
                'location' => 'Istora Senayan, Jakarta',
                'client_name' => 'Kreavana Live Event',
                'event_date' => Carbon::now()->subDays(14)->toDateString(),
                'sort_order' => 2,
            ],
            [
                'title' => 'TVC Komersial Kopi Artisan Nusantara 4K',
                'category' => 'Commercial',
                'description' => 'Iklan produk makro 120fps slow-motion dengan pencahayaan studio dramatis dan sound design autentik.',
                'image_url' => 'https://images.unsplash.com/photo-1485846234645-a62644f84728?auto=format&fit=crop&w=1200&q=80',
                'location' => 'Studio Gaharu, Jakarta',
                'client_name' => 'Kopi Kintamani Roastery',
                'event_date' => Carbon::now()->subDays(9)->toDateString(),
                'sort_order' => 3,
            ],
            [
                'title' => 'Dokumenter Pelestarian Pesisir & Ekraf Daerah',
                'category' => 'Documentary',
                'description' => 'Film dokumenter pendek 8 menit menyoroti pengrajin lokal dan ekosistem pesisir dengan aerial 5.1K.',
                'image_url' => 'https://images.unsplash.com/photo-1536240478700-b869070f9279?auto=format&fit=crop&w=1200&q=80',
                'location' => 'Banyuwangi, Jawa Timur',
                'client_name' => 'Dinas Pariwisata & Ekraf',
                'event_date' => Carbon::now()->subDays(5)->toDateString(),
                'sort_order' => 4,
            ],
        ];

        foreach ($showreels as $sr) {
            PortfolioItem::updateOrCreate(
                [
                    'user_id' => $videographer->id,
                    'title' => $sr['title'],
                ],
                [
                    'category' => $sr['category'],
                    'description' => $sr['description'],
                    'image_url' => $sr['image_url'],
                    'location' => $sr['location'],
                    'client_name' => $sr['client_name'],
                    'event_date' => $sr['event_date'],
                    'sort_order' => $sr['sort_order'],
                    'source' => 'internal',
                    'verification_status' => 'verified',
                ]
            );
        }

        // 5. Proyek Peluang & Pipeline Pascaproduksi (Opportunity + OpportunityApplication)
        if ($primaryClient) {
            $pipelineOpps = [
                [
                    'title' => 'Produksi Video Company Profile PT Transforma Alam 2026',
                    'description' => 'Produksi video profil korporat 4K lengkap dengan wawancara direksi, drone fasilitas pabrik, dan color grading.',
                    'location' => 'Kawasan SCBD, Jakarta Selatan',
                    'budget_range' => 'Rp 15.000.000 - Rp 20.000.000',
                    'opp_status' => 'open',
                    'bid_price' => 15000000.00,
                    'worker_status' => 'in_progress',
                    'worker_progress' => 70, // Color Grading & Audio Mix
                    'deliverables' => [
                        ['name' => 'RoughCut_v1_Transforma.mp4', 'url' => 'https://cdn.kreavana.id/drafts/roughcut_transforma.mp4'],
                    ],
                    'event_offset_days' => 2,
                ],
                [
                    'title' => 'Liputan Aftermovie Konser Musik Senayan 2026',
                    'description' => 'Dokumentasi multi-cam festival musik, wawancara musisi backstage, dan aftermovie vertikal + landscape.',
                    'location' => 'Senayan, Jakarta Pusat',
                    'budget_range' => 'Rp 12.000.000 - Rp 16.000.000',
                    'opp_status' => 'open',
                    'bid_price' => 12500000.00,
                    'worker_status' => 'in_progress',
                    'worker_progress' => 35, // Assembly & Rough Cut
                    'deliverables' => [],
                    'event_offset_days' => 5,
                ],
                [
                    'title' => 'Video Peluncuran Produk Kopi Nusantara Series',
                    'description' => 'Video komersial launching produk kemasan baru untuk kampanye digital Instagram Reels & YouTube.',
                    'location' => 'Kemang, Jakarta Selatan',
                    'budget_range' => 'Rp 9.000.000 - Rp 12.000.000',
                    'opp_status' => 'open',
                    'bid_price' => 9500000.00,
                    'worker_status' => 'submitted',
                    'worker_progress' => 95, // Final Render / Review Klien
                    'deliverables' => [
                        ['name' => 'Master_4K_KopiNusantara.mp4', 'url' => 'https://cdn.kreavana.id/masters/kopi_nusantara_4k.mp4'],
                        ['name' => 'Reels_Vertical_9x16.mp4', 'url' => 'https://cdn.kreavana.id/masters/kopi_reels.mp4'],
                    ],
                    'event_offset_days' => 1,
                ],
            ];

            foreach ($pipelineOpps as $po) {
                $opp = Opportunity::firstOrCreate(
                    [
                        'title' => $po['title'],
                        'posted_by' => $primaryClient->id,
                    ],
                    [
                        'description' => $po['description'],
                        'sub_role_slug' => 'videographer',
                        'type' => 'project',
                        'location' => $po['location'],
                        'location_category' => 'urban',
                        'deadline' => Carbon::today()->addDays($po['event_offset_days'] + 7)->toDateString(),
                        'event_date' => Carbon::today()->addDays($po['event_offset_days'])->toDateString(),
                        'event_start_date' => Carbon::today()->addDays($po['event_offset_days'])->toDateString(),
                        'event_end_date' => Carbon::today()->addDays($po['event_offset_days'] + 1)->toDateString(),
                        'poster_url' => 'https://images.unsplash.com/photo-1492691527719-9d1e07e534b4?auto=format&fit=crop&w=800&q=80',
                        'banner_url' => 'https://images.unsplash.com/photo-1492691527719-9d1e07e534b4?auto=format&fit=crop&w=1200&q=80',
                        'budget_range' => $po['budget_range'],
                        'status' => $po['opp_status'],
                        'escrow_status' => 'held',
                        'escrow_amount' => $po['bid_price'],
                        'event_progress' => $po['worker_progress'],
                    ]
                );

                OpportunityRequirement::firstOrCreate(
                    ['opportunity_id' => $opp->id, 'sub_role_slug' => 'videographer'],
                    ['quantity' => 1, 'notes' => 'Cinema camera 4K 60fps & color grading DaVinci Resolve']
                );

                OpportunityApplication::updateOrCreate(
                    [
                        'opportunity_id' => $opp->id,
                        'creator_id' => $videographer->id,
                    ],
                    [
                        'sub_role_slug' => 'videographer',
                        'pitch_message' => 'Tim produksi Sony FX3/FX6 siap menangani syuting dan pascaproduksi sesuai brief.',
                        'bid_price' => $po['bid_price'],
                        'status' => 'approved',
                        'worker_status' => $po['worker_status'],
                        'worker_progress' => $po['worker_progress'],
                        'submitted_deliverables' => $po['deliverables'],
                        'payment_status' => 'escrow_held',
                        'reviewed_at' => Carbon::now()->subDays(3),
                    ]
                );
            }
        }

        // 6. Kontrak & Jadwal Syuting Mendatang (Call Sheet H-X + Pendapatan Bulan Ini)
        if ($primaryClient) {
            $contracts = [
                [
                    'client_id' => $primaryClient->id,
                    'title' => 'Syuting Video Company Profile PT Transforma Alam',
                    'description' => 'Hari syuting utama wawancara direksi & b-roll fasilitas operasional 4K 60fps.',
                    'agreed_price' => 15000000.00,
                    'escrow_amount' => 15000000.00,
                    'payment_status' => 'escrow_held',
                    'contract_status' => ContractStatus::Active,
                    'work_status' => WorkStatus::InProgress,
                    'start_offset' => 2,
                    'end_offset' => 3,
                    'deadline_offset' => 10,
                ],
                [
                    'client_id' => ($eoDemo ?? $primaryClient)->id,
                    'title' => 'Liputan Aftermovie Konser Musik Senayan 2026',
                    'description' => 'Call sheet syuting festival musik 2 kamera cinema + gimbal di Istora Senayan.',
                    'agreed_price' => 12500000.00,
                    'escrow_amount' => 12500000.00,
                    'payment_status' => 'escrow_held',
                    'contract_status' => ContractStatus::Approved,
                    'work_status' => WorkStatus::Scheduled,
                    'start_offset' => 5,
                    'end_offset' => 6,
                    'deadline_offset' => 13,
                ],
                [
                    'client_id' => ($client ?? $primaryClient)->id,
                    'title' => 'Produksi TVC Launching Produk Kopi Nusantara',
                    'description' => 'Sesi syuting komersial studio dengan lighting set penuh & makro slow-motion.',
                    'agreed_price' => 18000000.00,
                    'escrow_amount' => 0.00,
                    'payment_status' => 'unpaid',
                    'contract_status' => ContractStatus::Proposed,
                    'work_status' => WorkStatus::Pending,
                    'start_offset' => 9,
                    'end_offset' => 10,
                    'deadline_offset' => 17,
                ],
                [
                    'client_id' => ($institution ?? $primaryClient)->id,
                    'title' => 'Dokumenter Tahunan Kampus ISRK 2026',
                    'description' => 'Produksi video dokumenter akademik 4K dan penyerahan master render final.',
                    'agreed_price' => 11500000.00,
                    'escrow_amount' => 11500000.00,
                    'payment_status' => 'paid',
                    'contract_status' => ContractStatus::Completed,
                    'work_status' => WorkStatus::Completed,
                    'start_offset' => -6,
                    'end_offset' => -4,
                    'deadline_offset' => -2,
                ],
            ];

            foreach ($contracts as $cData) {
                $contract = JobContract::updateOrCreate(
                    [
                        'client_id' => $cData['client_id'],
                        'creator_id' => $videographer->id,
                        'title' => $cData['title'],
                    ],
                    [
                        'creator_service_id' => $primaryVideoPackage?->id,
                        'description' => $cData['description'],
                        'terms' => 'Pembayaran aman via Escrow Kreavana, maksimal 2 kali revisi minor.',
                        'agreed_price' => $cData['agreed_price'],
                        'escrow_amount' => $cData['escrow_amount'],
                        'payment_status' => $cData['payment_status'],
                        'contract_status' => $cData['contract_status'],
                        'work_status' => $cData['work_status'],
                        'scheduled_start_date' => Carbon::today()->addDays($cData['start_offset'])->toDateString(),
                        'scheduled_end_date' => Carbon::today()->addDays($cData['end_offset'])->toDateString(),
                        'deadline' => Carbon::today()->addDays($cData['deadline_offset'])->toDateString(),
                        'creator_approved' => true,
                        'client_approved' => $cData['contract_status'] !== ContractStatus::Proposed,
                        'completed_at' => $cData['work_status'] === WorkStatus::Completed ? Carbon::now()->subDay() : null,
                    ]
                );

                // Pastikan updated_at berada di bulan berjalan untuk kontrak completed bulan ini
                if ($cData['work_status'] === WorkStatus::Completed) {
                    $contract->touch();
                }

                JobStatusHistory::firstOrCreate([
                    'job_contract_id' => $contract->id,
                    'actor_id' => $cData['client_id'],
                    'transition' => 'created',
                    'to_contract_status' => ContractStatus::Draft->value,
                    'to_work_status' => WorkStatus::Pending->value,
                ]);
            }
        }

        // 7. Kapasitas & Jadwal Mendatang (non-conflicting dengan kontrak H+2..H+3 & H+5..H+6)
        $schedules = [
            ['offset' => 1, 'max_capacity' => 2, 'is_unavailable' => false, 'notes' => 'Slot Syuting & Pra-Produksi Tersedia'],
            ['offset' => 4, 'max_capacity' => 1, 'is_unavailable' => false, 'notes' => 'Khusus Sesi Half-Day / Scouting Lokasi'],
            ['offset' => 7, 'max_capacity' => 2, 'is_unavailable' => false, 'notes' => 'Jadwal Produksi Reguler Tersedia'],
            ['offset' => 8, 'max_capacity' => 0, 'is_unavailable' => true, 'notes' => 'Maintenance Rig & Kalibrasi Sensor Kamera'],
            ['offset' => 11, 'max_capacity' => 2, 'is_unavailable' => false, 'notes' => 'Tersedia untuk Liputan Event / Komersial'],
            ['offset' => 13, 'max_capacity' => 2, 'is_unavailable' => false, 'notes' => 'Tersedia untuk Produksi Full-Day'],
        ];

        foreach ($schedules as $s) {
            CreatorCapacitySchedule::updateOrCreate(
                [
                    'creator_id' => $videographer->id,
                    'date' => Carbon::today()->addDays($s['offset'])->toDateString(),
                ],
                [
                    'max_capacity' => $s['max_capacity'],
                    'is_unavailable' => $s['is_unavailable'],
                    'notes' => $s['notes'],
                ]
            );
        }

        // 8. Kolaborasi Kreator (mengikutsertakan @videographer_demo sebagai requester & anggota aktif)
        $dimas = User::where('email', 'dimas.arya@kreavana.id')->first();
        $sarah = User::where('email', 'sarah.putri@kreavana.id')->first();
        $aditya = User::where('email', 'aditya.pratama@kreavana.id')->first();

        $videoCollab = Collaboration::updateOrCreate(
            [
                'requester_id' => $videographer->id,
                'project_title' => 'Produksi Series Dokumenter UMKM Kuliner Nusantara',
            ],
            [
                'description' => 'Kolaborasi produksi 4 episode mini-dokumenter kuliner khas daerah. Membutuhkan Colorist DaVinci & Sound Designer.',
                'project_location' => 'Jakarta & Bandung',
                'status' => 'active',
                'start_date' => Carbon::today()->addDays(4)->toDateString(),
                'end_date' => Carbon::today()->addDays(24)->toDateString(),
                'budget_min' => 14000000,
                'budget_max' => 18500000,
                'notes' => json_encode([
                    'neededRoles' => ['Colorist DaVinci', 'Sound Designer', 'Drone Pilot'],
                    'compensationType' => 'Escrow Kreavana & Bagi Hasil',
                    'tags' => ['Dokumenter', 'Kuliner', '4K Cinema'],
                    'maxMembers' => 5,
                ]),
            ]
        );

        CollaborationMember::updateOrCreate(
            ['collaboration_id' => $videoCollab->id, 'user_id' => $videographer->id],
            ['role' => 'Lead Videographer & Director', 'status' => 'active', 'joined_at' => now()]
        );
        if ($sarah) {
            CollaborationMember::updateOrCreate(
                ['collaboration_id' => $videoCollab->id, 'user_id' => $sarah->id],
                ['role' => 'Colorist DaVinci', 'status' => 'active', 'joined_at' => now()]
            );
        }
        if ($aditya) {
            CollaborationMember::updateOrCreate(
                ['collaboration_id' => $videoCollab->id, 'user_id' => $aditya->id],
                ['role' => 'Sound Designer', 'status' => 'invited']
            );
        }

        if ($dimas) {
            $partnerCollab = Collaboration::firstOrCreate(
                [
                    'requester_id' => $dimas->id,
                    'project_title' => 'Produksi Video Iklan Pariwisata Wonderful Indonesia 2026',
                ],
                [
                    'description' => 'Membutuhkan drone pilot bersertifikat FPV dan videografer cinema untuk shooting di Labuan Bajo & Bali.',
                    'project_location' => 'Bali & Labuan Bajo',
                    'status' => 'active',
                    'start_date' => Carbon::today()->addDays(12)->toDateString(),
                    'end_date' => Carbon::today()->addDays(20)->toDateString(),
                    'budget_min' => 18500000,
                    'budget_max' => 20000000,
                    'notes' => json_encode([
                        'neededRoles' => ['Cinema Videographer', 'Drone Pilot FPV', 'Colorist'],
                        'compensationType' => 'Bagi Hasil & Fee Tetap',
                        'tags' => ['Cinematic', 'Travel', 'Commercial'],
                        'maxMembers' => 6,
                    ]),
                ]
            );

            CollaborationMember::updateOrCreate(
                ['collaboration_id' => $partnerCollab->id, 'user_id' => $videographer->id],
                ['role' => 'Cinema A-Cam Videographer', 'status' => 'active', 'joined_at' => now()]
            );
        }

        // 9. Pastikan seluruh chat milik @videographer_demo memiliki pesan awal yang nyata
        $chatIds = DB::table('chat_participants')
            ->where('user_id', $videographer->id)
            ->pluck('chat_id');

        foreach ($chatIds as $chatId) {
            if (Message::where('chat_id', $chatId)->exists()) {
                continue;
            }
            $otherUserId = DB::table('chat_participants')
                ->where('chat_id', $chatId)
                ->where('user_id', '!=', $videographer->id)
                ->value('user_id');

            if (!$otherUserId) {
                continue;
            }

            Message::create([
                'chat_id' => $chatId,
                'user_id' => $otherUserId,
                'type' => MessageType::Text,
                'message' => 'Halo tim Kreavana Demo Videographer, apakah slot syuting bulan ini masih tersedia untuk liputan acara kami?',
                'created_at' => Carbon::now()->subHours(5),
                'updated_at' => Carbon::now()->subHours(5),
            ]);
            Message::create([
                'chat_id' => $chatId,
                'user_id' => $videographer->id,
                'type' => MessageType::Text,
                'message' => 'Halo! Slot produksi masih tersedia. Silakan kirimkan rundown dan lokasi acara agar kami siapkan estimasi rig & paketnya.',
                'created_at' => Carbon::now()->subHours(4),
                'updated_at' => Carbon::now()->subHours(4),
            ]);
        }

        // Pastikan chat aktif dengan EO juga tersedia jika belum ada
        if ($eoDemo) {
            $existingEoChatId = DB::table('chat_participants as cp1')
                ->join('chat_participants as cp2', 'cp1.chat_id', '=', 'cp2.chat_id')
                ->where('cp1.user_id', $videographer->id)
                ->where('cp2.user_id', $eoDemo->id)
                ->value('cp1.chat_id');

            if (!$existingEoChatId) {
                $eoChat = Chat::create([
                    'type' => ConversationType::Personal,
                    'name' => 'Koordinasi Call Sheet EO x Videografer',
                ]);
                DB::table('chat_participants')->insertOrIgnore([
                    ['chat_id' => $eoChat->id, 'user_id' => $videographer->id, 'status' => 'joined', 'created_at' => now(), 'updated_at' => now()],
                    ['chat_id' => $eoChat->id, 'user_id' => $eoDemo->id, 'status' => 'joined', 'created_at' => now(), 'updated_at' => now()],
                ]);
                Message::create([
                    'chat_id' => $eoChat->id,
                    'user_id' => $eoDemo->id,
                    'type' => MessageType::Text,
                    'message' => 'Halo, rundown panggung Konser Senayan sudah final. Crew call time pukul 13.00 WIB di Gate VIP ya.',
                    'created_at' => Carbon::now()->subHours(2),
                    'updated_at' => Carbon::now()->subHours(2),
                ]);
                Message::create([
                    'chat_id' => $eoChat->id,
                    'user_id' => $videographer->id,
                    'type' => MessageType::Text,
                    'message' => 'Siap! Tim dual Sony FX3 + audio direct mixer sudah dijadwalkan hadir pukul 12.30 WIB untuk soundcheck.',
                    'created_at' => Carbon::now()->subHour(),
                    'updated_at' => Carbon::now()->subHour(),
                ]);
            }
        }

        // 10. Cloud Storage Files (MinIO/Public demo files fisik nyata agar View & Download valid)
        $storageSpecs = [
            [
                'original_name' => 'CallSheet_PT_Transforma_Alam_2026.txt',
                'stored_name' => 'videographer_demo_callsheet_2026.txt',
                'category' => 'creator_upload',
                'mime_type' => 'text/plain',
                'content' => "CALL SHEET PRODUKSI VIDEO COMPANY PROFILE\nKlien: PT Transforma Alam\nCrew: Sony FX3 + FX6, Gimbal DJI RS4 Pro, Drone Mavic 3 Pro\nCall Time: 08:00 WIB - SCBD Jakarta\n",
            ],
            [
                'original_name' => 'Brief_Aftermovie_Senayan_2026.txt',
                'stored_name' => 'videographer_demo_brief_senayan.txt',
                'category' => 'creator_upload',
                'mime_type' => 'text/plain',
                'content' => "PRODUCTION BRIEF AFTERMOVIE\nEvent: Konser Musik Senayan 2026\nDeliverables: 1x Aftermovie 3 Menit 4K, 2x Vertical Reels 9:16\nColor Space: Sony S-Log3 / S-Gamut3.Cine\n",
            ],
            [
                'original_name' => 'LUT_Cinema_SLog3_Notes.txt',
                'stored_name' => 'videographer_demo_lut_slog3_notes.txt',
                'category' => 'portfolio',
                'mime_type' => 'text/plain',
                'content' => "KREAVANA CINEMA COLOR PIPELINE\nCamera Input: S-Log3 / S-Gamut3.Cine\nTimeline Working Space: DaVinci Wide Gamut\nDelivery Output: Rec.709 Gamma 2.4 (4K UHD H.265 / ProRes 422)\n",
            ],
            [
                'original_name' => 'Checklist_Rig_Dual_Camera_FX3.txt',
                'stored_name' => 'videographer_demo_rig_checklist.txt',
                'category' => 'creator_upload',
                'mime_type' => 'text/plain',
                'content' => "CHECKLIST EQUIPMENT PRODUKSI\n[x] Sony FX3 + CFexpress 160GB x4\n[x] Sony FX6 + V-Mount Battery x3\n[x] DJI RS4 Pro + LiDAR\n[x] Sennheiser MKH 416 + Zoom F6\n",
            ],
        ];

        $disk = 'public';
        foreach ($storageSpecs as $spec) {
            $path = 'creator_uploads/videographer_demo/' . $spec['stored_name'];
            Storage::disk($disk)->put($path, $spec['content']);
            $size = strlen($spec['content']);
            $checksum = hash('sha256', $spec['content']);

            StorageFile::updateOrCreate(
                [
                    'user_id' => $videographer->id,
                    'stored_name' => $spec['stored_name'],
                ],
                [
                    'original_name' => $spec['original_name'],
                    'disk' => $disk,
                    'path' => $path,
                    'category' => $spec['category'],
                    'visibility' => 'private',
                    'mime_type' => $spec['mime_type'],
                    'size' => $size,
                    'checksum' => $checksum,
                    'source_type' => 'upload',
                    'deleted_at' => null,
                ]
            );
        }

        $totalUsedBytes = (int) StorageFile::where('user_id', $videographer->id)
            ->whereNull('deleted_at')
            ->sum('size');
        $videographer->used_storage_bytes = $totalUsedBytes;
        $videographer->save();

        // 11. Notifikasi Relevan Terbaru
        $notifSamples = [
            [
                'title' => 'Pengingat Call Sheet Syuting H-2',
                'message' => 'Syuting "Syuting Video Company Profile PT Transforma Alam" dijadwalkan 2 hari lagi. Dana escrow Rp 15.000.000 sudah diamankan.',
                'type' => NotificationType::Contract,
                'is_read' => false,
                'hours_ago' => 1,
            ],
            [
                'title' => 'Paket Video Disetujui & Tayang Publik',
                'message' => 'Paket "Paket Video Company Profile 4K" telah lolos kurasi admin dan kini tampil di halaman katalog klien.',
                'type' => NotificationType::Success,
                'is_read' => false,
                'hours_ago' => 3,
            ],
            [
                'title' => 'Kolaborasi Produksi Aktif',
                'message' => 'Sarah Putri bergabung sebagai Colorist DaVinci pada proyek kolaborasi "Produksi Series Dokumenter UMKM Kuliner Nusantara".',
                'type' => NotificationType::Project,
                'is_read' => true,
                'hours_ago' => 12,
            ],
        ];

        foreach ($notifSamples as $ns) {
            Notification::firstOrCreate(
                [
                    'user_id' => $videographer->id,
                    'title' => $ns['title'],
                ],
                [
                    'message' => $ns['message'],
                    'type' => $ns['type'],
                    'data' => ['role' => 'videographer'],
                    'is_read' => $ns['is_read'],
                    'created_at' => Carbon::now()->subHours($ns['hours_ago']),
                ]
            );
        }

        $this->command?->info('VideographerDemoSeeder: Seluruh data database role Videografer berhasil dilengkapi.');
    }
}
