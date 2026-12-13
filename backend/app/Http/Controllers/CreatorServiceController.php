<?php
namespace App\Http\Controllers;

use App\Models\CreatorService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Storage;

class CreatorServiceController extends Controller
{
    use \App\Traits\ApiResponse;
    private const EO_PACKAGE_CATEGORY = 'eo_event_package';
    private const CREATOR_PACKAGE_CATEGORY = 'creator_package';

    public function index(Request $request)
    {
        $query = CreatorService::query()->where('status', 'active');

        if ($request->has('creator_id')) {
            $query->where('creator_id', $request->creator_id);
        }

        $services = $query->latest()->get();

        return $this->successResponse('Daftar layanan berhasil diambil', $services->toArray());
    }

    public function show($id)
    {
        $service = CreatorService::query()
            ->where('status', 'active')
            ->find($id);

        if (!$service) {
            return $this->errorResponse('Layanan tidak ditemukan.', 404);
        }

        return $this->successResponse('Detail layanan berhasil diambil', $service->toArray());
    }

    public function store(Request $request)
    {
        $user = Auth::guard('api')->user();

        if ($user->role !== \App\Enums\RoleType::Creator) {
            return $this->errorResponse('Hanya kreator yang dapat membuat layanan.', 403);
        }

        if (
            $request->input('category') === self::EO_PACKAGE_CATEGORY &&
            $user->getRawOriginal('sub_role') !== 'event_organizer'
        ) {
            return $this->errorResponse('Kategori paket EO hanya dapat diajukan oleh Event Organizer.', 403);
        }

        $isCreatorPackage = in_array($request->input('category'), [
            self::EO_PACKAGE_CATEGORY,
            self::CREATOR_PACKAGE_CATEGORY,
        ], true);
        if ($request->input('category') === self::EO_PACKAGE_CATEGORY && !$request->filled('package_type')) {
            $request->merge(['package_type' => 'eo_paket']);
        }
        if ($isCreatorPackage && !$request->filled('package_type')) {
            return $this->errorResponse('Jenis paket wajib dipilih.', 422);
        }

        if ($isCreatorPackage && !$request->hasFile('thumbnail') && !$request->filled('thumbnail_url')) {
            return $this->errorResponse('Foto thumbnail wajib dilampirkan untuk paket layanan.', 422);
        }

        // Normalize package_specs if sent as JSON string (e.g., via multipart FormData)
        if ($request->has('package_specs') && is_string($request->input('package_specs'))) {
            $decodedSpecs = json_decode($request->input('package_specs'), true);
            if (is_array($decodedSpecs)) {
                $request->merge(['package_specs' => $decodedSpecs]);
            }
        }

        $validated = $request->validate([
            'title' => 'required|string|max:200',
            'description' => 'nullable|string',
            'category' => 'nullable|string|max:100',
            'price' => 'required|numeric|min:0',
            'duration_info' => 'nullable|string|max:100',
            'package_type' => 'nullable|string|max:100',
            'thumbnail' => 'nullable|image|mimes:jpeg,jpg,png,webp|max:5120',
            'thumbnail_url' => 'nullable|string',
            'package_specs' => 'nullable|array',
            'package_specs.duration_hours' => 'nullable|integer|min:1|max:168',
            'package_specs.edited_photos_count' => 'nullable|integer|min:0|max:5000',
            'package_specs.delivery_days' => 'nullable|integer|min:1|max:90',
            'package_specs.includes_raw' => 'nullable|boolean',
            'package_specs.includes_print_album' => 'nullable|boolean',
            'package_specs.transport_note' => 'nullable|string|max:200',
            'package_specs.guest_capacity' => 'nullable|integer|min:10|max:100000',
            'package_specs.crew_count' => 'nullable|integer|min:1|max:500',
            'package_specs.event_duration_hours' => 'nullable|integer|min:1|max:336',
            'package_specs.includes_venue' => 'nullable|boolean',
            'package_specs.includes_sound_lighting' => 'nullable|boolean',
            'package_specs.includes_mc_talent' => 'nullable|boolean',
            'package_specs.shoot_duration_hours' => 'nullable|integer|min:1|max:168',
            'package_specs.final_video_minutes' => 'nullable|integer|min:1|max:360',
            'package_specs.resolution' => 'nullable|string|in:1080p Full HD,4K UHD,4K 60fps Cinema',
            'package_specs.revisions_count' => 'nullable|integer|min:0|max:20',
            'package_specs.includes_color_grading' => 'nullable|boolean',
            'package_specs.includes_drone' => 'nullable|boolean',
            'package_specs.includes_vertical_reels' => 'nullable|boolean',
            'package_specs.includes_raw_footage' => 'nullable|boolean',
            'package_specs.wo_service_scope' => 'nullable|string|in:On-The-Day Crew,Half Planning,Full Planning & Konsep',
            'package_specs.wo_crew_count' => 'nullable|integer|min:1|max:100',
            'package_specs.includes_mua' => 'nullable|boolean',
            'package_specs.includes_decor' => 'nullable|boolean',
            'package_specs.includes_documentation' => 'nullable|boolean',
            'package_specs.includes_catering' => 'nullable|boolean',
            'package_specs.edit_media_type' => 'nullable|string|in:Video Short-Form,Video Long-Form,Foto Retouch & Color,Audio / Podcast',
            'package_specs.includes_subtitles' => 'nullable|boolean',
            'package_specs.includes_licensed_audio' => 'nullable|boolean',
            'package_specs.includes_project_file' => 'nullable|boolean',
        ]);

        if ($request->hasFile('thumbnail')) {
            $storageFile = app(\App\Services\StorageService::class)->store(
                $user,
                $request->file('thumbnail'),
                'creator_service_thumbnails',
                'public',
            );
            $validated['thumbnail_url'] = url('/api/creator-service-thumbnails/' . $storageFile->stored_name);
            unset($validated['thumbnail']);
        } elseif ($request->filled('thumbnail_url')) {
            $validated['thumbnail_url'] = $request->input('thumbnail_url');
        }

        $validated['creator_id'] = $user->id;
        $validated['status'] = $isCreatorPackage ? 'pending' : 'active';

        $service = CreatorService::create($validated);

        $message = $isCreatorPackage
            ? 'Paket berhasil diajukan dan menunggu review admin.'
            : 'Layanan berhasil dibuat';

        return $this->successResponse($message, $service->toArray(), 201);
    }

