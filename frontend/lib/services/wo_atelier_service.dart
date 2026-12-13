import 'api_service.dart';

class WoAtelierService {
  /// Fetches 100% database-backed Wedding Organizer Atelier Command Center workspace.
  static Future<Map<String, dynamic>?> getWorkspace() async {
    try {
      final res = await ApiService.get('wo/atelier-profile');
      if (res['status'] == true && res['data'] is Map) {
        return Map<String, dynamic>.from(res['data'] as Map);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Persists Wedding Organizer styles, guest capacity scale, service types, & coverage areas to DB.
  static Future<Map<String, dynamic>> updateAtelierProfile({
    List<String>? styles,
    String? guestScale,
    List<String>? serviceTypes,
    List<String>? serviceAreas,
  }) async {
    try {
      final payload = <String, dynamic>{};
      if (styles != null) payload['wo_styles'] = styles;
      if (guestScale != null) payload['wo_guest_scale'] = guestScale;
      if (serviceTypes != null) payload['wo_service_types'] = serviceTypes;
      if (serviceAreas != null) payload['wo_service_areas'] = serviceAreas;

      return await ApiService.put('wo/atelier-profile', payload);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }
}
