import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../features/auth/screens/login_screen.dart';
import '../features/auth/screens/mfa_challenge_screen.dart';
import '../features/auth/screens/register_screen.dart';
import '../features/auth/screens/email_verification_screen.dart';
import '../features/auth/services/auth_service.dart';
import '../screens/main_navigation.dart';
import '../models/user_model.dart';
import '../screens/public_profile_screen.dart';
import '../screens/profile_screen.dart';
import '../screens/affiliation_management_screen.dart';
import '../screens/security_settings_screen.dart';
import '../screens/institution_workspace_screen.dart';
import '../screens/tim_hak_akses_screen.dart';
import '../screens/corporate_lowongan_screen.dart';
import '../screens/corporate_vacancy_detail_screen.dart';
import '../screens/program_magang_screen.dart';
import '../screens/program_magang_detail_screen.dart';
import '../screens/buat_kebutuhan_screen.dart';
import '../screens/not_found_screen.dart';
import '../screens/detail_kebutuhan_screen.dart';
import '../screens/marketplace_detail_screen.dart';
import '../screens/jual_karya_screen.dart';
import '../screens/direct_message_screen.dart';
import '../screens/global_search_screen.dart';
import '../screens/creator_service_screen.dart';
import '../screens/laporan_screen.dart';
import '../screens/grafik_screen.dart';
import '../features/dashboard/screens/community_dashboard_screen.dart';
import '../screens/topup_screen.dart';
import '../screens/withdraw_screen.dart';
import '../screens/transfer_screen.dart';
import '../screens/wallet_history_screen.dart';
import '../screens/kyc_verification_screen.dart';
import '../screens/client_verification_page.dart';
import '../screens/creator_application_page.dart';
import '../screens/addresses_screen.dart';
import '../screens/payment_methods_screen.dart';
import '../screens/storage_management_screen.dart';
import '../screens/help_screen.dart';
import '../screens/privacy_policy_screen.dart';
import '../screens/creator_calendar_screen.dart';
import '../services/opportunity_service.dart';
import '../models/opportunity_model.dart';
import '../models/marketplace_item.dart';
import 'user_store.dart';
import 'multi_account_service.dart';
import 'system_settings_service.dart';
import 'auth_session_state.dart';
// navigatorKey didefinisikan di main.dart dan di-share ke GoRouter
import 'navigator_key.dart';

/// Semua path URL aplikasi Kreavana.
///
/// Di Web, URL di browser akan berubah sesuai tab/halaman yang aktif.
/// Di Mobile, routing ini tetap bekerja tapi URL tidak terlihat oleh user.
class AppRoutes {
  static const landing = '/';
  static const login = '/login';
  static const addAccount = '/login?addAccount=true';
  static const register = '/register';
  static const beranda = '/beranda';
  static const explore = '/explore';
  static const proyek = '/proyek';
  static const portfolio = '/portfolio';
  static const marketplaceKarya = '/marketplace-karya';
  static const agenda = '/agenda';
  static const kolaborasi = '/kolaborasi';
  static const reputasi = '/reputasi';
  static const wallet = '/wallet';
  static const pengaturan = '/pengaturan';
  static const profil = '/profil';
  static const notifikasi = '/notifikasi';
  static const pesan = '/pesan';
  static const adminDashboard = '/dashboard';
  static const adminVerification = '/verifikasi';
  static const adminResolution = '/resolusi';
  static const adminSystemSettings = '/admin-settings';
  static const adminReferrals = '/admin-referrals';
  static const verifyEmail = '/verify-email';
  static const verifyMfa = '/login/mfa';
  static const peluangProyek = '/peluang-proyek';
  static const kapasitasJadwal = '/kapasitas-jadwal';
  static const aiAssistant = '/ai';

  // Institusi Pendidikan / Sekolah / Kampus
  static const profilAkun = '/profil-akun';
  static const profilInstitusi = '/profil-institusi';
  static const afiliasiOrganisasi = '/afiliasi-organisasi';
  static const publicProfile = '/profil/:id';
  static const programMagang = '/program-magang';
  static const programMagangDetail = '/program-magang/:id';
  static const timHakAkses = '/tim-hak-akses';
  static const timHakAksesCreate = '/tim-hak-akses/create';
  static const timHakAksesEdit = '/tim-hak-akses/:id/edit';
  static const dokumenInstitusi = '/dokumen-institusi';
  static const pengumumanInstitusi = '/pengumuman-institusi';
  static const monitoringEvaluasi = '/monitoring-evaluasi';
  static const laporanKegiatan = '/laporan-kegiatan';
  static const karyaSiswa = '/karya-siswa';
  static const mitraIndustri = '/mitra-industri';
  static const realisasiAnggaran = '/realisasi-anggaran';

  // Corporate / Perusahaan
  static const lowonganCorporate = '/lowongan-corporate';
  static const lowonganCorporateCreate = '/lowongan-corporate/create';
  static const lowonganCorporateDetail = '/lowongan-corporate/:id';
  static const detailLowonganCorporate = '/lowongan-corporate/detail';
  static const pengadaanVendor = '/pengadaan-vendor';

  // Halaman 404 & Akses Dibatasi
  static const notFound = '/404';