    public function mine(Request $request)
    {
        $packageType = $request->query('package_type');
        $category = $request->query('category');

        $query = CreatorService::query()
            ->where('creator_id', $request->user()->id);

        if ($packageType) {
            $query->where(function ($q) use ($packageType) {
                $q->where('package_type', $packageType)
                  ->orWhere('category', $packageType);
            });
        } elseif ($category) {
            if ($category === self::CREATOR_PACKAGE_CATEGORY) {
                $query->whereIn('category', [
                    self::CREATOR_PACKAGE_CATEGORY,
                    self::EO_PACKAGE_CATEGORY,
                ]);
            } else {
                $query->where('category', $category);
            }
        }

        $services = $query->latest()->get();

        return $this->successResponse('Daftar layanan Anda berhasil diambil', $services->toArray());
    }

    public function showThumbnail(string $filename)
    {
        $path = 'creator_service_thumbnails/' . basename($filename);
        $disk = Storage::disk('public');
        if (!$disk->exists($path)) {
            $defaultDisk = config('filesystems.default');
            $cloudDisks = array_unique(array_filter([$defaultDisk, 'minio', 's3']));
            foreach ($cloudDisks as $d) {
                if (Storage::disk($d)->exists($path)) {
                    return Storage::disk($d)->response($path, basename($filename), [
                        'Content-Type' => Storage::disk($d)->mimeType($path) ?? 'application/octet-stream',
                        'Cache-Control' => 'public, max-age=86400',
                    ]);
                }
            }
            return $this->errorResponse('Thumbnail tidak ditemukan.', 404);
        }

        return response($disk->get($path), 200, [
            'Content-Type' => $disk->mimeType($path) ?? 'application/octet-stream',
            'Cache-Control' => 'public, max-age=86400',
        ]);
    }

