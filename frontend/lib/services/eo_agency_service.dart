import 'api_service.dart';

class EoAgencyService {
  /// Fetches real database-backed Event Organizer Command Center workspace
  /// (countdowns, crew readiness, pending proposals, escrow breakdown, agency profile).
  static Future<Map<String, dynamic>?> getWorkspace() async {
    try {
      final res = await ApiService.get('eo/agency-profile');
      if (res['status'] == true && res['data'] is Map) {
        return Map<String, dynamic>.from(res['data'] as Map);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Persists EO event specializations, audience scale, and operational areas.
  static Future<Map<String, dynamic>> updateAgencyProfile({
    List<String>? eventTypes,
    String? audienceScale,
    List<String>? serviceAreas,
  }) async {
    try {
      final payload = <String, dynamic>{};
      if (eventTypes != null) payload['eo_event_types'] = eventTypes;
      if (audienceScale != null) payload['eo_audience_scale'] = audienceScale;
      if (serviceAreas != null) payload['eo_service_areas'] = serviceAreas;

      return await ApiService.put('eo/agency-profile', payload);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }
}
