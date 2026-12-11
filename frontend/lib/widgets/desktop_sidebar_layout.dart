import 'dart:ui';
import 'package:flutter/material.dart';
import 'upgrade_plan_modal.dart';
import '../app/theme.dart';
import '../app/subrole_theme_engine.dart';
import '../models/user_model.dart';
import '../features/auth/services/auth_service.dart';
import '../services/api_service.dart';
import '../screens/main_navigation.dart';
import '../screens/creator_service_screen.dart';
import '../features/dashboard/screens/community_dashboard_screen.dart';
import 'package:go_router/go_router.dart';
import '../services/app_router.dart';
import '../services/user_store.dart';
import 'auth_guard_dialog.dart';
import 'creator_sidebar_menus.dart';
import 'kreavana_ai_floating_widget.dart';
import 'app_sweet_alert.dart';
import '../services/system_settings_service.dart';
import '../services/sidebar_scroll_manager.dart';
import 'sidebar_hover_tile.dart';
import '../services/badge_service.dart';
import 'custom_bottom_nav_bar.dart';
import 'role_navigation_helper.dart';
import '../features/dashboard/widgets/eo_design_tokens.dart';

class DesktopSidebarLayout extends StatefulWidget {
  final Widget child;
  final UserModel user;
  final String activeRoute;
  final ValueChanged<UserModel>? onUserUpdated;
  final VoidCallback? onLogout;

  const DesktopSidebarLayout({
    super.key,
    required this.child,
    required this.user,
    required this.activeRoute,
    this.onUserUpdated,
    this.onLogout,
  });

  @override
  State<DesktopSidebarLayout> createState() => _DesktopSidebarLayoutState();
}