  // Kebutuhan Proyek & Sub-Halaman (Laravel-style RESTful routes)
  static const buatKebutuhan = '/buat-kebutuhan';
  static const proyekCreate = '/proyek/create';
  static const detailProyek = '/proyek/:id';
  static const editProyek = '/proyek/:id/edit';

  // Marketplace & Jual Karya (Laravel-style RESTful routes)
  static const marketplaceCreate = '/marketplace-karya/create';
  static const detailMarketplace = '/marketplace-karya/:id';
  static const jualKarya = '/jual-karya';

  // Pesan / Chat, Pencarian, Komunitas, & Layanan Kreator
  static const pesanDetail = '/pesan/:id';
  static const pencarian = '/pencarian';
  static const komunitas = '/komunitas';
  static const komunitasService = '/komunitas/:serviceKey';
  static const layananKreator = '/layanan-kreator/:serviceKey';
  static const laporanTransaksi = '/laporan-transaksi';

  // Helper pembentuk URL dinamis (konsisten di Web & Mobile)
  static String proyekDetailPath(String id) => '/proyek/$id';
  static String proyekEditPath(String id) => '/proyek/$id/edit';
  static String marketplaceDetailPath(String id) => '/marketplace-karya/$id';
  static String programMagangDetailPath(String id) => '/program-magang/$id';
  static String lowonganCorporateDetailPath(String id) => '/lowongan-corporate/$id';
  static String timHakAksesEditPath(String id) => '/tim-hak-akses/$id/edit';
  static String workspaceCreatePath(String baseRoute) => '$baseRoute/create';
  static String workspaceEditPath(String baseRoute, String id) => '$baseRoute/$id/edit';
  static String pesanChatPath(String chatId) => '/pesan/$chatId';
  static String pesanUserPath(String userId) => '/pesan?user=$userId';
  static String publicProfilePath(String userId) => '/profil/$userId';
  static String komunitasServicePath(String serviceKey) => '/komunitas/$serviceKey';
  static String layananKreatorPath(String serviceKey) => '/layanan-kreator/$serviceKey';

  // Dompet / Wallet Sub-Halaman
  static const walletTopup = '/wallet/topup';
  static const walletWithdraw = '/wallet/withdraw';
  static const walletTransfer = '/wallet/transfer';
  static const walletHistory = '/wallet/riwayat';

  // Verifikasi & Pengajuan Kreator
  static const verifikasiKyc = '/verifikasi-identitas';
  static const verifikasiKlien = '/verifikasi-klien';
  static const daftarKreator = '/daftar-kreator';

  // Pengaturan & Bantuan
  static const pengaturanKeamanan = '/pengaturan/keamanan';
  static const pengaturanAlamat = '/pengaturan/alamat';
  static const pengaturanPembayaran = '/pengaturan/metode-pembayaran';
  static const pengaturanPenyimpanan = '/pengaturan/penyimpanan';
  static const bantuan = '/bantuan';
  static const kebijakanPrivasi = '/kebijakan-privasi';

  // Agenda & Kalender
  static const creatorCalendar = '/agenda/kalender';

  // Analitik & Grafik
  static const grafik = '/grafik';

  /// Index → URL mapping untuk pengguna reguler / kreator / klien
  static const Map<int, String> indexRouteMap = {
    0: AppRoutes.beranda,
    1: AppRoutes.explore,
    2: AppRoutes.proyek,
    3: AppRoutes.marketplaceKarya,
    4: AppRoutes.agenda,
    5: AppRoutes.kolaborasi,
    6: AppRoutes.reputasi,
    7: AppRoutes.wallet,
    8: AppRoutes.pengaturan,
    9: AppRoutes.profil,
    10: AppRoutes.notifikasi,
    11: AppRoutes.pesan,
    12: AppRoutes.peluangProyek,
    13: AppRoutes.kapasitasJadwal,
    14: AppRoutes.aiAssistant,
  };

  /// Index → URL mapping untuk akun administrator
  static const Map<int, String> adminIndexRouteMap = {
    0: AppRoutes.adminDashboard,
    1: AppRoutes.adminVerification,
    2: AppRoutes.adminResolution,
    3: AppRoutes.adminSystemSettings,
    4: AppRoutes.notifikasi,
    5: AppRoutes.profil,
    6: AppRoutes.adminReferrals,
  };

  /// Dapatkan path URL route dari index MainNavigation
  static String getRouteForIndex(int index, {bool isAdmin = false}) {
    if (isAdmin) {
      return adminIndexRouteMap[index] ?? AppRoutes.adminDashboard;
    }
    return indexRouteMap[index] ?? AppRoutes.beranda;
  }
}

const _routeIndexMap = {
  AppRoutes.beranda: 0,
  AppRoutes.explore: 1,
  AppRoutes.proyek: 2,
  AppRoutes.marketplaceKarya: 3,
  AppRoutes.agenda: 4,
  AppRoutes.kolaborasi: 5,
  AppRoutes.reputasi: 6,
  AppRoutes.wallet: 7,
  AppRoutes.pengaturan: 8,
  AppRoutes.profil: 9,
  AppRoutes.notifikasi: 10,
  AppRoutes.pesan: 11,
  AppRoutes.peluangProyek: 12,
  AppRoutes.kapasitasJadwal: 13,
  AppRoutes.aiAssistant: 14,
};