    public function update(Request $request, $id)
    {
        $user = Auth::guard('api')->user();
        $service = CreatorService::find($id);

        if (!$service) {
            return $this->errorResponse('Layanan tidak ditemukan.', 404);
        }

        // IDOR protection
        if ($service->creator_id !== $user->id) {
            return $this->errorResponse('Anda tidak memiliki akses untuk mengubah layanan ini.', 403);
        }

        $isCreatorPackage = in_array($service->category, [
            self::EO_PACKAGE_CATEGORY,
            self::CREATOR_PACKAGE_CATEGORY,
        ], true) || in_array($request->input('category'), [
            self::EO_PACKAGE_CATEGORY,
            self::CREATOR_PACKAGE_CATEGORY,
        ], true);
        if (
            ($service->category === self::EO_PACKAGE_CATEGORY ||
                $request->input('category') === self::EO_PACKAGE_CATEGORY) &&
            $user->getRawOriginal('sub_role') !== 'event_organizer'
        ) {
            return $this->errorResponse('Hanya Event Organizer yang dapat mengelola paket event.', 403);
        }

        if ($request->has('package_specs') && is_string($request->input('package_specs'))) {
            $decodedSpecs = json_decode($request->input('package_specs'), true);
            if (is_array($decodedSpecs)) {
                $request->merge(['package_specs' => $decodedSpecs]);
            }
        }

        $validated = $request->validate([
            'title' => 'sometimes|required|string|max:200',
            'description' => 'nullable|string',
            'category' => 'nullable|string|max:100',
            'package_type' => 'nullable|string|max:100',
            'price' => 'sometimes|required|numeric|min:0',
            'duration_info' => 'nullable|string|max:100',
            'thumbnail' => 'nullable|image|mimes:jpeg,jpg,png,webp|max:5120',
            'thumbnail_url' => 'nullable|string',
            'package_specs' => 'nullable|array',
            'package_specs.duration_hours' => 'nullable|integer|min:1|max:168',
            'package_specs.edited_photos_count' => 'nullable|integer|min:0|max:5000',
            'package_specs.delivery_days' => 'nullable|integer|min:1|max:90',
            'package_specs.includes_raw' => 'nullable|boolean',
            'package_specs.includes_print_album' => 'nullable|boolean',
            'package_specs.transport_note' => 'nullable|string|max:200',
            'package_specs.guest_capacity' => 'nullable|integer|min:10|max:100000',
            'package_specs.crew_count' => 'nullable|integer|min:1|max:500',
            'package_specs.event_duration_hours' => 'nullable|integer|min:1|max:336',
            'package_specs.includes_venue' => 'nullable|boolean',
            'package_specs.includes_sound_lighting' => 'nullable|boolean',
            'package_specs.includes_mc_talent' => 'nullable|boolean',
            'package_specs.shoot_duration_hours' => 'nullable|integer|min:1|max:168',
            'package_specs.final_video_minutes' => 'nullable|integer|min:1|max:360',
            'package_specs.resolution' => 'nullable|string|in:1080p Full HD,4K UHD,4K 60fps Cinema',
            'package_specs.revisions_count' => 'nullable|integer|min:0|max:20',
            'package_specs.includes_color_grading' => 'nullable|boolean',
            'package_specs.includes_drone' => 'nullable|boolean',
            'package_specs.includes_vertical_reels' => 'nullable|boolean',
            'package_specs.includes_raw_footage' => 'nullable|boolean',
            'package_specs.wo_service_scope' => 'nullable|string|in:On-The-Day Crew,Half Planning,Full Planning & Konsep',
            'package_specs.wo_crew_count' => 'nullable|integer|min:1|max:100',
            'package_specs.includes_mua' => 'nullable|boolean',
            'package_specs.includes_decor' => 'nullable|boolean',
            'package_specs.includes_documentation' => 'nullable|boolean',
            'package_specs.includes_catering' => 'nullable|boolean',
            'package_specs.edit_media_type' => 'nullable|string|in:Video Short-Form,Video Long-Form,Foto Retouch & Color,Audio / Podcast',
            'package_specs.includes_subtitles' => 'nullable|boolean',
            'package_specs.includes_licensed_audio' => 'nullable|boolean',
            'package_specs.includes_project_file' => 'nullable|boolean',
            ...($isCreatorPackage ? [] : ['status' => 'sometimes|required|in:active,inactive']),
        ]);

        if ($request->hasFile('thumbnail')) {
            $storageFile = app(\App\Services\StorageService::class)->store(
                $user,
                $request->file('thumbnail'),
                'creator_service_thumbnails',
                'public',
            );
            $validated['thumbnail_url'] = url('/api/creator-service-thumbnails/' . $storageFile->stored_name);
            unset($validated['thumbnail']);
        } elseif ($request->filled('thumbnail_url')) {
            $validated['thumbnail_url'] = $request->input('thumbnail_url');
        }

        if ($isCreatorPackage) {
            $validated['status'] = 'pending';
            $validated['reviewed_by'] = null;
            $validated['reviewed_at'] = null;
            $validated['review_note'] = null;
        }

        $service->update($validated);

        return $this->successResponse('Layanan berhasil diperbarui', $service->toArray());
    }

    public function destroy($id)
    {
        $user = Auth::guard('api')->user();
        $service = CreatorService::find($id);

        if (!$service) {
            return $this->errorResponse('Layanan tidak ditemukan.', 404);
        }

        // IDOR protection
        if ($service->creator_id !== $user->id) {
            return $this->errorResponse('Anda tidak memiliki akses untuk menghapus layanan ini.', 403);
        }

        // Soft delete / change status instead of actual delete if there are job contracts
        if ($service->jobContracts()->exists()) {
            $service->update(['status' => 'inactive']);
            return $this->successResponse('Layanan dinonaktifkan karena sudah memiliki kontrak.', $service->toArray());
        }

        $service->delete();

        return $this->successResponse('Layanan berhasil dihapus', []);
    }
}