class _DesktopSidebarLayoutState extends State<DesktopSidebarLayout> {
  bool _isSidebarCollapsed = false;
  bool _isMobileDrawerOpen = false;
  late final ScrollController _sidebarScrollController;
  final GlobalKey<ScaffoldState> _mobileScaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    _sidebarScrollController = SidebarScrollManager.createController();
    SystemSettingsService.moduleStatuses.addListener(_onModuleStatusesChanged);
    currentUserNotifier.addListener(_onUserChanged);
    SidebarScrollManager.restoreScroll(_sidebarScrollController);
  }

  @override
  void dispose() {
    currentUserNotifier.removeListener(_onUserChanged);
    SystemSettingsService.moduleStatuses.removeListener(_onModuleStatusesChanged);
    _sidebarScrollController.dispose();
    super.dispose();
  }

  void _onUserChanged() {
    if (mounted) setState(() {});
  }

  void _onModuleStatusesChanged() {
    if (mounted) setState(() {});
  }

  bool get _hasSpecificCreatorSubRole =>
      CreatorSidebarMenus.hasSpecificSubRole(widget.user.subRole);

  bool get _isCreatorUser => CreatorSidebarMenus.isCreatorUser(widget.user);

  bool get _isGovernment {
    final sub = CreatorSidebarMenus.normalizeSubRole(widget.user.subRole);
    return (widget.user.role == 'user' || widget.user.role == 'creator') &&
        (sub == 'government' ||
            sub == 'pemerintah' ||
            sub == 'instansi');
  }

  bool get _isSchool {
    if (widget.user.isInstitution) return true;
    final sub = CreatorSidebarMenus.normalizeSubRole(widget.user.subRole);
    final role = widget.user.role.toLowerCase().trim();
    final verif = widget.user.verificationType?.toLowerCase().trim() ?? '';
    final uname = widget.user.username.toLowerCase().trim();
    return (role == 'user' || role == 'creator' || role == 'institution' || role == 'school') &&
        (sub == 'institution' ||
            sub == 'institusi' ||
            sub == 'school' ||
            sub == 'education' ||
            sub == 'campus' ||
            sub == 'sekolah' ||
            sub == 'kampus' ||
            verif == 'institution' ||
            uname.contains('institution') ||
            uname.contains('sekolah') ||
            uname.contains('smk'));
  }

  bool get _isEventOrganizer => EoDesignTokens.isEventOrganizer(widget.user);

  bool get _isCompany {
    final sub = CreatorSidebarMenus.normalizeSubRole(widget.user.subRole);
    return !widget.user.isAdmin &&
        (sub == 'company' ||
            sub == 'corporate' ||
            sub == 'business' ||
            sub == 'perusahaan' ||
            sub == 'bisnis' ||
            widget.user.username == 'corporate_demo' ||
            widget.user.email.startsWith('corporate@'));
  }

  void _pushNoAnimation(Widget destination) {
    if (_sidebarScrollController.hasClients) {
      SidebarScrollManager.savedOffset = _sidebarScrollController.offset;
    }
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => destination,
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            child,
      ),
    );
  }

  static bool isServiceKey(String route) {
    return route.startsWith('foto_') ||
        route.startsWith('video_') ||
        route.startsWith('edit_') ||
        route.startsWith('desain_') ||
        route.startsWith('mc_') ||
        route.startsWith('singer_') ||
        route.startsWith('talent_') ||
        route.startsWith('mua_') ||
        route.startsWith('wo_') ||
        route.startsWith('eo_') ||
        route.startsWith('drone_') ||
        route.startsWith('konten_') ||
        route.startsWith('animator_') ||
        route.startsWith('vendor_') ||
        route.startsWith('mitra_') ||
        route.startsWith('komunitas_');
  }

  bool _isRouteActive(String target) {
    final current = widget.activeRoute.toLowerCase().trim();
    final t = target.toLowerCase().trim();
    if (current == t) return true;

    // Lowongan Kerja & Magang
    if (t == 'lowongan_magang' || t == 'lowongan' || t == 'internships') {
      return current == 'lowongan_magang' ||
          current == 'lowongan' ||
          current == 'internships' ||
          current == 'buka_lowongan';
    }

    // Proyek / Kebutuhan (Add, Edit, View Detail, Manage Pelamar)
    if (t == 'proyek_saya' || t == 'proyek') {
      if (current == 'peluang_proyek' || current == 'peluang') return false;
      return current == 'proyek_saya' ||
          current == 'proyek' ||
          current == 'kebutuhan_proyek' ||
          current == 'buat_kebutuhan' ||
          current == 'detail_kebutuhan' ||
          current == 'edit_kebutuhan' ||
          current == 'kelola_pelamar';
    }

    // Home / Beranda
    if (t == 'beranda' || t == 'home') {
      return current == 'beranda' || current == 'home' || current == 'dashboard';
    }

    // Kreavana AI
    if (t == 'kreavana_ai' || t == 'ai') {
      return current == 'kreavana_ai' || current == 'ai';
    }

    // Rekomendasi Peluang / Explore
    if (t == 'explore' || t == 'peluang' || t == 'rekomendasi_peluang') {
      return current == 'explore' ||
          current == 'peluang' ||
          current == 'rekomendasi_peluang' ||
          current == 'peluang_proyek' ||
          current == 'peluang_lokasi' ||
          current == 'detail_peluang';
    }

    // Portofolio / Marketplace (Add karya, edit karya, detail produk)
    if (t == 'portofolio' || t == 'portfolio' || t == 'marketplace') {
      if (current == 'karya_siswa' ||
          current == 'showcases' ||
          current == 'tambah_karya_siswa' ||
          current == 'detail_karya_siswa') {
        return false;
      }
      return current == 'portofolio' ||
          current == 'portfolio' ||
          current == 'marketplace' ||
          current == 'jual_karya' ||
          current == 'tambah_karya' ||
          current == 'tambah_portofolio' ||
          current == 'edit_portofolio' ||
          current == 'detail_portofolio' ||
          current == 'marketplace_detail';
    }

    // Agenda / Kegiatan & Event / Jadwal
    if (t == 'agenda' || t == 'jadwal' || t == 'kegiatan_event') {
      return current == 'agenda' ||
          current == 'jadwal' ||
          current == 'kegiatan_event' ||
          current == 'tambah_agenda' ||
          current == 'edit_agenda' ||
          current == 'detail_agenda' ||
          current == 'creator_calendar';
    }

    // Tender & Kolaborasi / Pengadaan & Vendor
    if (t == 'tender_kolaborasi' ||
        t == 'tender' ||
        t == 'tenders' ||
        t == 'pengadaan_vendor' ||
        t == 'pengadaan & vendor') {
      return current == 'tender_kolaborasi' ||
          current == 'tender' ||
          current == 'tenders' ||
          current == 'pengadaan_vendor' ||
          current == 'pengadaan & vendor' ||
          current == 'buat_tender' ||
          current == 'detail_tender' ||
          current == 'edit_tender';
    }

    // Kolaborasi
    if (t == 'kolaborasi') {
      return current == 'kolaborasi' ||
          current == 'buat_kolaborasi' ||
          current == 'detail_kolaborasi' ||
          current == 'edit_kolaborasi';
    }

    // Laporan
    if (t == 'laporan' || t == 'reports') {
      return current == 'laporan' ||
          current == 'reports' ||
          current == 'buat_laporan' ||
          current == 'detail_laporan' ||
          current == 'edit_laporan';
    }

    // Realisasi Anggaran
    if (t == 'realisasi_anggaran' || t == 'budgets') {
      return current == 'realisasi_anggaran' ||
          current == 'budgets' ||
          current == 'tambah_anggaran' ||
          current == 'detail_anggaran' ||
          current == 'edit_anggaran';
    }

    // Monitoring & Evaluasi
    if (t == 'monitoring_evaluasi' || t == 'monitoring' || t == 'monev') {
      return current == 'monitoring_evaluasi' ||
          current == 'monitoring' ||
          current == 'monev' ||
          current == 'tambah_evaluasi' ||
          current == 'detail_evaluasi';
    }

    // Dokumen Instansi
    if (t == 'dokumen_instansi' || t == 'documents' || t == 'dokumen') {
      return current == 'dokumen_instansi' ||
          current == 'documents' ||
          current == 'dokumen' ||
          current == 'tambah_dokumen' ||
          current == 'detail_dokumen' ||
          current == 'edit_dokumen';
    }

    // Pengumuman Publik
    if (t == 'pengumuman_publik' || t == 'announcements' || t == 'pengumuman') {
      return current == 'pengumuman_publik' ||
          current == 'announcements' ||
          current == 'pengumuman' ||
          current == 'buat_pengumuman' ||
          current == 'detail_pengumuman' ||
          current == 'edit_pengumuman';
    }

    // Program & Magang (Institusi Pendidikan)
    if (t == 'program_magang' || t == 'program-magang') {
      return current == 'program_magang' ||
          current == 'program-magang' ||
          current == 'detail_magang';
    }

    // Karya & Portofolio Siswa
    if (t == 'karya_siswa' || t == 'showcases') {
      return current == 'karya_siswa' ||
          current == 'showcases' ||
          current == 'tambah_karya_siswa' ||
          current == 'detail_karya_siswa';
    }

    // Profil Akun (PIC / Personal)
    if (t == 'profil_akun') {
      return current == 'profil_akun' || (current == 'profil' && !_isSchool && !_isGovernment);
    }

    // Profil Instansi / Profil
    if (t == 'profil_instansi' || t == 'profil') {
      if (t == 'profil_instansi') return current == 'profil_instansi';
      return current == 'profil_instansi' ||
          current == 'profil' ||
          current == 'edit_profil';
    }

    // Pengaturan
    if (t == 'pengaturan' || t == 'pengaturan_akun') {
      return current == 'pengaturan' ||
          current == 'pengaturan_akun' ||
          current == 'edit_pengaturan' ||
          current == 'verifikasi_identitas' ||
          current == 'pendaftaran_kreator' ||
          current == 'client_verification' ||
          current == 'creator_application';
    }

    // Tim & Hak Akses
    if (t == 'tim_hak_akses') {
      return current == 'tim_hak_akses' ||
          current == 'tambah_anggota' ||
          current == 'edit_akses';
    }

    // Mitra & Komunitas / Mitra Industri & Sanggar
    if (t == 'mitra_komunitas' || t == 'partners' || t == 'mitra') {
      return current == 'mitra_komunitas' ||
          current == 'partners' ||
          current == 'mitra' ||
          current == 'tambah_mitra' ||
          current == 'detail_mitra';
    }

    // Kapasitas & Jadwal
    if (t == 'kapasitas_jadwal') {
      return current == 'kapasitas_jadwal' ||
          current == 'edit_kapasitas' ||
          current == 'tambah_jadwal';
    }

    // Reputasi
    if (t == 'reputasi') {
      return current == 'reputasi' || current == 'ulasan_reputasi';
    }

    // Pembayaran
    if (t == 'pembayaran') {
      return current == 'pembayaran' ||
          current == 'wallet' ||
          current == 'topup' ||
          current == 'withdraw';
    }

    // Pesan / Chat / Direct Message
    if (t == 'pesan' || t == 'chat' || t == 'direct_message') {
      return current == 'pesan' || current == 'chat' || current == 'direct_message';
    }

    // Creator Services
    if (isServiceKey(t)) {
      return current == t || current.startsWith('${t}_');
    }

    return false;
  }

  static const Map<int, String> _protectedIndexActionMap = {
    1: 'melihat rekomendasi peluang kerja',
    2: 'mengakses proyek',
    5: 'mengakses ruang kolaborasi',
    6: 'melihat ulasan dan reputasi',
    7: 'mengakses dompet dan pembayaran',
    11: 'mengirim pesan langsung',
    12: 'mencari pekerjaan kreatif',
    13: 'mengatur kapasitas & jadwal kerja',
  };

  void _goToMain(int index) {
    if (widget.user.isGuest && _protectedIndexActionMap.containsKey(index)) {
      AuthGuardDialog.show(
        context,
        actionName: _protectedIndexActionMap[index]!,
      );
      return;
    }
    if (_sidebarScrollController.hasClients) {
      SidebarScrollManager.savedOffset = _sidebarScrollController.offset;
    }
    final targetRoute = AppRoutes.getRouteForIndex(
      index,
      isAdmin: widget.user.isAdmin,
    );
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
    context.go(targetRoute);
  }

  void _navigateToRoute(String path) {
    if (_sidebarScrollController.hasClients) {
      SidebarScrollManager.savedOffset = _sidebarScrollController.offset;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
    context.go(path);
  }

  void _pushService(String serviceKey) {
    if (_sidebarScrollController.hasClients) {
      SidebarScrollManager.savedOffset = _sidebarScrollController.offset;
    }
    if (widget.user.isGuest) {
      AuthGuardDialog.show(
        context,
        actionName: 'mengakses layanan kreator',
      );
      return;
    }
    if (widget.activeRoute.toLowerCase().trim() == serviceKey.toLowerCase().trim()) {
      return;
    }
    if (serviceKey.startsWith('komunitas_')) {
      _pushNoAnimation(
        CommunityDashboardScreen(
          user: widget.user,
          onUserUpdated: widget.onUserUpdated ?? (_) {},
          initialServiceKey: serviceKey,
        ),
      );
      return;
    }
    _pushNoAnimation(
      CreatorServiceScreen(
        user: widget.user,
        serviceKey: serviceKey,
        onUserUpdated: widget.onUserUpdated,
      ),
    );
  }

  void _pushLink(String route) {
    if (_sidebarScrollController.hasClients) {
      SidebarScrollManager.savedOffset = _sidebarScrollController.offset;
    }
    if (widget.user.isGuest) {
      const guestBlockedRoutes = {
        'kolaborasi': 'mengakses ruang kolaborasi',
        'reputasi': 'melihat ulasan dan reputasi',
        'pembayaran': 'mengakses dompet dan pembayaran',
        'pesan': 'mengirim pesan langsung',
        'chat': 'mengirim pesan langsung',
        'direct_message': 'mengirim pesan langsung',
        'proyek_saya': 'mengakses proyek',
        'agenda': 'mengakses agenda',
        'explore': 'melihat rekomendasi peluang kerja',
        'marketplace': 'mencari kreator & vendor',
        'kapasitas_jadwal': 'mengatur kapasitas & jadwal kerja',
        'tender_kolaborasi': 'mengakses tender dan vendor',
        'mitra_komunitas': 'mengakses mitra komunitas',
        'karya_siswa': 'mengakses portofolio peserta',
        'laporan': 'mengakses laporan',
        'monitoring_evaluasi': 'mengakses monitoring evaluasi',
        'dokumen_instansi': 'mengakses dokumen instansi',
      };
      if (guestBlockedRoutes.containsKey(route)) {
        AuthGuardDialog.show(
          context,
          actionName: guestBlockedRoutes[route]!,
        );
        return;
      }
    }

    if (!widget.user.isAdmin) {
      if (route == 'marketplace' && !SystemSettingsService.isMarketplaceEnabled) {
        AppSweetAlert.warning(
          context,
          'Fitur Marketplace sedang dinonaktifkan oleh administrator.',
          title: 'Fitur Dinonaktifkan',
        );
        return;
      }
      if (route == 'kolaborasi') {
        if (!SystemSettingsService.isCollaborationEnabled && !widget.user.isAdmin) {
          AppSweetAlert.warning(
            context,
            'Fitur Kolaborasi sedang dinonaktifkan oleh administrator.',
            title: 'Fitur Dinonaktifkan',
          );
          return;
        }
        if (widget.user.isClient || (!_isCreatorUser && !widget.user.isAdmin)) {
          AppSweetAlert.info(
            context,
            'Ruang Kolaborasi dirancang khusus untuk akun kreator berkarya bersama. Silakan gunakan menu Proyek Saya untuk mengelola proyek Anda.',
            title: 'Khusus Akun Kreator',
          );
          return;
        }
      }
      if (route == 'pembayaran' && !SystemSettingsService.isWalletEnabled) {
        AppSweetAlert.warning(
          context,
          'Fitur Pembayaran/Dompet sedang dinonaktifkan oleh administrator.',
          title: 'Fitur Dinonaktifkan',
        );
        return;
      }
      if ((route == 'pesan' || route == 'chat' || route == 'direct_message') && !SystemSettingsService.isDirectMessageEnabled) {
        AppSweetAlert.warning(
          context,
          'Fitur Pesan Langsung sedang dinonaktifkan oleh administrator.',
          title: 'Fitur Dinonaktifkan',
        );
        return;
      }
    }

    if (_isRouteActive(route)) return;

    final effectiveUser = currentUserNotifier.value ?? widget.user;
    if (_isSchool && effectiveUser.isInstitutionStaff) {
      if (route == 'tim_hak_akses' || route == 'profil_instansi') {
        AppSweetAlert.error(
          context,
          'Fitur ${route == 'tim_hak_akses' ? "Tim & Hak Akses" : "Profil Institusi"} hanya dapat diakses oleh Admin Institusi.',
          title: 'Akses Ditolak (403)',
        );
        return;
      }
      final routeToPerm = <String, String>{
        'program_magang': 'program_magang',
        'agenda': 'kegiatan_event',
        'mitra_komunitas': 'mitra_industri',
        'partners': 'mitra_industri',
        'karya_siswa': 'karya_siswa',
        'showcases': 'karya_siswa',
        'laporan': 'laporan_kegiatan',
        'reports': 'laporan_kegiatan',
        'monitoring_evaluasi': 'monitoring_evaluasi',
        'monitoring': 'monitoring_evaluasi',
        'dokumen_instansi': 'dokumen_institusi',
        'documents': 'dokumen_institusi',
        'pengumuman_publik': 'pengumuman_institusi',
        'announcements': 'pengumuman_institusi',
      };
      final requiredPerm = routeToPerm[route];
      if (requiredPerm != null && !effectiveUser.hasInstitutionPermission(requiredPerm)) {
        AppSweetAlert.error(
          context,
          'Anda tidak memiliki izin untuk mengakses fitur ini. Hubungi Admin Institusi Anda.',
          title: 'Akses Ditolak (403)',
        );
        return;
      }
    }

    // Routes that are in MainNavigation's IndexedStack — go to index instead
    switch (route) {
      case 'beranda':
        _goToMain(0);
        break;
      case 'peluang_proyek':
        _goToMain(12);
        break;
      case 'notifikasi':
      case 'notifications':
        _goToMain(10);
        return;
      case 'pesan':
      case 'chat':
      case 'direct_message':
        _goToMain(11);
        return;
      case 'kolaborasi':
        _goToMain(5);
        return;
      case 'marketplace':
        _goToMain(3);
        return;
      case 'reputasi':
        _goToMain(6);
        return;
      case 'pembayaran':
        _goToMain(7);
        return;
      case 'pengaturan':
        _goToMain(8);
        return;
      case 'proyek_saya':
        _goToMain(2);
        return;
      case 'agenda':
        _goToMain(4);
        return;
      case 'explore':
        if (_isSchool || _isCompany) {
          AppSweetAlert.warning(
            context,
            'Fitur Jelajahi tidak tersedia untuk akun ${_isSchool ? "Institusi Pendidikan" : "Corporate / Perusahaan"}.',
            title: 'Akses Dibatasi',
          );
          return;
        }
        _goToMain(1);
        return;
      case 'pengaturan_akun':
        _goToMain(8);
        return;
      case 'profil':
      case 'profil_akun':
        _goToMain(9);
        return;
      case 'kapasitas_jadwal':
        _goToMain(13);
        return;
    }
    // Routes that push dedicated screens with unique URLs
    switch (route) {
      case 'lowongan_magang':
      case 'lowongan':
      case 'internships':
      case 'buka_lowongan':
        _navigateToRoute(AppRoutes.lowonganCorporate);
        return;
      case 'tender_kolaborasi':
      case 'tenders':
      case 'pengadaan_vendor':
        if (_isSchool) {
          AppSweetAlert.error(
            context,
            'Fitur Pengadaan & Vendor hanya tersedia untuk akun Corporate / Perusahaan.',
            title: 'Akses Ditolak (403)',
          );
          return;
        }
        _navigateToRoute(AppRoutes.pengadaanVendor);
        return;
      case 'mitra_komunitas':
      case 'partners':
        _navigateToRoute(AppRoutes.mitraIndustri);
        return;
      case 'laporan':
      case 'reports':
        _navigateToRoute(AppRoutes.laporanKegiatan);
        return;
      case 'realisasi_anggaran':
      case 'budgets':
        _navigateToRoute(AppRoutes.realisasiAnggaran);
        return;
      case 'monitoring_evaluasi':
      case 'monitoring':
        _navigateToRoute(AppRoutes.monitoringEvaluasi);
        return;
      case 'dokumen_instansi':
      case 'documents':
        _navigateToRoute(AppRoutes.dokumenInstitusi);
        return;
      case 'pengumuman_publik':
      case 'announcements':
        _navigateToRoute(AppRoutes.pengumumanInstitusi);
        return;
      case 'profil_akun':
        _navigateToRoute(AppRoutes.profilAkun);
        return;
      case 'profil_instansi':
        _navigateToRoute(AppRoutes.profilInstitusi);
        return;
      case 'tim_hak_akses':
        _navigateToRoute(AppRoutes.timHakAkses);
        return;
      case 'karya_siswa':
      case 'showcases':
        _navigateToRoute(AppRoutes.karyaSiswa);
        return;
      case 'buat_kebutuhan':
        _navigateToRoute(AppRoutes.buatKebutuhan);
        return;
      case 'program_magang':
      case 'program-magang':
        _navigateToRoute(AppRoutes.programMagang);
        return;
    }
  }

  void _onLogout() async {
    await AuthService.logout();
    if (mounted) {
      context.go(AppRoutes.login);
    }
  }

  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Keluar Akun'),
        content: const Text('Apakah Anda yakin ingin keluar dari Kreavana?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _onLogout();
            },
            child: const Text('Keluar', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Widget _buildNavRow({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    required bool isSelected,
    required bool isDark,
    bool isCollapsed = false,
    Color? activeColor,
    Widget? trailing,
  }) {
    final effectiveActiveColor =
      activeColor ?? SubRoleThemeEngine.getAccentColorForUser(widget.user);

    return SidebarHoverTile(
      icon: icon,
      label: label,
      onTap: onTap,
      isSelected: isSelected,
      isDark: isDark,
      isCollapsed: isCollapsed,
      activeColor: effectiveActiveColor,
      trailing: trailing,
    );
  }

  Widget _buildSectionHeader(String title, bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: isDark ? AppTheme.textMuted : Colors.grey.shade500,
          letterSpacing: 0.9,
        ),
      ),
    );
  }

  Widget _buildUpgradePromoCard(bool isDark) {
    final effectiveUser = currentUserNotifier.value ?? widget.user;
    if (EoDesignTokens.isEventOrganizer(effectiveUser)) {
      return EoSidebarPaketProCard(user: effectiveUser, isDark: isDark);
    }
    final currentTier = effectiveUser.subscriptionTier.toLowerCase();
    final isSuper = currentTier == 'super';
    final isPro = currentTier == 'pro';
    final isPlus = currentTier == 'plus';

    final isGov = _isGovernment;
    final isSchool = _isSchool;
    final isCorporate = effectiveUser.role == 'corporate' ||
        effectiveUser.role == 'company' ||
        _isCompany;
    final isCreator = effectiveUser.role == 'creator' || _isCreatorUser;

    final String promoTitle;
    final String promoDesc;
    final String buttonLabel;

    if (isSuper) {
      promoTitle = 'Paket Super Aktif';
      promoDesc = 'Semua fitur & kuota premium tertinggi telah aktif.';
      buttonLabel = 'Lihat Detail Paket';
    } else if (isPro) {
      promoTitle = 'Paket Pro Aktif';
      promoDesc = 'Tingkatkan ke Super untuk kuota call & storage maksimal.';
      buttonLabel = 'Upgrade ke Super';
    } else if (isPlus) {
      promoTitle = 'Paket Plus Aktif';
      promoDesc = 'Tingkatkan ke Pro/Super untuk fitur AI & boost lebih tinggi.';
      buttonLabel = 'Tingkatkan Paket';
    } else if (isGov) {
      promoTitle = 'Upgrade Akun Pemerintah';
      promoDesc = 'Tingkatkan peluang & fitur premium untuk instansi pemerintah.';
      buttonLabel = 'Upgrade Sekarang';
    } else if (isSchool) {
      promoTitle = 'Upgrade Akun Institusi';
      promoDesc = 'Tingkatkan peluang & fitur premium untuk institusi pendidikan.';
      buttonLabel = 'Upgrade Sekarang';
    } else if (isCorporate) {
      promoTitle = 'Upgrade Akun Corporate';
      promoDesc = 'Tingkatkan peluang & fitur premium untuk corporate.';
      buttonLabel = 'Upgrade Sekarang';
    } else if (isCreator) {
      promoTitle = 'Upgrade Akun Kreator';
      promoDesc = 'Tingkatkan peluang & fitur premium untuk kreator.';
      buttonLabel = 'Upgrade Sekarang';
    } else {
      promoTitle = 'Upgrade Akun';
      promoDesc = 'Tingkatkan peluang & fitur premium akun Anda.';
      buttonLabel = 'Upgrade Sekarang';
    }

    final accentColor = SubRoleThemeEngine.getAccentColor(
      effectiveUser.role,
      effectiveUser.subRole,
    );

    return Column(
      children: [
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: SubRoleThemeEngine.getGradient(
                effectiveUser.role,
                effectiveUser.subRole,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.workspace_premium_rounded,
                  color: Colors.white,
                  size: 28,
                ),
                const SizedBox(height: 8),
                Text(
                  promoTitle,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  promoDesc,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => UpgradePlanModal.show(context, user: effectiveUser),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: accentColor,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      elevation: 0,
                    ),
                    child: Text(
                      buttonLabel,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _buildBottomUserCard(bool isDark, bool collapsed) {
    if (widget.user.isGuest) {
      if (collapsed) {
        return Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          alignment: Alignment.center,
          child: Tooltip(
            message: 'Masuk / Daftar Akun',
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => context.go(AppRoutes.login),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF6366F1).withValues(alpha: 0.35),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.login_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
            ),
          ),
        );
      }

      return Container(
        padding: const EdgeInsets.all(12),
        margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1C2B) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : const Color(0xFFE2E8F0),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF6366F1).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.account_circle_outlined,
                    size: 16,
                    color: Color(0xFF6366F1),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Akses Akun',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? Colors.white
                              : const Color(0xFF0F172A),
                        ),
                      ),
                      Text(
                        'Masuk atau daftar baru',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: isDark
                              ? Colors.white60
                              : const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => context.go(AppRoutes.login),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF6366F1), Color(0xFF4F46E5)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(
                                0xFF6366F1,
                              ).withValues(alpha: 0.3),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.login_rounded,
                              size: 14,
                              color: Colors.white,
                            ),
                            SizedBox(width: 5),
                            Text(
                              'Masuk',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => context.go(AppRoutes.register),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 7.5),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.06)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.12)
                                : const Color(0xFFCBD5E1),
                            width: 1,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.person_add_alt_1_rounded,
                              size: 14,
                              color: isDark
                                  ? Colors.white70
                                  : const Color(0xFF334155),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'Daftar',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isDark
                                    ? Colors.white
                                    : const Color(0xFF334155),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Container(
      padding: EdgeInsets.all(collapsed ? 10 : 16),
      child: collapsed
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Tooltip(
                  message:
                      '${widget.user.name} (@${widget.user.username})',
                  child: CircleAvatar(
                    radius: 16,
                    backgroundColor: isDark
                        ? const Color(0xFF2D2A3E)
                        : Colors.grey.shade200,
                    backgroundImage:
                        widget.user.avatarUrl != null &&
                                widget.user.avatarUrl!.isNotEmpty
                            ? NetworkImage(
                                ApiService.resolveAssetUrl(
                                  widget.user.avatarUrl!,
                                ),
                              )
                            : const AssetImage('assets/brandlogo.png')
                                as ImageProvider,
                  ),
                ),
                const SizedBox(height: 8),
                Tooltip(
                  message: 'Keluar',
                  child: InkWell(
                    onTap: _showLogoutDialog,
                    borderRadius: BorderRadius.circular(8),
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Icon(
                        Icons.logout_rounded,
                        color: Colors.redAccent,
                        size: 18,
                      ),
                    ),
                  ),
                ),
              ],
            )
          : Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => _pushLink((_isSchool || _isGovernment) ? 'profil_instansi' : 'profil'),
                    borderRadius: BorderRadius.circular(10),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: isDark
                                ? const Color(0xFF2D2A3E)
                                : Colors.grey.shade200,
                            backgroundImage:
                                widget.user.avatarUrl != null &&
                                        widget.user.avatarUrl!.isNotEmpty
                                    ? NetworkImage(
                                        ApiService.resolveAssetUrl(
                                          widget.user.avatarUrl!,
                                        ),
                                      )
                                    : const AssetImage('assets/brandlogo.png')
                                          as ImageProvider,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  widget.user.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                                Text(
                                  '@${widget.user.username}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: isDark
                                        ? Colors.grey.shade400
                                        : Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.logout_rounded,
                    color: Colors.redAccent,
                    size: 20,
                  ),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: _showLogoutDialog,
                ),
              ],
            ),
    );
  }

  void _handleMobileNavigation(
    BuildContext context,
    UserModel effectiveUser, {
    required String routeKey,
    int? mainNavIndex,
    String? routePath,
    String? guestActionLabel,
  }) {
    if (!RoleNavigationHelper.checkGuestGuard(
      context,
      effectiveUser,
      mainNavIndex: mainNavIndex,
      guestActionLabel: guestActionLabel,
    )) {
      return;
    }

    if (effectiveUser.isAdmin && routePath != null) {
      _navigateToRoute(routePath);
      return;
    }

    if (routeKey == 'beranda') {
      _goToMain(0);
      return;
    }

    if (routeKey == 'peluang_proyek') {
      _goToMain(12);
      return;
    }

    _pushLink(routeKey);
  }

  Widget _buildMobileShell(
    BuildContext context,
    UserModel effectiveUser,
    bool isDark,
  ) {
    final bool hasPageFab =
        RoleNavigationHelper.routeHasPageFab(effectiveUser, widget.activeRoute);
    final Color accentColor = RoleNavigationHelper.accentColorFor(effectiveUser);

    return KreavanaShellScope(
      onOpenDrawer: () => _mobileScaffoldKey.currentState?.openDrawer(),
      child: ListenableBuilder(
        listenable: Listenable.merge([
          BadgeService(),
          SystemSettingsService.moduleStatuses,
        ]),
        builder: (context, _) {
          final badges = BadgeService();
          final dests = RoleNavigationHelper.getMobileBottomNavDestinations(
            effectiveUser,
            unreadMessages: badges.unreadMessages,
            unreadNotifications: badges.unreadNotifications,
          );
          final currentNavIndex = RoleNavigationHelper.resolveActiveBottomNavIndex(
            dests,
            widget.activeRoute,
          );

          final scaffold = Scaffold(
            key: _mobileScaffoldKey,
            backgroundColor: isDark
                ? AppTheme.surfaceDark
                : const Color(0xFFF8F9FC),
            onDrawerChanged: (isOpen) {
              setState(() {
                _isMobileDrawerOpen = isOpen;
              });
            },
            drawer: RoleNavigationHelper.buildMobileDrawer(
              context: context,
              user: effectiveUser,
              activeRoute: widget.activeRoute,
              unreadMessages: badges.unreadMessages,
              unreadNotifications: badges.unreadNotifications,
              onSelectEntry: (entry) {
                if (entry.isAiAction) {
                  if (!RoleNavigationHelper.checkGuestGuard(
                    context,
                    effectiveUser,
                    mainNavIndex: 14,
                    guestActionLabel: entry.guestActionLabel,
                  )) {
                    return;
                  }
                  _goToMain(14);
                  return;
                }
                final creatorEntry = entry.creatorServiceEntry;
                if (creatorEntry != null) {
                  if (creatorEntry.serviceKey != null) {
                    _pushService(creatorEntry.serviceKey!);
                  } else if (creatorEntry.route != null) {
                    _pushLink(creatorEntry.route!);
                  }
                  return;
                }
                _handleMobileNavigation(
                  context,
                  effectiveUser,
                  routeKey: entry.routeKey,
                  mainNavIndex: entry.mainNavIndex,
                  routePath: entry.routePath,
                  guestActionLabel: entry.guestActionLabel,
                );
              },
              onOpenUpgrade: () =>
                  UpgradePlanModal.show(context, user: effectiveUser),
              onOpenProfile: () => _pushLink(
                (_isSchool || _isGovernment) ? 'profil_instansi' : 'profil',
              ),
              onLogout: _showLogoutDialog,
            ),
            body: SafeArea(
              bottom: false,
              child: widget.child,
            ),
            bottomNavigationBar: CustomBottomNavBar(
              currentIndex: currentNavIndex,
              onTap: (navIndex) {
                if (navIndex < 0 || navIndex >= dests.length) return;
                final dest = dests[navIndex];
                if (dest.isMenuTrigger) {
                  _mobileScaffoldKey.currentState?.openDrawer();
                  return;
                }
                _handleMobileNavigation(
                  context,
                  effectiveUser,
                  routeKey: dest.routeKey,
                  mainNavIndex: dest.mainNavIndex,
                  routePath: dest.routePath,
                );
              },
              items: dests.map((d) => d.toBottomNavItem()).toList(),
            ),
          );

          return Stack(
            children: [
              scaffold,
              if (!_isMobileDrawerOpen &&
                  !widget.activeRoute.startsWith('eo_') &&
                  (SystemSettingsService.isAiEnabled || effectiveUser.isAdmin))
                KreavanaAiFloatingWidget(
                  hasPageFab: hasPageFab,
                  accentColor: _isCompany ? accentColor : null,
                ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth > 900;
    final effectiveUser = currentUserNotifier.value ?? widget.user;

    final hasAncestorSidebar =
        context.findAncestorWidgetOfExactType<DesktopSidebarLayout>() != null ||
        context.findAncestorWidgetOfExactType<MainNavigation>() != null;

    if (hasAncestorSidebar) {
      return widget.child;
    }

    if (!isDesktop) {
      final currentRoute = ModalRoute.of(context);
      final isPushedSubPage = currentRoute != null && !currentRoute.isFirst;
      if (isPushedSubPage) {
        return widget.child;
      }
      return _buildMobileShell(context, effectiveUser, isDark);
    }

    final sidebarWidth = _isSidebarCollapsed ? 78.0 : 260.0;
    final collapsed = _isSidebarCollapsed;

    final layananTitle = CreatorSidebarMenus.layananSectionTitle(
      widget.user.subRole,
    );
    final layananItems = CreatorSidebarMenus.layananItems(widget.user.subRole);
    final hasLayanan = layananTitle != null && layananItems.isNotEmpty;
    final showKolaborasi = !widget.user.isClient &&
        _isCreatorUser &&
        CreatorSidebarMenus.showKolaborasiInLainnya(
          widget.user.subRole,
        );

    final layoutScaffold = Scaffold(
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ─── Sidebar ───────────────────────────────────────────────
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeInOut,
            width: sidebarWidth,
            height: double.infinity,
            decoration: BoxDecoration(
              color: _isEventOrganizer
                  ? (isDark ? EoDesignTokens.bgDark : Colors.white)
                  : (isDark ? const Color(0xFF141221) : Colors.white),
              border: Border(
                right: BorderSide(
                  color: _isEventOrganizer
                      ? EoDesignTokens.cardBorder(isDark)
                      : (isDark
                          ? const Color(0xFF2D2A3E)
                          : Colors.grey.shade200),
                  width: 1,
                ),
              ),
            ),
            child: ClipRect(
              child: Column(
                children: [
                  // ── Brand row ──────────────────────────────────────
                  Container(
                    height: 75,
                    alignment: Alignment.center,
                    child: collapsed
                        ? Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Image.asset(
                                'assets/brandlogo.png',
                                width: 30,
                                height: 30,
                                fit: BoxFit.contain,
                                errorBuilder: (_, _, _) => Icon(
                                  Icons.auto_awesome,
                                  color: _isCompany ? const Color(0xFF2563EB) : AppTheme.primaryPurple,
                                  size: 20,
                                ),
                              ),
                              SizedBox(
                                width: 24,
                                height: 24,
                                child: IconButton(
                                  icon: Icon(
                                    Icons.chevron_right_rounded,
                                    color: isDark
                                        ? Colors.white70
                                        : Colors.grey.shade600,
                                    size: 18,
                                  ),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  onPressed: () => setState(
                                    () => _isSidebarCollapsed = false,
                                  ),
                                ),
                              ),
                            ],
                          )
                        : Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Row(
                              children: [
                                Image.asset(
                                  'assets/brandlogo.png',
                                  width: 36,
                                  height: 36,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, _, _) => Icon(
                                    Icons.auto_awesome,
                                    color: _isCompany ? const Color(0xFF2563EB) : AppTheme.primaryPurple,
                                    size: 24,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                const Expanded(
                                  child: Text(
                                    'Kreavana',
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -0.5,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: Icon(
                                    Icons.chevron_left_rounded,
                                    color: isDark
                                        ? Colors.white70
                                        : Colors.grey.shade700,
                                    size: 20,
                                  ),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  onPressed: () => setState(
                                    () => _isSidebarCollapsed = true,
                                  ),
                                ),
                              ],
                            ),
                          ),
                  ),

                  Divider(
                    height: 1,
                    thickness: 1,
                    color: isDark
                        ? const Color(0xFF2D2A3E)
                        : Colors.grey.shade200,
                  ),

                  // ── Nav items ──────────────────────────────────────
                  Expanded(
                    child: ScrollConfiguration(
                      behavior: const MaterialScrollBehavior().copyWith(
                        dragDevices: {
                          PointerDeviceKind.mouse,
                          PointerDeviceKind.touch,
                          PointerDeviceKind.stylus,
                          PointerDeviceKind.trackpad,
                        },
                      ),
                      child: NotificationListener<ScrollNotification>(
                        onNotification: (notification) {
                          if (notification is ScrollUpdateNotification) {
                            if (notification.metrics.axis == Axis.vertical) {
                              SidebarScrollManager.savedOffset =
                                  notification.metrics.pixels;
                            }
                          }
                          return false;
                        },
                        child: RawScrollbar(
                          controller: _sidebarScrollController,
                          thumbVisibility: false,
                          thickness: 4,
                          radius: const Radius.circular(4),
                          thumbColor: isDark
                              ? Colors.white.withValues(alpha: 0.25)
                              : Colors.black.withValues(alpha: 0.2),
                          child: ListView(
                            controller: _sidebarScrollController,
                            physics: const AlwaysScrollableScrollPhysics(
                              parent: BouncingScrollPhysics(),
                            ),
                            padding: const EdgeInsets.only(top: 12, bottom: 20),
                            children: [
                        if (!collapsed && _isEventOrganizer) ...[
                          _buildSectionHeader('MENU UTAMA', isDark),
                          const SizedBox(height: 4),
                        ],
                        _buildNavRow(
                          icon: Icons.home_outlined,
                          label: 'Beranda',
                          onTap: () => _goToMain(0),
                          isSelected: _isRouteActive('beranda'),
                          isDark: isDark,
                          isCollapsed: collapsed,
                        ),
                        if (SystemSettingsService.isAiEnabled || widget.user.isAdmin)
                          _buildNavRow(
                            icon: Icons.auto_awesome_outlined,
                            label: 'Kreavana AI',
                            onTap: () => _goToMain(14),
                            isSelected: _isRouteActive('kreavana_ai') || _isRouteActive('ai'),
                            isDark: isDark,
                            isCollapsed: collapsed,
                            activeColor: (_isCompany || _isEventOrganizer)
                                ? const Color(0xFF2563EB)
                                : const Color(0xFF8B5CF6),
                            trailing: KreavanaAiBadge(
                              isDark: isDark,
                              isBlueTheme: _isCompany || _isEventOrganizer,
                            ),
                          ),
                        if (_isCreatorUser && !_isGovernment && !_isSchool && !_isCompany)
                          _buildNavRow(
                            icon: Icons.explore_outlined,
                            label: 'Rekomendasi Peluang',
                            onTap: () => _goToMain(1),
                            isSelected: _isRouteActive('explore'),
                            isDark: isDark,
                            isCollapsed: collapsed,
                          ),
                        if (!_isGovernment)
                          _buildNavRow(
                            icon: Icons.folder_outlined,
                            label: 'Proyek Saya',
                            onTap: () => _goToMain(2),
                            isSelected: _isRouteActive('proyek_saya'),
                            isDark: isDark,
                            isCollapsed: collapsed,
                          ),
                        if (SystemSettingsService.isDirectMessageEnabled || widget.user.isAdmin)
                          _buildNavRow(
                            icon: Icons.chat_bubble_outline_rounded,
                            label: 'Direct Message',
                            onTap: () => _goToMain(11),
                            isSelected: _isRouteActive('pesan') || _isRouteActive('chat') || _isRouteActive('direct_message'),
                            isDark: isDark,
                            isCollapsed: collapsed,
                          ),
                        if (_isSchool && (SystemSettingsService.isWalletEnabled || widget.user.isAdmin))
                          _buildNavRow(
                            icon: Icons.account_balance_wallet_outlined,
                            label: 'Dompet & Pembayaran',
                            onTap: () => _pushLink('pembayaran'),
                            isSelected: _isRouteActive('pembayaran'),
                            isDark: isDark,
                            isCollapsed: collapsed,
                          ),
                        if (!_hasSpecificCreatorSubRole && !_isCompany && !_isSchool && !_isGovernment) ...[
                          if (SystemSettingsService.isMarketplaceEnabled || widget.user.isAdmin)
                            _buildNavRow(
                              icon: Icons.storefront_outlined,
                              label: 'Marketplace',
                              onTap: () => _goToMain(3),
                              isSelected: _isRouteActive('marketplace') || _isRouteActive('portofolio'),
                              isDark: isDark,
                              isCollapsed: collapsed,
                            ),
                          if (_isCreatorUser)
                            _buildNavRow(
                              icon: Icons.calendar_today_outlined,
                              label: 'Agenda',
                              onTap: () => _goToMain(4),
                              isSelected: _isRouteActive('agenda'),
                              isDark: isDark,
                              isCollapsed: collapsed,
                            ),
                        ],
                        if (_isSchool) ...[
                          if (effectiveUser.hasInstitutionPermission('program_magang') ||
                              effectiveUser.hasInstitutionPermission('kegiatan_event') ||
                              effectiveUser.hasInstitutionPermission('mitra_industri') ||
                              effectiveUser.hasInstitutionPermission('karya_siswa')) ...[
                            if (!collapsed) ...[
                              const SizedBox(height: 18),
                              _buildSectionHeader('PENGELOLAAN INSTITUSI', isDark),
                            ] else ...[
                              const SizedBox(height: 8),
                            ],
                            if (effectiveUser.hasInstitutionPermission('program_magang'))
                              _buildNavRow(
                                icon: Icons.work_outline,
                                label: 'Program & Magang',
                                onTap: () => _pushLink('program_magang'),
                                isSelected: _isRouteActive('program_magang'),
                                isDark: isDark,
                                isCollapsed: collapsed,
                              ),
                            if (effectiveUser.hasInstitutionPermission('kegiatan_event'))
                              _buildNavRow(
                                icon: Icons.event_outlined,
                                label: 'Kegiatan & Event',
                                onTap: () => _pushLink('agenda'),
                                isSelected: _isRouteActive('agenda'),
                                isDark: isDark,
                                isCollapsed: collapsed,
                              ),
                            if (effectiveUser.hasInstitutionPermission('mitra_industri'))
                              _buildNavRow(
                                icon: Icons.diversity_3_outlined,
                                label: 'Mitra Industri & Sanggar',
                                onTap: () => _pushLink('mitra_komunitas'),
                                isSelected: _isRouteActive('mitra_komunitas'),
                                isDark: isDark,
                                isCollapsed: collapsed,
                              ),
                            if (effectiveUser.hasInstitutionPermission('karya_siswa'))
                              _buildNavRow(
                                icon: Icons.palette_outlined,
                                label: 'Karya & Portofolio Peserta',
                                onTap: () => _pushLink('karya_siswa'),
                                isSelected: _isRouteActive('karya_siswa'),
                                isDark: isDark,
                                isCollapsed: collapsed,
                              ),
                          ],
                          if (effectiveUser.hasInstitutionPermission('dokumen_institusi')) ...[
                            if (!collapsed) ...[
                              const SizedBox(height: 18),
                              _buildSectionHeader('DATA & DOKUMEN', isDark),
                            ] else ...[
                              const SizedBox(height: 8),
                            ],
                            _buildNavRow(
                              icon: Icons.folder_outlined,
                              label: 'Dokumen & MoU',
                              onTap: () => _pushLink('dokumen_instansi'),
                              isSelected: _isRouteActive('dokumen_instansi'),
                              isDark: isDark,
                              isCollapsed: collapsed,
                            ),
                          ],
                          if (!collapsed) ...[
                            const SizedBox(height: 18),
                            _buildSectionHeader('PENGATURAN', isDark),
                          ] else ...[
                            const SizedBox(height: 8),
                          ],
                          if (effectiveUser.isInstitutionAdmin)
                            _buildNavRow(
                              icon: Icons.account_balance_outlined,
                              label: 'Profil Institusi',
                              onTap: () => _pushLink('profil_instansi'),
                              isSelected: _isRouteActive('profil_instansi'),
                              isDark: isDark,
                              isCollapsed: collapsed,
                            ),
                          _buildNavRow(
                            icon: Icons.settings_outlined,
                            label: 'Pengaturan Akun',
                            onTap: () => _pushLink('pengaturan_akun'),
                            isSelected: _isRouteActive('pengaturan_akun'),
                            isDark: isDark,
                            isCollapsed: collapsed,
                          ),
                          if (effectiveUser.isInstitutionAdmin)
                            _buildNavRow(
                              icon: Icons.admin_panel_settings_outlined,
                              label: 'Tim & Hak Akses',
                              onTap: () => _pushLink('tim_hak_akses'),
                              isSelected: _isRouteActive('tim_hak_akses'),
                              isDark: isDark,
                              isCollapsed: collapsed,
                            ),
                          if (!collapsed) _buildUpgradePromoCard(isDark),
                        ] else if (_isGovernment) ...[
                          if (!collapsed) ...[
                            const SizedBox(height: 18),
                            _buildSectionHeader('PENGELOLAAN', isDark),
                          ] else ...[
                            const SizedBox(height: 8),
                          ],
                          _buildNavRow(
                            icon: Icons.campaign_outlined,
                            label: 'Peluang & Program',
                            onTap: () => _pushLink('proyek_saya'),
                            isSelected: _isRouteActive('proyek_saya'),
                            isDark: isDark,
                            isCollapsed: collapsed,
                          ),
                          _buildNavRow(
                            icon: Icons.event_outlined,
                            label: 'Kegiatan & Event',
                            onTap: () => _pushLink('agenda'),
                            isSelected: _isRouteActive('agenda'),
                            isDark: isDark,
                            isCollapsed: collapsed,
                          ),
                          _buildNavRow(
                            icon: Icons.handshake_outlined,
                            label: 'Tender & Kolaborasi',
                            onTap: () => _pushLink('tender_kolaborasi'),
                            isSelected: _isRouteActive('tender_kolaborasi'),
                            isDark: isDark,
                            isCollapsed: collapsed,
                          ),
                          _buildNavRow(
                            icon: Icons.people_outlined,
                            label: 'Daftar Kreator & Vendor',
                            onTap: () => _pushLink('explore'),
                            isSelected: _isRouteActive('explore'),
                            isDark: isDark,
                            isCollapsed: collapsed,
                          ),
                          _buildNavRow(
                            icon: Icons.diversity_3_outlined,
                            label: 'Mitra & Komunitas',
                            onTap: () => _pushLink('mitra_komunitas'),
                            isSelected: _isRouteActive('mitra_komunitas'),
                            isDark: isDark,
                            isCollapsed: collapsed,
                          ),
                          if (!collapsed) ...[
                            const SizedBox(height: 18),
                            _buildSectionHeader('PEMANTAUAN', isDark),
                          ] else ...[
                            const SizedBox(height: 8),
                          ],
                          _buildNavRow(
                            icon: Icons.summarize_outlined,
                            label: 'Laporan Kegiatan',
                            onTap: () => _pushLink('laporan'),
                            isSelected: _isRouteActive('laporan'),
                            isDark: isDark,
                            isCollapsed: collapsed,
                          ),
                          _buildNavRow(
                            icon: Icons.account_balance_outlined,
                            label: 'Realisasi Anggaran',
                            onTap: () => _pushLink('realisasi_anggaran'),
                            isSelected: _isRouteActive('realisasi_anggaran'),
                            isDark: isDark,
                            isCollapsed: collapsed,
                          ),
                          _buildNavRow(
                            icon: Icons.monitor_outlined,
                            label: 'Monitoring & Evaluasi',
                            onTap: () => _pushLink('monitoring_evaluasi'),
                            isSelected: _isRouteActive('monitoring_evaluasi'),
                            isDark: isDark,
                            isCollapsed: collapsed,
                          ),
                          if (!collapsed) ...[
                            const SizedBox(height: 18),
                            _buildSectionHeader('DATA & DOKUMEN', isDark),
                          ] else ...[
                            const SizedBox(height: 8),
                          ],
                          _buildNavRow(
                            icon: Icons.folder_outlined,
                            label: 'Dokumen Instansi',
                            onTap: () => _pushLink('dokumen_instansi'),
                            isSelected: _isRouteActive('dokumen_instansi'),
                            isDark: isDark,
                            isCollapsed: collapsed,
                          ),
                          _buildNavRow(
                            icon: Icons.campaign_outlined,
                            label: 'Pengumuman Publik',
                            onTap: () => _pushLink('pengumuman_publik'),
                            isSelected: _isRouteActive('pengumuman_publik'),
                            isDark: isDark,
                            isCollapsed: collapsed,
                          ),
                          if (!collapsed) ...[
                            const SizedBox(height: 18),
                            _buildSectionHeader('PENGATURAN', isDark),
                          ] else ...[
                            const SizedBox(height: 8),
                          ],
                          _buildNavRow(
                            icon: Icons.account_balance_outlined,
                            label: 'Profil Instansi',
                            onTap: () => _pushLink('profil_instansi'),
                            isSelected: _isRouteActive('profil_instansi'),
                            isDark: isDark,
                            isCollapsed: collapsed,
                          ),
                          _buildNavRow(
                            icon: Icons.settings_outlined,
                            label: 'Pengaturan Akun',
                            onTap: () => _pushLink('pengaturan_akun'),
                            isSelected: _isRouteActive('pengaturan_akun'),
                            isDark: isDark,
                            isCollapsed: collapsed,
                          ),
                          _buildNavRow(
                            icon: Icons.admin_panel_settings_outlined,
                            label: 'Tim & Hak Akses',
                            onTap: () => _pushLink('tim_hak_akses'),
                            isSelected: _isRouteActive('tim_hak_akses'),
                            isDark: isDark,
                            isCollapsed: collapsed,
                          ),
                          if (!collapsed) _buildUpgradePromoCard(isDark),
                        ] else if (_isCompany) ...[
                          if (!collapsed) ...[
                            const SizedBox(height: 18),
                            _buildSectionHeader('PENGELOLAAN PERUSAHAAN', isDark),
                          ] else ...[
                            const SizedBox(height: 8),
                          ],
                          _buildNavRow(
                            icon: Icons.work_outline_rounded,
                            label: 'Lowongan Kerja & Magang',
                            onTap: () => _pushLink('lowongan_magang'),
                            isSelected: _isRouteActive('lowongan_magang'),
                            isDark: isDark,
                            isCollapsed: collapsed,
                          ),
                          _buildNavRow(
                            icon: Icons.assignment_outlined,
                            label: 'Pengadaan & Tender (RFP)',
                            onTap: () => _pushLink('tender_kolaborasi'),
                            isSelected: _isRouteActive('tender_kolaborasi'),
                            isDark: isDark,
                            isCollapsed: collapsed,
                          ),
                          _buildNavRow(
                            icon: Icons.business_center_outlined,
                            label: 'Mitra & Vendor B2B',
                            onTap: () => _pushLink('mitra_komunitas'),
                            isSelected: _isRouteActive('mitra_komunitas'),
                            isDark: isDark,
                            isCollapsed: collapsed,
                          ),
                          _buildNavRow(
                            icon: Icons.verified_outlined,
                            label: 'Otorisasi PO & MoU',
                            onTap: () => _pushLink('dokumen_instansi'),
                            isSelected: _isRouteActive('dokumen_instansi'),
                            isDark: isDark,
                            isCollapsed: collapsed,
                          ),
                          _buildNavRow(
                            icon: Icons.account_balance_outlined,
                            label: 'Alokasi Anggaran & Pajak',
                            onTap: () => _pushLink('realisasi_anggaran'),
                            isSelected: _isRouteActive('realisasi_anggaran'),
                            isDark: isDark,
                            isCollapsed: collapsed,
                          ),
                          _buildNavRow(
                            icon: Icons.summarize_outlined,
                            label: 'Laporan & Audit B2B',
                            onTap: () => _pushLink('laporan'),
                            isSelected: _isRouteActive('laporan'),
                            isDark: isDark,
                            isCollapsed: collapsed,
                          ),
                          _buildNavRow(
                            icon: Icons.storefront_outlined,
                            label: 'Cari Kreator & Vendor',
                            onTap: () => _pushLink('marketplace'),
                            isSelected: _isRouteActive('marketplace'),
                            isDark: isDark,
                            isCollapsed: collapsed,
                          ),
                          if (!collapsed) ...[
                            const SizedBox(height: 18),
                            _buildSectionHeader(_isEventOrganizer ? 'MENU LAINNYA' : 'LAINNYA', isDark),
                          ] else ...[
                            const SizedBox(height: 8),
                          ],
                          if (SystemSettingsService.isWalletEnabled || widget.user.isAdmin)
                            _buildNavRow(
                              icon: Icons.payment_outlined,
                              label: 'Pembayaran',
                              onTap: () => _pushLink('pembayaran'),
                              isSelected: _isRouteActive('pembayaran'),
                              isDark: isDark,
                              isCollapsed: collapsed,
                            ),
                          _buildNavRow(
                            icon: Icons.workspace_premium_outlined,
                            label: 'Upgrade Plan / Paket',
                            onTap: () => UpgradePlanModal.show(context),
                            isSelected: false,
                            isDark: isDark,
                            isCollapsed: collapsed,
                          ),
                          _buildNavRow(
                            icon: Icons.settings_outlined,
                            label: 'Pengaturan',
                            onTap: () => _pushLink('pengaturan'),
                            isSelected: _isRouteActive('pengaturan'),
                            isDark: isDark,
                            isCollapsed: collapsed,
                          ),
                          if (!collapsed) _buildUpgradePromoCard(isDark),
                        ] else ...[
                          if (hasLayanan) ...[
                            if (!collapsed) ...[
                              const SizedBox(height: 18),
                              _buildSectionHeader(layananTitle, isDark),
                            ],
                            ...layananItems.map(
                              (entry) => _buildNavRow(
                                icon: entry.icon,
                                label: entry.label,
                                onTap: () {
                                  final key = entry.serviceKey;
                                  if (key != null && isServiceKey(key)) {
                                    _pushService(key);
                                  } else if (entry.route != null) {
                                    _pushLink(entry.route!);
                                  }
                                },
                                isSelected: _isRouteActive(entry.serviceKey ?? entry.route ?? ''),
                                isDark: isDark,
                                isCollapsed: collapsed,
                              ),
                            ),
                          ],
                          if (!collapsed) ...[
                            const SizedBox(height: 18),
                            _buildSectionHeader(_isEventOrganizer ? 'MENU LAINNYA' : 'LAINNYA', isDark),
                          ] else ...[
                            const SizedBox(height: 8),
                          ],
                          if (showKolaborasi &&
                              (SystemSettingsService.isCollaborationEnabled || widget.user.isAdmin)) ...[
                            _buildNavRow(
                              icon: Icons.handshake_outlined,
                              label: 'Kolaborasi',
                              onTap: () => _pushLink('kolaborasi'),
                              isSelected: _isRouteActive('kolaborasi'),
                              isDark: isDark,
                              isCollapsed: collapsed,
                            ),
                          ],
                          if (_isCreatorUser) ...[
                            _buildNavRow(
                              icon: Icons.calendar_month_outlined,
                              label: 'Kapasitas & Jadwal',
                              onTap: () => _pushLink('kapasitas_jadwal'),
                              isSelected: _isRouteActive('kapasitas_jadwal'),
                              isDark: isDark,
                              isCollapsed: collapsed,
                            ),
                          ],
                          _buildNavRow(
                            icon: Icons.star_border,
                            label: 'Reputasi',
                            onTap: () => _pushLink('reputasi'),
                            isSelected: _isRouteActive('reputasi'),
                            isDark: isDark,
                            isCollapsed: collapsed,
                          ),
                          if (SystemSettingsService.isWalletEnabled || widget.user.isAdmin)
                            _buildNavRow(
                              icon: Icons.payment_outlined,
                              label: 'Pembayaran',
                              onTap: () => _pushLink('pembayaran'),
                              isSelected: _isRouteActive('pembayaran'),
                              isDark: isDark,
                              isCollapsed: collapsed,
                            ),
                          _buildNavRow(
                            icon: Icons.workspace_premium_outlined,
                            label: 'Upgrade Plan / Paket',
                            onTap: () => UpgradePlanModal.show(context),
                            isSelected: false,
                            isDark: isDark,
                            isCollapsed: collapsed,
                          ),
                          _buildNavRow(
                            icon: Icons.settings_outlined,
                            label: 'Pengaturan',
                            onTap: () => _pushLink('pengaturan'),
                            isSelected: _isRouteActive('pengaturan'),
                            isDark: isDark,
                            isCollapsed: collapsed,
                          ),
                          if (!collapsed) _buildUpgradePromoCard(isDark),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),

                  // ── Bottom user card ───────────────────────────────
                  Divider(
                    height: 1,
                    thickness: 1,
                    color: isDark
                        ? const Color(0xFF2D2A3E)
                        : Colors.grey.shade200,
                  ),
                  _buildBottomUserCard(isDark, collapsed),
                ],
              ),
            ),
          ),

          // ─── Konten utama ─────────────────────────────────────────
          Expanded(child: widget.child),
        ],
      ),
    );

    return Stack(
      children: [
        layoutScaffold,
        if ((SystemSettingsService.isAiEnabled || widget.user.isAdmin) &&
            !widget.activeRoute.startsWith('eo_'))
          KreavanaAiFloatingWidget(
            hasPageFab: RoleNavigationHelper.routeHasPageFab(
              effectiveUser,
              widget.activeRoute,
            ),
            accentColor: _isCompany ? const Color(0xFF2563EB) : null,
          ),
      ],
    );
  }
}
