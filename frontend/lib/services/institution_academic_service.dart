import 'api_service.dart';

class InstitutionAcademicService {
  /// Fetches 100% database-backed multi-tenant Institution Portal workspace.
  static Future<Map<String, dynamic>?> getWorkspace() async {
    try {
      final res = await ApiService.get('institution/academic-profile');
      if (res['status'] == true && res['data'] is Map) {
        return Map<String, dynamic>.from(res['data'] as Map);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Persists institution level, majors, partnership focus, and region to DB (Admin only).
  static Future<Map<String, dynamic>> updateAcademicProfile({
    String? level,
    List<String>? majors,
    List<String>? partnershipFocus,
    String? region,
  }) async {
    try {
      final payload = <String, dynamic>{};
      if (level != null) payload['institution_level'] = level;
      if (majors != null) payload['institution_majors'] = majors;
      if (partnershipFocus != null) {
        payload['institution_partnership_focus'] = partnershipFocus;
      }
      if (region != null) payload['institution_region'] = region;

      return await ApiService.put('institution/academic-profile', payload);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }
}