const _adminRouteIndexMap = {
  AppRoutes.adminDashboard: 0,
  AppRoutes.adminVerification: 1,
  AppRoutes.adminResolution: 2,
  AppRoutes.adminSystemSettings: 3,
  AppRoutes.notifikasi: 4,
  AppRoutes.profil: 5,
  AppRoutes.adminReferrals: 6,
};

/// Route-route yang dapat diakses oleh publik/tamu tanpa login.
const _publicRoutes = [
  AppRoutes.landing,
  AppRoutes.login,
  AppRoutes.verifyMfa,
  AppRoutes.register,
  AppRoutes.verifyEmail,
  AppRoutes.beranda,
  AppRoutes.explore,
  AppRoutes.peluangProyek,
  AppRoutes.marketplaceKarya,
  AppRoutes.aiAssistant,
  AppRoutes.notFound,
  AppRoutes.bantuan,
  AppRoutes.kebijakanPrivasi,
];

/// Prefix matcher untuk OWASP A01 Broken Access Control:
/// memastikan sub-route (/create, /:id, /:id/edit) mewarisi guard RBAC induknya.
bool _matchesRoute(String currentPath, String basePath) {
  return currentPath == basePath || currentPath.startsWith('$basePath/');
}

/// Resource workspace institusi/organisasi yang mendukung CRUD RESTful (/create & /:id/edit).
const Map<String, String> _workspaceRouteResourceMap = {
  AppRoutes.dokumenInstitusi: 'documents',
  AppRoutes.pengumumanInstitusi: 'announcements',
  AppRoutes.monitoringEvaluasi: 'monitoring',
  AppRoutes.laporanKegiatan: 'reports',
  AppRoutes.karyaSiswa: 'showcases',
  AppRoutes.mitraIndustri: 'partners',
  AppRoutes.pengadaanVendor: 'tenders',
  AppRoutes.realisasiAnggaran: 'budgets',
};

