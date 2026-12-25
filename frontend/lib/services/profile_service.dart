import '../models/user_model.dart';
import 'api_service.dart';
import '../features/auth/services/auth_service.dart';
import '../utils/app_errors.dart';
import 'user_store.dart';

class ProfileFetchResult {
  final bool success;
  final String? message;
  final UserModel? user;
  final CreatorApplication? application;
  final List<String> userSubRoles;

  const ProfileFetchResult({
    required this.success,
    this.message,
    this.user,
    this.application,
    this.userSubRoles = const [],
  });
}

class ActionCommandResult {
  final bool success;
  final String? message;
  final UserModel? user;

  const ActionCommandResult({required this.success, this.message, this.user});
}

class ProfileService {
  /// Mendapatkan detail profil dan status aplikasi creator
  static Future<ProfileFetchResult> getProfile(String userId) async {
    // Jalankan request ke granular endpoints secara bersamaan
    final results = await Future.wait([
      ApiService.get('profile/identity'),
      ApiService.get('profile/application'),
    ]);

    final identityResponse = results[0];
    final applicationResponse = results[1];

    if (identityResponse['status'] == true) {
      final userData = identityResponse['data'];
      final user = UserModel.fromJson(userData);

      // Update session lokal jika data profil user berubah
      await AuthService.saveUserData(userData);

      // Sync ke global currentUserNotifier agar seluruh UI langsung reaktif
      final activeUser = currentUserNotifier.value;
      if (activeUser == null || activeUser.id == user.id || activeUser.username == user.username) {
        currentUserNotifier.value = user;
      }

      CreatorApplication? app;
      if (applicationResponse['status'] == true &&
          applicationResponse['data'] != null) {
        app = CreatorApplication.fromJson(applicationResponse['data']);
      }

      return ProfileFetchResult(
        success: true,
        user: user,
        application: app,
        userSubRoles: List<String>.from(userData['user_subRoles'] ?? const []),
      );
    } else {
      return ProfileFetchResult(
        success: false,
        message: identityResponse['message'] ?? 'Gagal mengambil profil.',
      );
    }
  }

  /// Memperbarui informasi profil dasar
  static Future<ActionCommandResult> updateProfile({
    required String userId,
    String? name,
    String? phone,
    String? username,
    String? email,
    String? avatarUrl,
    String? selectedSubRole,
  }) async {
    final body = {
      'user_id': userId,
      'name': ?name,
      'phone': ?phone,
      'username': ?username,
      'email': ?email,
      'avatar_url': ?avatarUrl,
      'selected_sub_role': ?selectedSubRole,
    };

    final response = await ApiService.put('profile', body);

    if (response['status'] == true && response['data'] != null) {
      final userData =
          response['data'] is Map && response['data']['user'] != null
          ? response['data']['user'] as Map<String, dynamic>
          : response['data'] as Map<String, dynamic>;
      final user = UserModel.fromJson(userData);
      await AuthService.saveUserData(userData);
      final activeUser = currentUserNotifier.value;
      if (activeUser == null || activeUser.id == user.id) {
        currentUserNotifier.value = user;
      }
      return ActionCommandResult(success: true, user: user);
    } else {
      return ActionCommandResult(
        success: false,
        message: AppErrors.messageFromResult(
          response,
          fallback: 'Gagal memperbarui profil.',
        ),
      );
    }
  }

  /// Mengajukan permohonan untuk menjadi Creator (verifikasi KTP + review admin)
  static Future<ActionCommandResult> applyAsCreator({
    required String userId,
    required String subRoleCategory,
    required String skillDescription,
    String? nik,
    String? fullNameKtp,
    String? addressKtp,
    String? ktpPhotoBase64,
    String? selfiePhotoBase64,
    String? birthPlace,
    String? birthDate,
    String? portfolioLink,
    String? experience,
    bool reuseKtp = false,
    String? nibNumber,
    String? nibFileBase64,
  }) async {
    final body = {
      'user_id': userId,
      'sub_role_category': subRoleCategory,
      'skill_description': skillDescription,
      'reuse_ktp': reuseKtp,
      'nik': ?nik,
      'full_name_ktp': ?fullNameKtp,
      'address_ktp': ?addressKtp,
      'ktp_photo_url': ?ktpPhotoBase64,
      'selfie_photo_url': ?selfiePhotoBase64,
      'birth_place': ?birthPlace,
      'birth_date': ?birthDate,
      'portfolio_link': ?portfolioLink,
      'experience': ?experience,
      'nib_number': ?nibNumber,
      'nib_file_url': ?nibFileBase64,
    };

    final response = await ApiService.post('profile/apply-creator', body);

    if (response['status'] == true) {
      return const ActionCommandResult(success: true);
    } else {
      return ActionCommandResult(
        success: false,
        message: response['message'] ?? 'Gagal memproses pengajuan kreator.',
      );
    }
  }

  /// Tautkan akun pengguna ke kode institusi / corporate setelah registrasi
  static Future<Map<String, dynamic>> linkAffiliation(String code) async {
    return ApiService.post('profile/affiliation/link', {
      'institution_code': code.trim().toUpperCase(),
    });
  }

  /// Lepas tautan akun pengguna dari institusi / corporate (resign)
  static Future<Map<String, dynamic>> unlinkAffiliation() async {
    return ApiService.post('profile/affiliation/unlink', {});
  }

  /// Ambil daftar anggota terafiliasi (paginated) untuk akun corporate / institusi
  static Future<Map<String, dynamic>> getAffiliates({
    int page = 1,
    int perPage = 10,
  }) async {
    return ApiService.get(
      'institutions/affiliates?page=$page&per_page=$perPage',
    );
  }

  /// Ubah kebijakan global corporate/institusi apakah sub-akun boleh self-unlink
  static Future<Map<String, dynamic>> updateAffiliationPolicy(
    bool allowMemberUnlink,
  ) async {
    return ApiService.put('institutions/affiliation-policy', {
      'allow_member_unlink': allowMemberUnlink,
    });
  }

  /// Ubah kebijakan self-unlink khusus untuk satu sub-akun buatan organisasi
  static Future<Map<String, dynamic>> updateAffiliateMemberUnlinkPolicy(
    String memberId,
    bool? allowSelfUnlink,
  ) async {
    return ApiService.patch(
      'institutions/affiliates/${Uri.encodeComponent(memberId)}/unlink-policy',
      {'allow_self_unlink': allowSelfUnlink},
    );
  }

  /// Lepas anggota terafiliasi oleh admin corporate / institusi
  static Future<Map<String, dynamic>> removeAffiliateMember(
    String memberId,
  ) async {
    return ApiService.delete(
      'institutions/affiliates/${Uri.encodeComponent(memberId)}',
    );
  }
}
