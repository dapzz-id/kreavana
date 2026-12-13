import 'api_service.dart';

class PhotographerStudioService {
  /// Fetches real database-backed photographer workspace data
  /// (summary KPIs, upcoming shoots, post-production queue, weekend availability,
  /// recent portfolio, and gear/niches/coverage areas).
  static Future<Map<String, dynamic>?> getWorkspace() async {
    try {
      final res = await ApiService.get('photographer/studio-profile');
      if (res['status'] == true && res['data'] is Map) {
        return Map<String, dynamic>.from(res['data'] as Map);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Persists photographer equipment (gear), niches, and coverage areas to database.
  static Future<Map<String, dynamic>> updateStudioProfile({
    List<String>? gear,
    List<String>? niches,
    List<String>? serviceAreas,
  }) async {
    try {
      final payload = <String, dynamic>{};
      if (gear != null) payload['photography_gear'] = gear;
      if (niches != null) payload['photography_niches'] = niches;
      if (serviceAreas != null) payload['photography_service_areas'] = serviceAreas;

      return await ApiService.put('photographer/studio-profile', payload);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }
}