/// GoRouter instance global aplikasi.
final GoRouter appRouter = GoRouter(
  navigatorKey: navigatorKey,
  initialLocation: AppRoutes.beranda,
  debugLogDiagnostics: kDebugMode,
  refreshListenable: Listenable.merge([
    currentUserNotifier,
    authSignedOutNotifier,
    SystemSettingsService.moduleStatuses,
  ]),
  errorBuilder: (context, state) {
    final user = currentUserNotifier.value ?? UserModel.guest();
    return NotFoundScreen(
      user: user,
      path: state.uri.toString(),
    );
  },
  redirect: (context, state) {
    final user = currentUserNotifier.value;
    final isSignedOut = authSignedOutNotifier.value;
    final currentPath = state.matchedLocation;
    final isPublic = _publicRoutes.contains(currentPath);
    final isAdmin = user != null && user.isAdmin;

    // Halaman 404 selalu diizinkan tampil apa adanya
    if (currentPath == AppRoutes.notFound) return null;

    // Belum login & mencoba akses halaman terlindungi via URL bar → redirect ke /login
    if ((user == null || isSignedOut || user.isGuest) && !isPublic) {
      return AppRoutes.login;
    }

    // Sudah login & membuka halaman login/register/mfa → arahkan ke beranda
    // KECUALI sedang dalam mode Tambah Akun (multi-account) dan slot < 2.
    final isAddAccountFlow =
        (currentPath == AppRoutes.login &&
            state.uri.queryParameters['addAccount'] == 'true') ||
        (currentPath == AppRoutes.verifyMfa &&
            state.extra is Map &&
            (state.extra as Map)['isAddAccount'] == true);

    if (user != null &&
        !isSignedOut &&
        !user.isGuest &&
        (currentPath == AppRoutes.login ||
            currentPath == AppRoutes.register ||
            currentPath == AppRoutes.verifyMfa)) {
      if (isAddAccountFlow && MultiAccountService.instance.canAddAccount) {
        return null;
      }
      return user.isAdmin ? AppRoutes.adminDashboard : AppRoutes.beranda;
    }

    // Legacy URL aliases / redirect
    if (currentPath == '/profil-sekolah') return AppRoutes.profilInstitusi;
    if (currentPath == '/lowongan-magang' || currentPath == '/lowongan') {
      return AppRoutes.lowonganCorporate;
    }
    if (currentPath == '/dokumen') return AppRoutes.dokumenInstitusi;
    if (currentPath == '/laporan') return AppRoutes.laporanKegiatan;
    if (currentPath == '/mitra-komunitas' || currentPath == '/mitra') {
      return AppRoutes.mitraIndustri;
    }
    if (currentPath == '/tender-kolaborasi' || currentPath == '/tenders') {
      return AppRoutes.pengadaanVendor;
    }
    if (currentPath == '/pengumuman' || currentPath == '/pengumuman-publik') {
      return AppRoutes.pengumumanInstitusi;
    }

    // Proteksi module jika dinonaktifkan oleh administrator (termasuk semua sub-route CRUD!)
    if (!isAdmin) {
      if ((_matchesRoute(currentPath, AppRoutes.marketplaceKarya) ||
              currentPath == AppRoutes.jualKarya) &&
          !SystemSettingsService.isMarketplaceEnabled) {
        return AppRoutes.beranda;
      }
      if (_matchesRoute(currentPath, AppRoutes.aiAssistant) &&
          !SystemSettingsService.isAiEnabled) {
        return AppRoutes.beranda;
      }
      final canCollaborate = user != null &&
          ((!user.isClient && (user.role == 'creator' || user.isCreator)) ||
              user.isInstitution);
      if (_matchesRoute(currentPath, AppRoutes.kolaborasi) &&
          (!SystemSettingsService.isCollaborationEnabled || !canCollaborate)) {
        return AppRoutes.beranda;
      }
      if (_matchesRoute(currentPath, AppRoutes.wallet) &&
          !SystemSettingsService.isWalletEnabled) {
        return AppRoutes.beranda;
      }
    }

    // ── RBAC & Route Permission Guards (Prefix-Aware / OWASP A01) ───────
    // 1. Rute Khusus Administrator
    const adminOnlyRoutes = [
      AppRoutes.adminDashboard,
      AppRoutes.adminVerification,
      AppRoutes.adminResolution,
      AppRoutes.adminSystemSettings,
      AppRoutes.adminReferrals,
    ];
    if (!isAdmin && adminOnlyRoutes.any((r) => _matchesRoute(currentPath, r))) {
      return AppRoutes.beranda;
    }

    // 2. Rute Khusus Institusi Pendidikan / Sekolah
    if (!isAdmin) {
      final isInst = user != null && user.isInstitution;
      if ((_matchesRoute(currentPath, AppRoutes.profilInstitusi) ||
              _matchesRoute(currentPath, AppRoutes.karyaSiswa)) &&
          !isInst) {
        return _matchesRoute(currentPath, AppRoutes.profilInstitusi)
            ? AppRoutes.profil
            : AppRoutes.beranda;
      }

      // Pengadaan & Vendor DILARANG untuk Institusi (khusus Corporate / Pemerintah)
      if (_matchesRoute(currentPath, AppRoutes.pengadaanVendor) && isInst) {
        return AppRoutes.beranda;
      }

      // Proteksi RBAC Karyawan / Staf Institusi (berlaku untuk list, /create, /:id, /:id/edit):
      if (isInst && user.isInstitutionStaff) {
        if (_matchesRoute(currentPath, AppRoutes.timHakAkses) ||
            _matchesRoute(currentPath, AppRoutes.profilInstitusi)) {
          return AppRoutes.notFound;
        }

        final staffPermRouteMap = <String, String>{
          AppRoutes.programMagang: 'program_magang',
          AppRoutes.agenda: 'kegiatan_event',
          AppRoutes.mitraIndustri: 'mitra_industri',
          AppRoutes.karyaSiswa: 'karya_siswa',
          AppRoutes.laporanKegiatan: 'laporan_kegiatan',
          AppRoutes.monitoringEvaluasi: 'monitoring_evaluasi',
          AppRoutes.dokumenInstitusi: 'dokumen_institusi',
          AppRoutes.pengumumanInstitusi: 'pengumuman_institusi',
        };

        for (final entry in staffPermRouteMap.entries) {
          if (_matchesRoute(currentPath, entry.key) &&
              !user.hasInstitutionPermission(entry.value)) {
            return AppRoutes.notFound;
          }
        }
      }
    }

    // 3. Rute Khusus Corporate / Perusahaan & Pemerintah
    if (!isAdmin) {
      final isCorp = user != null && user.isCorporate;
      final isGov = user != null && user.isGovernment;
      if (_matchesRoute(currentPath, AppRoutes.lowonganCorporate) && !isCorp) {
        return AppRoutes.beranda;
      }
      if (_matchesRoute(currentPath, AppRoutes.pengadaanVendor) &&
          !(isCorp || isGov)) {
        return AppRoutes.beranda;
      }
    }

    // 4. Rute Khusus Organisasi Resmi (Institusi, Corporate, Government, Admin)
    const orgRoutes = [
      AppRoutes.programMagang,
      AppRoutes.timHakAkses,
      AppRoutes.dokumenInstitusi,
      AppRoutes.pengumumanInstitusi,
      AppRoutes.monitoringEvaluasi,
      AppRoutes.laporanKegiatan,
      AppRoutes.mitraIndustri,
      AppRoutes.realisasiAnggaran,
    ];
    if (!isAdmin && orgRoutes.any((r) => _matchesRoute(currentPath, r))) {
      final isOrg = user != null &&
          (user.isInstitution || user.isCorporate || user.isGovernment);
      if (!isOrg) {
        return AppRoutes.beranda;
      }
    }

    // 5. Rute Peluang Proyek khusus kreator pelamar (tidak untuk institusi/corporate)
    if (!isAdmin && user != null && !user.isGuest) {
      if (_matchesRoute(currentPath, AppRoutes.peluangProyek)) {
        if (user.isInstitution || user.isCorporate) {
          return AppRoutes.notFound;
        }
      }
      if (_matchesRoute(currentPath, AppRoutes.explore) && user.isCorporate) {
        return AppRoutes.notFound;
      }
    }

    return null; // Tidak ada redirect
  },
  routes: [
    // ── Public Landing / Beranda ─────────────────────────────────────────
    GoRoute(
      path: AppRoutes.landing,
      name: 'landing',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        return MainNavigation(initialUser: user, initialIndex: 0);
      },
    ),

    // ── Auth routes ─────────────────────────────────────────────────────
    GoRoute(
      path: AppRoutes.login,
      name: 'login',
      builder: (context, state) => LoginScreen(
        isAddAccount: state.uri.queryParameters['addAccount'] == 'true',
      ),
    ),
    GoRoute(
      path: AppRoutes.verifyMfa,
      name: 'verify-mfa',
      redirect: (context, state) {
        final extra = state.extra;
        if (extra is! Map ||
            extra['mfaToken'] == null ||
            extra['mfaToken'].toString().isEmpty) {
          return AppRoutes.login;
        }
        return null;
      },
      builder: (context, state) {
        final extra = state.extra as Map;
        return MfaChallengeScreen(
          mfaToken: extra['mfaToken'].toString(),
          maskedEmail: extra['maskedEmail']?.toString() ?? '',
          expiresInSeconds:
              int.tryParse('${extra['expiresIn'] ?? 300}') ?? 300,
          isAddAccount: extra['isAddAccount'] == true,
        );
      },
    ),
    GoRoute(
      path: AppRoutes.register,
      name: 'register',
      builder: (context, state) => const RegisterScreen(),
    ),
    GoRoute(
      path: AppRoutes.verifyEmail,
      name: 'verify-email',
      redirect: (context, state) {
        final extra = state.extra;
        if (extra == null) return AppRoutes.login;
        if (extra is String && extra.isEmpty) return AppRoutes.login;
        if (extra is Map &&
            (extra['email'] == null || (extra['email'] as String).isEmpty)) {
          return AppRoutes.login;
        }
        if (extra is! String && extra is! Map) return AppRoutes.login;
        return null;
      },
      builder: (context, state) {
        final extra = state.extra;
        if (extra is Map) {
          return EmailVerificationScreen(
            email: extra['email'] as String,
            autoResend: extra['autoResend'] == true,
          );
        }
        return EmailVerificationScreen(email: extra as String);
      },
    ),

    // ── Main routes (mendukung user terautentikasi dan guest browsing) ───
    ...{..._routeIndexMap.keys, ..._adminRouteIndexMap.keys}
        .where((path) => path != AppRoutes.profil && path != AppRoutes.pesan)
        .map(
          (path) => GoRoute(
            path: path,
            builder: (context, state) {
              final user = currentUserNotifier.value ?? UserModel.guest();
              final initialIndex = user.isAdmin
                  ? (_adminRouteIndexMap[path] ?? 0)
                  : (_routeIndexMap[path] ?? 0);
              return MainNavigation(initialUser: user, initialIndex: initialIndex);
            },
          ),
        ),

    // ── Pesan / Direct Message (List + ?user=:id + /pesan/:id) ──────────
    GoRoute(
      path: AppRoutes.pesan,
      name: 'pesan',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        final targetUserId = state.uri.queryParameters['user'];
        if (targetUserId != null && targetUserId.isNotEmpty) {
          return DirectMessageScreen(
            currentUser: user,
            targetUserId: targetUserId,
          );
        }
        return MainNavigation(
          initialUser: user,
          initialIndex: _routeIndexMap[AppRoutes.pesan] ?? 11,
        );
      },
    ),
    GoRoute(
      path: AppRoutes.pesanDetail,
      name: 'pesan-detail',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        final chatId = state.pathParameters['id'] ?? '';
        final extra = state.extra is Map<String, dynamic>
            ? state.extra as Map<String, dynamic>
            : null;
        return DirectMessageScreen(
          currentUser: user,
          chatId: chatId,
          initialChat: extra?['initialChat'] as Map<String, dynamic>?,
          targetUserId: extra?['targetUserId']?.toString() ??
              state.uri.queryParameters['user'],
        );
      },
    ),

    // ── Route Profil & Profil Publik (/profil, /profil?id=, /profil/:id) ─
    GoRoute(
      path: AppRoutes.profil,
      builder: (context, state) {
        final targetId = state.uri.queryParameters['id'];
        final user = currentUserNotifier.value ?? UserModel.guest();
        if (targetId != null &&
            targetId.isNotEmpty &&
            (user.isGuest || targetId != user.id)) {
          return PublicProfileScreen(
            userId: targetId,
            currentUser: user,
          );
        }
        final initialIndex = user.isAdmin
            ? (_adminRouteIndexMap[AppRoutes.profil] ?? 0)
            : (_routeIndexMap[AppRoutes.profil] ?? 0);
        return MainNavigation(initialUser: user, initialIndex: initialIndex);
      },
    ),
    GoRoute(
      path: AppRoutes.publicProfile,
      name: 'public-profile',
      builder: (context, state) {
        final targetId = state.pathParameters['id'] ?? '';
        final user = currentUserNotifier.value ?? UserModel.guest();
        return PublicProfileScreen(
          userId: targetId,
          currentUser: user,
        );
      },
    ),

    // ── Dedicated Standalone Pages with RBAC ─────────────────────────────
    GoRoute(
      path: AppRoutes.afiliasiOrganisasi,
      name: 'afiliasi-organisasi',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        return AffiliationManagementScreen(
          user: user,
          onUserUpdated: (u) => currentUserNotifier.value = u,
        );
      },
    ),
    GoRoute(
      path: AppRoutes.profilAkun,
      name: 'profil-akun',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        return ProfileScreen(
          user: user,
          onUserUpdated: (u) => currentUserNotifier.value = u,
          onLogout: () async {
            final res = await AuthService.logout();
            if (res.switchedToAnotherAccount && res.activeUser != null) {
              appRouter.go(
                res.activeUser!.isAdmin
                    ? AppRoutes.adminDashboard
                    : AppRoutes.beranda,
              );
            } else {
              appRouter.go(AppRoutes.login);
            }
          },
          showSidebar: true,
          isAccountProfileOnly: true,
        );
      },
    ),
    GoRoute(
      path: AppRoutes.profilInstitusi,
      name: 'profil-institusi',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        return ProfileScreen(
          user: user,
          onUserUpdated: (u) => currentUserNotifier.value = u,
          onLogout: () async {
            final res = await AuthService.logout();
            if (res.switchedToAnotherAccount && res.activeUser != null) {
              appRouter.go(
                res.activeUser!.isAdmin
                    ? AppRoutes.adminDashboard
                    : AppRoutes.beranda,
              );
            } else {
              appRouter.go(AppRoutes.login);
            }
          },
          showSidebar: true,
          isInstitutionProfileOnly: true,
        );
      },
    ),
    GoRoute(
      path: AppRoutes.timHakAkses,
      name: 'tim-hak-akses',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        return TimHakAksesScreen(user: user);
      },
    ),
    GoRoute(
      path: AppRoutes.timHakAksesCreate,
      name: 'tim-hak-akses-create',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        return TimHakAksesScreen(user: user, initialAction: 'create');
      },
    ),
    GoRoute(
      path: AppRoutes.timHakAksesEdit,
      name: 'tim-hak-akses-edit',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        final memberId = state.pathParameters['id'] ?? '';
        return TimHakAksesScreen(
          user: user,
          initialAction: 'edit',
          initialItemId: memberId,
        );
      },
    ),
    // ── 8 Modul Workspace Organisasi dengan Route RESTful (/list, /create, /:id/edit) ─
    for (final entry in _workspaceRouteResourceMap.entries) ...[
      GoRoute(
        path: entry.key,
        name: entry.key.substring(1),
        builder: (context, state) {
          final user = currentUserNotifier.value ?? UserModel.guest();
          return InstitutionWorkspaceScreen(
            user: user,
            resourceType: entry.value,
            onUserUpdated: (u) => currentUserNotifier.value = u,
          );
        },
      ),
      GoRoute(
        path: '${entry.key}/create',
        name: '${entry.key.substring(1)}-create',
        builder: (context, state) {
          final user = currentUserNotifier.value ?? UserModel.guest();
          return InstitutionWorkspaceScreen(
            user: user,
            resourceType: entry.value,
            initialAction: 'create',
            onUserUpdated: (u) => currentUserNotifier.value = u,
          );
        },
      ),
      GoRoute(
        path: '${entry.key}/:id/edit',
        name: '${entry.key.substring(1)}-edit',
        builder: (context, state) {
          final user = currentUserNotifier.value ?? UserModel.guest();
          final itemId = state.pathParameters['id'] ?? '';
          return InstitutionWorkspaceScreen(
            user: user,
            resourceType: entry.value,
            initialAction: 'edit',
            initialItemId: itemId,
            onUserUpdated: (u) => currentUserNotifier.value = u,
          );
        },
      ),
    ],
    // ── Program & Magang (List & Detail /:id) ───────────────────────────
    GoRoute(
      path: AppRoutes.programMagang,
      name: 'program-magang',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        return ProgramMagangScreen(
          user: user,
          onUserUpdated: (u) => currentUserNotifier.value = u,
        );
      },
    ),
    GoRoute(
      path: AppRoutes.programMagangDetail,
      name: 'program-magang-detail',
      builder: (context, state) {
        final id = state.pathParameters['id'] ?? '';
        final user = currentUserNotifier.value ?? UserModel.guest();
        final extraMap = state.extra is Map<String, dynamic>
            ? state.extra as Map<String, dynamic>
            : null;
        final extraOpp = extraMap?['opportunity'] is OpportunityModel
            ? extraMap!['opportunity'] as OpportunityModel
            : (state.extra is OpportunityModel ? state.extra as OpportunityModel : null);
        final isApplied = extraMap?['isApplied'] == true;

        if (extraOpp != null) {
          return ProgramMagangDetailScreen(
            opportunity: extraOpp,
            user: user,
            onUserUpdated: (u) => currentUserNotifier.value = u,
            isAppliedPartnership: isApplied,
          );
        }

        return FutureBuilder<OpportunityModel?>(
          future: OpportunityService.getOpportunityById(id),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
            if (snapshot.hasData && snapshot.data != null) {
              return ProgramMagangDetailScreen(
                opportunity: snapshot.data!,
                user: user,
                onUserUpdated: (u) => currentUserNotifier.value = u,
                isAppliedPartnership: snapshot.data!.hasApplied,
              );
            }
            return NotFoundScreen(
              title: 'Program Tidak Ditemukan',
              message: 'Program magang dengan ID "$id" tidak ditemukan atau sudah ditutup.',
              user: user,
              path: state.uri.toString(),
            );
          },
        );
      },
    ),
    // ── Lowongan Corporate (List, /create, /detail legacy, /:id) ────────
    GoRoute(
      path: AppRoutes.lowonganCorporate,
      name: 'lowongan-corporate',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        return CorporateLowonganScreen(
          user: user,
          onUserUpdated: (u) => currentUserNotifier.value = u,
        );
      },
    ),
    GoRoute(
      path: AppRoutes.lowonganCorporateCreate,
      name: 'lowongan-corporate-create',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        return CorporateLowonganScreen(
          user: user,
          initialAction: 'create',
          onUserUpdated: (u) => currentUserNotifier.value = u,
        );
      },
    ),
    GoRoute(
      path: AppRoutes.detailLowonganCorporate,
      name: 'detail-lowongan-corporate',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        final item = state.extra as CorporateVacancyItem?;
        final vacancyId = state.uri.queryParameters['id'];
        return CorporateVacancyDetailScreen(
          item: item,
          vacancyId: vacancyId,
          user: user,
          onUserUpdated: (u) => currentUserNotifier.value = u,
        );
      },
    ),
    GoRoute(
      path: AppRoutes.lowonganCorporateDetail,
      name: 'lowongan-corporate-detail',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        final item = state.extra is CorporateVacancyItem
            ? state.extra as CorporateVacancyItem
            : null;
        final vacancyId = state.pathParameters['id'] ?? '';
        return CorporateVacancyDetailScreen(
          item: item,
          vacancyId: vacancyId,
          user: user,
          onUserUpdated: (u) => currentUserNotifier.value = u,
        );
      },
    ),
    // ── Proyek & Kebutuhan (/buat-kebutuhan, /proyek/create, /proyek/:id/edit) ─
    GoRoute(
      path: AppRoutes.buatKebutuhan,
      name: 'buat-kebutuhan',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        return BuatKebutuhanScreen(user: user);
      },
    ),
    GoRoute(
      path: AppRoutes.proyekCreate,
      name: 'proyek-create',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        return BuatKebutuhanScreen(user: user);
      },
    ),
    GoRoute(
      path: AppRoutes.editProyek,
      name: 'edit-proyek',
      builder: (context, state) {
        final id = state.pathParameters['id'] ?? '';
        final user = currentUserNotifier.value ?? UserModel.guest();
        final extraOpp =
            state.extra is OpportunityModel ? state.extra as OpportunityModel : null;
        if (extraOpp != null) {
          return BuatKebutuhanScreen(
            user: user,
            initialTitle: extraOpp.title,
            initialDescription: extraOpp.description,
            initialBudget: extraOpp.budgetRange,
          );
        }
        return FutureBuilder<OpportunityModel?>(
          future: OpportunityService.getOpportunityById(id),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
            final opp = snapshot.data;
            if (opp != null) {
              return BuatKebutuhanScreen(
                user: user,
                initialTitle: opp.title,
                initialDescription: opp.description,
                initialBudget: opp.budgetRange,
              );
            }
            return NotFoundScreen(
              title: 'Proyek Tidak Ditemukan',
              message: 'Proyek dengan ID "$id" tidak ditemukan.',
              user: user,
              path: state.uri.toString(),
            );
          },
        );
      },
    ),

    // ── Halaman 404 & Akses Ditolak ─────────────────────────────────────
    GoRoute(
      path: AppRoutes.notFound,
      name: 'not-found',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        final extraMsg = state.extra is String ? state.extra as String : null;
        return NotFoundScreen(
          user: user,
          message: extraMsg,
          path: state.uri.toString(),
        );
      },
    ),

    // ── Kebutuhan Proyek: Detail & Aksi ─────────────────────────────────
    GoRoute(
      path: AppRoutes.detailProyek,
      name: 'detail-proyek',
      builder: (context, state) {
        final id = state.pathParameters['id'] ?? '';
        final user = currentUserNotifier.value ?? UserModel.guest();
        final extraOpp = state.extra is OpportunityModel ? state.extra as OpportunityModel : null;

        if (extraOpp != null) {
          return DetailKebutuhanScreen(
            opportunity: extraOpp,
            user: user,
          );
        }

        // Deep-link URL langsung atau browser refresh via API
        return FutureBuilder<OpportunityModel?>(
          future: OpportunityService.getOpportunityById(id),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
            if (snapshot.hasData && snapshot.data != null) {
              return DetailKebutuhanScreen(
                opportunity: snapshot.data!,
                user: user,
              );
            }
            return NotFoundScreen(
              title: 'Proyek Tidak Ditemukan',
              message: 'Kebutuhan proyek dengan ID "$id" tidak ditemukan atau sudah ditutup.',
              user: user,
              path: state.uri.toString(),
            );
          },
        );
      },
    ),

    // ── Marketplace Karya: Create, Detail, & Jual Karya ─────────────────
    GoRoute(
      path: AppRoutes.marketplaceCreate,
      name: 'marketplace-create',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        return JualKaryaScreen(user: user);
      },
    ),
    GoRoute(
      path: AppRoutes.detailMarketplace,
      name: 'detail-marketplace',
      builder: (context, state) {
        final id = state.pathParameters['id'] ?? '';
        final user = currentUserNotifier.value ?? UserModel.guest();
        final extraItem = state.extra is MarketplaceItem ? state.extra as MarketplaceItem : null;
        return MarketplaceDetailScreen(
          itemId: id,
          initialItem: extraItem,
          user: user,
        );
      },
    ),
    GoRoute(
      path: AppRoutes.jualKarya,
      name: 'jual-karya',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        return JualKaryaScreen(user: user);
      },
    ),

    // ── Pencarian, Komunitas, & Layanan Kreator ─────────────────────────
    GoRoute(
      path: AppRoutes.pencarian,
      name: 'pencarian',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        final q = state.uri.queryParameters['q'];
        return GlobalSearchScreen(user: user, initialQuery: q);
      },
    ),
    GoRoute(
      path: AppRoutes.komunitas,
      name: 'komunitas',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        return CommunityDashboardScreen(
          user: user,
          onUserUpdated: (u) => currentUserNotifier.value = u,
          showSidebar: true,
        );
      },
    ),
    GoRoute(
      path: AppRoutes.komunitasService,
      name: 'komunitas-service',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        final serviceKey = state.pathParameters['serviceKey'];
        return CommunityDashboardScreen(
          user: user,
          initialServiceKey: serviceKey,
          onUserUpdated: (u) => currentUserNotifier.value = u,
          showSidebar: true,
        );
      },
    ),
    GoRoute(
      path: AppRoutes.layananKreator,
      name: 'layanan-kreator',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        final serviceKey = state.pathParameters['serviceKey'] ?? '';
        return CreatorServiceScreen(
          user: user,
          serviceKey: serviceKey,
          onUserUpdated: (u) => currentUserNotifier.value = u,
        );
      },
    ),
    GoRoute(
      path: AppRoutes.laporanTransaksi,
      name: 'laporan-transaksi',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        return LaporanScreen(
          user: user,
          onUserUpdated: (u) => currentUserNotifier.value = u,
        );
      },
    ),
    GoRoute(
      path: AppRoutes.grafik,
      name: 'grafik',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        return GrafikScreen(user: user);
      },
    ),

    // ── Dompet / Wallet Sub-Halaman ─────────────────────────────────────
    GoRoute(
      path: AppRoutes.walletTopup,
      name: 'wallet-topup',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        return TopUpScreen(user: user);
      },
    ),
    GoRoute(
      path: AppRoutes.walletWithdraw,
      name: 'wallet-withdraw',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        final balance = (state.extra as num?)?.toDouble() ?? 0.0;
        return WithdrawScreen(user: user, currentBalance: balance);
      },
    ),
    GoRoute(
      path: AppRoutes.walletTransfer,
      name: 'wallet-transfer',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        final toUser = state.uri.queryParameters['to'];
        return TransferScreen(
          user: user,
          preFilledUsername: toUser,
          onUserUpdated: (u) => currentUserNotifier.value = u,
        );
      },
    ),
    GoRoute(
      path: AppRoutes.walletHistory,
      name: 'wallet-history',
      builder: (context, state) => const WalletHistoryScreen(),
    ),

    // ── Verifikasi Identitas & Pengajuan Kreator ────────────────────────
    GoRoute(
      path: AppRoutes.verifikasiKyc,
      name: 'verifikasi-kyc',
      builder: (context, state) => const KycVerificationScreen(),
    ),
    GoRoute(
      path: AppRoutes.verifikasiKlien,
      name: 'verifikasi-klien',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        return ClientVerificationPage(user: user);
      },
    ),
    GoRoute(
      path: AppRoutes.daftarKreator,
      name: 'daftar-kreator',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        return CreatorApplicationPage(
          user: user,
          onUserUpdated: (u) => currentUserNotifier.value = u,
        );
      },
    ),

    // ── Pengaturan & Bantuan Sub-Halaman ────────────────────────────────
    GoRoute(
      path: AppRoutes.pengaturanKeamanan,
      name: 'pengaturan-keamanan',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        return SecuritySettingsScreen(user: user);
      },
    ),
    GoRoute(
      path: AppRoutes.pengaturanAlamat,
      name: 'pengaturan-alamat',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        return AddressesScreen(user: user);
      },
    ),
    GoRoute(
      path: AppRoutes.pengaturanPembayaran,
      name: 'pengaturan-pembayaran',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        return PaymentMethodsScreen(user: user);
      },
    ),
    GoRoute(
      path: AppRoutes.pengaturanPenyimpanan,
      name: 'pengaturan-penyimpanan',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        return StorageManagementScreen(user: user);
      },
    ),
    GoRoute(
      path: AppRoutes.bantuan,
      name: 'bantuan',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        return HelpScreen(user: user);
      },
    ),
    GoRoute(
      path: AppRoutes.kebijakanPrivasi,
      name: 'kebijakan-privasi',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        return PrivacyPolicyScreen(user: user);
      },
    ),

    // ── Agenda & Kalender ───────────────────────────────────────────────
    GoRoute(
      path: AppRoutes.creatorCalendar,
      name: 'creator-calendar',
      builder: (context, state) {
        final user = currentUserNotifier.value ?? UserModel.guest();
        return CreatorCalendarScreen(
          user: user,
          onUserUpdated: (u) => currentUserNotifier.value = u,
        );
      },
    ),
  ],
);
