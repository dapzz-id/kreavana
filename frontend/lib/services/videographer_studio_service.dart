import 'api_service.dart';

class VideographerStudioService {
  /// Fetches 100% database-backed Videographer Production Suite workspace
  /// (summary KPIs, upcoming shoots call sheet, 4-stage post-production pipeline,
  /// recent showreel, and camera rig/capabilities/niches/coverage areas).
  static Future<Map<String, dynamic>?> getWorkspace() async {
    try {
      final res = await ApiService.get('videographer/studio-profile');
      if (res['status'] == true && res['data'] is Map) {
        return Map<String, dynamic>.from(res['data'] as Map);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Persists videographer camera rig, capabilities/output formats, niches, & coverage areas to DB.
  static Future<Map<String, dynamic>> updateStudioProfile({
    List<String>? gear,
    List<String>? capabilities,
    List<String>? niches,
    List<String>? serviceAreas,
  }) async {
    try {
      final payload = <String, dynamic>{};
      if (gear != null) payload['video_gear'] = gear;
      if (capabilities != null) payload['video_capabilities'] = capabilities;
      if (niches != null) payload['video_niches'] = niches;
      if (serviceAreas != null) payload['video_service_areas'] = serviceAreas;

      return await ApiService.put('videographer/studio-profile', payload);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }
}
