import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'api_service.dart';
import 'dio_client.dart';
import '../models/user_model.dart';

class VerificationStatusData {
  final bool isVerified;
  final String? verificationType;
  final String? verifiedAt;
  final bool hasPending;
  final CreatorApplication? pendingApplication;
  final CreatorApplication? latestApplication;
  final bool canReuseKtp;
  final Map<String, dynamic>? reusableKtp;

  VerificationStatusData({
    required this.isVerified,
    this.verificationType,
    this.verifiedAt,
    required this.hasPending,
    this.pendingApplication,
    this.latestApplication,
    this.canReuseKtp = false,
    this.reusableKtp,
  });

  factory VerificationStatusData.fromJson(Map<String, dynamic> json) {
    return VerificationStatusData(
      isVerified: json['is_verified'] == true || json['is_verified'] == 1,
      verificationType: json['verification_type']?.toString(),
      verifiedAt: json['verified_at']?.toString(),
      hasPending: json['has_pending'] == true,
      pendingApplication: json['pending_application'] != null
          ? CreatorApplication.fromJson(json['pending_application'])
          : null,
      latestApplication: json['latest_application'] != null
          ? CreatorApplication.fromJson(json['latest_application'])
          : null,
      canReuseKtp: json['can_reuse_ktp'] == true,
      reusableKtp: json['reusable_ktp'] != null
          ? Map<String, dynamic>.from(json['reusable_ktp'])
          : null,
    );
  }
}

class VerificationService {
  /// Mendapatkan status verifikasi pengguna saat ini
  static Future<VerificationStatusData?> getStatus() async {
    try {
      final res = await ApiService.get('verification/status');
      if (res['status'] == true && res['data'] != null) {
        return VerificationStatusData.fromJson(res['data']);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Mengajukan verifikasi KTP untuk klien (tidak upgrade ke creator)
  static Future<Map<String, dynamic>> applyClientVerification({
    required String nik,
    required String fullNameKtp,
    String? birthPlace,
    String? birthDate,
    String? addressKtp,
    required String ktpPhotoBase64,
    String? selfiePhotoBase64,
  }) async {
    try {
      final response = await ApiService.post('verification/client', {
        'nik': nik,
        'full_name_ktp': fullNameKtp,
        'birth_place': birthPlace,
        'birth_date': birthDate,
        'address_ktp': addressKtp,
        'ktp_photo_url': ktpPhotoBase64,
        'selfie_photo_url': selfiePhotoBase64,
      });
      return response;
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  /// Mengambil profil publik pengguna (kreator atau klien)
  static Future<Map<String, dynamic>?> getPublicProfile(String userId) async {
    try {
      final res = await ApiService.get('users/$userId/profile');
      if (res['status'] == true && res['data'] != null) {
        return Map<String, dynamic>.from(res['data']);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Mendapatkan status verifikasi 2 langkah untuk akun perusahaan/corporate
  static Future<Map<String, dynamic>?> getCompanyVerificationStatus() async {
    try {
      final res = await ApiService.get('verification/company/status');
      if (res['status'] == true && res['data'] != null) {
        return Map<String, dynamic>.from(res['data']);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Mengajukan verifikasi legalitas perusahaan langkah 2 (NIB, NPWP, Dokumen Legalitas)
  static Future<Map<String, dynamic>> submitCompanyVerification({
    required String nibNumber,
    String? companyNpwp,
    required Uint8List legalDocBytes,
    required String legalDocFilename,
  }) async {
    try {
      final formData = FormData.fromMap({
        'nib_number': nibNumber,
        if (companyNpwp != null && companyNpwp.trim().isNotEmpty)
          'company_npwp': companyNpwp.trim(),
        'company_legal_doc': MultipartFile.fromBytes(
          legalDocBytes,
          filename: legalDocFilename,
        ),
      });
      final response = await DioClient.instance.dio.post(
        '/verification/company/submit',
        data: formData,
      );
      if (response.data is Map) {
        return Map<String, dynamic>.from(response.data as Map);
      }
      return {'status': response.statusCode == 200, 'message': 'Pengajuan terkirim.'};
    } on DioException catch (e) {
      final data = e.response?.data;
      if (data is Map && data['message'] != null) {
        return {'status': false, 'message': data['message'].toString()};
      }
      return {'status': false, 'message': e.message ?? e.toString()};
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  /// Mengajukan banding / dispute atas ulasan kontrak yang tidak adil / balasan
  static Future<Map<String, dynamic>> disputeReview({
    required String reviewId,
    required String reason,
    String? evidenceUrl,
  }) async {
    try {
      return await ApiService.post('reviews/$reviewId/dispute', {
        'reason': reason,
        if (evidenceUrl != null && evidenceUrl.trim().isNotEmpty)
          'evidence_url': evidenceUrl.trim(),
      });
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }
}
