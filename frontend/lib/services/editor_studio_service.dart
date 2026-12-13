import 'api_service.dart';

class EditorStudioService {
  /// Fetches 100% database-backed Editor Post-Production Suite workspace.
  static Future<Map<String, dynamic>?> getWorkspace() async {
    try {
      final res = await ApiService.get('editor/studio-profile');
      if (res['status'] == true && res['data'] is Map) {
        return Map<String, dynamic>.from(res['data'] as Map);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Persists editor software suite, specialties, turnaround SLA, & output formats to DB.
  static Future<Map<String, dynamic>> updateStudioProfile({
    List<String>? software,
    List<String>? specialties,
    String? turnaroundSla,
    List<String>? outputFormats,
  }) async {
    try {
      final payload = <String, dynamic>{};
      if (software != null) payload['editor_software'] = software;
      if (specialties != null) payload['editor_specialties'] = specialties;
      if (turnaroundSla != null) {
        payload['editor_turnaround_sla'] = turnaroundSla;
      }
      if (outputFormats != null) payload['editor_output_formats'] = outputFormats;

      return await ApiService.put('editor/studio-profile', payload);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }
}
