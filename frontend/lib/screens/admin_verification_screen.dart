import 'dart:convert';
import 'package:flutter/material.dart';
import '../app/theme.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../services/admin_service.dart';
import '../widgets/app_sweet_alert.dart';
import '../widgets/app_breadcrumbs.dart';
import '../widgets/skeleton_box.dart';

class AdminVerificationScreen extends StatefulWidget {
  const AdminVerificationScreen({super.key});

  @override
  State<AdminVerificationScreen> createState() =>
      _AdminVerificationScreenState();
}
class _AdminVerificationScreenState extends State<AdminVerificationScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = false;
  List<CreatorApplication> _pendingApps = [];
  List<CreatorApplication> _approvedApps = [];
  List<CreatorApplication> _rejectedApps = [];
  String _typeFilter = 'all'; // 'all', 'client', 'creator'
  List<Map<String, dynamic>> _creatorPackages = [];
  String _packageTypeFilter = 'Semua';
  String _packageStatusFilter = 'Semua';

  final _rejectNoteController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadApplications();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _rejectNoteController.dispose();
    super.dispose();
  }

  Future<void> _loadApplications() async {
    setState(() => _isLoading = true);
    try {
      final pApps = await AdminService.getApplications(status: 'pending');
      final aApps = await AdminService.getApplications(status: 'approved');
      final rApps = await AdminService.getApplications(status: 'rejected');
      final creatorPackages = await AdminService.getCreatorServices();

      if (mounted) {
        setState(() {
          _pendingApps = pApps;
          _approvedApps = aApps;
          _rejectedApps = rApps;
          _creatorPackages = creatorPackages;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  List<CreatorApplication> _filterApps(List<CreatorApplication> apps) {
    if (_typeFilter == 'client') {
      return apps.where((a) => a.type == 'client_verification').toList();
    } else if (_typeFilter == 'creator') {
      return apps.where((a) => a.type != 'client_verification').toList();
    }
    return apps;
  }

  void _handleApprove(CreatorApplication app) async {
    final id = app.id;
    if (id == null) return;
    setState(() => _isLoading = true);
    final result = await AdminService.approveApplication(id);
    if (mounted) {
      setState(() => _isLoading = false);
      final isSuccess = result['success'] == true || result['status'] == true;
      if (isSuccess) {
        final successMsg = app.type == 'client_verification'
            ? 'Verifikasi KTP Klien berhasil disetujui. Akun kini memiliki Centang Biru!'
            : 'Pengajuan kreator berhasil disetujui. Akun telah ditingkatkan ke status Kreator!';

        // Realtime removal from pending list immediately so it disappears without manual refresh!
        setState(() {
          _pendingApps.removeWhere((a) => a.id == id);
          _approvedApps.insert(
            0,
            app.copyWith(
              status: 'approved',
              adminNote: 'Disetujui oleh Admin.',
            ),
          );
        });

        // Tampilkan popup SweetAlert di sebelah kanan atas
        AppSweetAlert.success(
          context,
          successMsg,
          title: 'Berhasil Disetujui',
        );

        _loadApplications();
      } else {
        AppSweetAlert.error(
          context,
          result['message'] ?? 'Gagal menyetujui pengajuan.',
          title: 'Gagal Menyetujui',
        );
      }
    }
  }

  void _showRejectDialog(CreatorApplication app) {
    final id = app.id;
    if (id == null) return;
    _rejectNoteController.clear();
    final isClient = app.type == 'client_verification';

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isClient ? 'Tolak Verifikasi KTP Klien' : 'Tolak Pengajuan Kreator'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isClient
                  ? 'Berikan alasan mengapa verifikasi KTP ini ditolak (misal: foto buram, NIK tidak sesuai):'
                  : 'Berikan alasan mengapa pengajuan kreator ini ditolak:',
              style: const TextStyle(fontSize: 13, color: Colors.grey),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _rejectNoteController,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: isClient
                    ? 'Misal: Foto KTP terpotong atau teks NIK tidak terbaca jelas...'
                    : 'Misal: Link portofolio tidak aktif atau data tidak valid...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () {
              final note = _rejectNoteController.text.trim();
              if (note.isEmpty) {
                _showError('Alasan penolakan wajib diisi!');
                return;
              }
              Navigator.pop(context);
              _handleReject(app, note);
            },
            child: const Text('Tolak', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _handleReject(CreatorApplication app, String note) async {
    final id = app.id;
    if (id == null) return;
    setState(() => _isLoading = true);
    final result = await AdminService.rejectApplication(id, note);
    if (mounted) {
      setState(() => _isLoading = false);
      final isSuccess = result['success'] == true || result['status'] == true;
      if (isSuccess) {
        final rejectMsg = app.type == 'client_verification'
            ? 'Verifikasi KTP Klien berhasil ditolak.'
            : 'Pengajuan kreator berhasil ditolak.';

        // Realtime removal from pending list immediately so it disappears without manual refresh!
        setState(() {
          _pendingApps.removeWhere((a) => a.id == id);
          _rejectedApps.insert(
            0,
            app.copyWith(
              status: 'rejected',
              adminNote: note,
            ),
          );
        });

        // Tampilkan popup SweetAlert di sebelah kanan atas
        AppSweetAlert.warning(
          context,
          rejectMsg,
          title: 'Pengajuan Ditolak',
        );

        _loadApplications();
      } else {
        AppSweetAlert.error(
          context,
          result['message'] ?? 'Gagal menolak pengajuan.',
          title: 'Gagal Menolak',
        );
      }
    }
  }

  void _showFlagFraudDialog(CreatorApplication app) {
    final reasonCtrl = TextEditingController();
    bool suspendUser = true;

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Tandai Dokumen Palsu & Blacklist'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Tindakan ini akan menolak pengajuan, memasukkan hash NIK/NIB ke daftar hitam permanen (Identity Blacklist), dan dapat membekukan akun pengguna.',
                style: TextStyle(fontSize: 12.5, color: Colors.red),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonCtrl,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: 'Jelaskan temuan pemalsuan dokumen (min. 10 karakter)...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                value: suspendUser,
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Bekukan (Suspend) akun pengguna secara otomatis',
                  style: TextStyle(fontSize: 12.5),
                ),
                onChanged: (v) => setDialogState(() => suspendUser = v ?? true),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade900,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                final reason = reasonCtrl.text.trim();
                if (reason.length < 10) {
                  _showError('Alasan pemalsuan minimal 10 karakter.');
                  return;
                }
                Navigator.pop(dialogCtx);
                _handleFlagFraud(app, reason, suspendUser);
              },
              child: const Text('Blacklist & Tolak'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleFlagFraud(
    CreatorApplication app,
    String reason,
    bool suspendUser,
  ) async {
    final id = app.id;
    if (id == null) return;
    setState(() => _isLoading = true);
    final result = await AdminService.flagDocumentFraud(
      id,
      reason,
      suspendUser: suspendUser,
    );
    if (!mounted) return;
    setState(() => _isLoading = false);
    final isSuccess = result['success'] == true || result['status'] == true;
    if (isSuccess) {
      setState(() {
        _pendingApps.removeWhere((a) => a.id == id);
        _rejectedApps.insert(
          0,
          app.copyWith(status: 'rejected', adminNote: '[FRAUD/BLACKLIST] $reason'),
        );
      });
      AppSweetAlert.warning(
        context,
        result['message']?.toString() ??
            'Dokumen ditandai palsu & identitas masuk blacklist permanen.',
        title: 'Blacklist Aktif',
      );
      _loadApplications();
    } else {
      AppSweetAlert.error(
        context,
        result['message']?.toString() ?? 'Gagal memproses blacklist dokumen.',
        title: 'Gagal',
      );
    }
  }

  void _showError(String msg) {
    AppSweetAlert.error(
      context,
      msg,
      title: 'Perhatian',
    );
  }

  Widget _buildApplicationCard(
    CreatorApplication app, {
    bool showActions = false,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isClient = app.type == 'client_verification';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.cardBg : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isClient
              ? Colors.blue.withValues(alpha: 0.3)
              : (isDark ? AppTheme.inputBorder : Colors.grey.shade200),
          width: isClient ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: (isClient
                        ? Colors.blue
                        : theme.colorScheme.primary)
                    .withValues(alpha: 0.12),
                child: Icon(
                  isClient
                      ? Icons.verified_user_rounded
                      : Icons.palette_rounded,
                  color: isClient
                      ? Colors.blue.shade700
                      : Colors.teal.shade700,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: isClient
                                ? Colors.blue.shade50
                                : Colors.teal.shade50,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: isClient
                                  ? Colors.blue.shade300
                                  : Colors.teal.shade300,
                            ),
                          ),
                          child: Text(
                            isClient
                                ? '🔵 VERIFIKASI KLIEN (KTP)'
                                : '🟢 UPGRADE KREATOR (${app.subRoleCategory.toUpperCase()})',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: isClient
                                  ? Colors.blue.shade800
                                  : Colors.teal.shade800,
                            ),
                          ),
                        ),
                        if (app.reusedKtp) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.purple.shade50,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: Colors.purple.shade200),
                            ),
                            child: Text(
                              'KTP TERSIMPAN',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                                color: Colors.purple.shade700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      app.fullNameKtp ?? app.userName ?? 'Pengguna (ID: ${app.userId?.substring(0, 8) ?? '-'})',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    if (app.userEmail != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        app.userEmail!,
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? Colors.white60 : Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: app.status == 'approved'
                      ? Colors.green.shade100.withValues(alpha: 0.8)
                      : (app.status == 'rejected'
                            ? Colors.red.shade100.withValues(alpha: 0.8)
                            : Colors.orange.shade100.withValues(alpha: 0.8)),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  app.status.toUpperCase(),
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    color: app.status == 'approved'
                        ? Colors.green.shade800
                        : (app.status == 'rejected'
                              ? Colors.red.shade800
                              : Colors.orange.shade800),
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 24),
          if (isClient) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue.shade50.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue.shade200),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    size: 18,
                    color: Colors.blue.shade800,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Permohonan verifikasi KTP Klien. Setelah disetujui, akun tetap berstatus Klien (User) dengan centang biru 🔵 dan dapat membuat kebutuhan proyek baru.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.blue.shade900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            Text(
              'Keahlian & Deskripsi:',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              app.skillDescription,
              style: const TextStyle(fontSize: 13, height: 1.3),
            ),
            const SizedBox(height: 12),
            Text(
              'Link Portofolio:',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              app.portfolioLink ?? 'Tidak dicantumkan',
              style: TextStyle(
                fontSize: 12,
                color: app.portfolioLink != null
                    ? Colors.blue.shade600
                    : Colors.grey,
                decoration: app.portfolioLink != null
                    ? TextDecoration.underline
                    : null,
              ),
            ),
            if (app.experience != null && app.experience!.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'Pengalaman Kerja:',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                app.experience!,
                style: const TextStyle(fontSize: 12, height: 1.3),
              ),
            ],
          ],
          if (app.nibNumber != null && app.nibNumber!.isNotEmpty) ...[
            const Divider(height: 24),
            Row(
              children: [
                Icon(Icons.business, size: 18, color: Colors.indigo.shade700),
                const SizedBox(width: 8),
                const Text(
                  'Dokumen Legalitas Usaha (NIB)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Nomor Induk Berusaha (NIB): ${app.nibNumber}',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            if (app.nibFileUrl != null && app.nibFileUrl!.isNotEmpty) ...[
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () => _showImageDialog(app.nibFileUrl!, 'Dokumen NIB'),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: _buildPhotoPreview(app.nibFileUrl!, height: 120),
                ),
              ),
            ],
          ],
          if (app.nik != null && app.nik!.isNotEmpty) ...[
            const Divider(height: 24),
            Row(
              children: [
                Icon(Icons.badge, size: 18, color: Colors.teal.shade700),
                const SizedBox(width: 8),
                Text(
                  app.reusedKtp
                      ? 'Verifikasi KTP (Riwayat Tersimpan)'
                      : 'Verifikasi KTP',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? Colors.grey.shade900 : Colors.grey.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isDark ? AppTheme.inputBorder : Colors.grey.shade200,
                ),
              ),
              child: Column(
                children: [
                  _buildDataRow('NIK', app.nik!),
                  _buildDataRow('Nama Lengkap', app.fullNameKtp ?? '-'),
                  if (app.birthPlace != null || app.birthDate != null)
                    _buildDataRow(
                      'Tempat, Tgl Lahir',
                      '${app.birthPlace ?? '-'}, ${app.birthDate ?? '-'}',
                    ),
                  if (app.addressKtp != null)
                    _buildDataRow('Alamat KTP', app.addressKtp!),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                if (app.ktpPhotoUrl != null && app.ktpPhotoUrl!.isNotEmpty)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Foto KTP:',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        GestureDetector(
                          onTap: () => _showImageDialog(app.ktpPhotoUrl!, 'Foto KTP'),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: _buildPhotoPreview(app.ktpPhotoUrl!, height: 120),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (app.ktpPhotoUrl != null &&
                    app.selfiePhotoUrl != null &&
                    app.selfiePhotoUrl!.isNotEmpty)
                  const SizedBox(width: 12),
                if (app.selfiePhotoUrl != null &&
                    app.selfiePhotoUrl!.isNotEmpty)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Foto Selfie + KTP:',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        GestureDetector(
                          onTap: () => _showImageDialog(
                            app.selfiePhotoUrl!,
                            'Foto Selfie + KTP',
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: _buildPhotoPreview(app.selfiePhotoUrl!, height: 120),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
          if (app.adminNote != null && app.adminNote!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isDark ? Colors.grey.shade900 : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Catatan Admin: ${app.adminNote}',
                style: const TextStyle(
                  fontSize: 11,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          ],
          if (showActions) ...[
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 10,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _showFlagFraudDialog(app),
                  icon: const Icon(Icons.gpp_bad_rounded, size: 16),
                  label: const Text('Palsu & Blacklist'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red.shade900,
                    side: BorderSide(color: Colors.red.shade900),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                OutlinedButton(
                  onPressed: () => _showRejectDialog(app),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    side: const BorderSide(color: Colors.red),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text('Tolak'),
                ),
                ElevatedButton(
                  onPressed: () => _handleApprove(app),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text('Setujui'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDataRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoPreview(
    String rawUrl, {
    double? height,
    BoxFit fit = BoxFit.cover,
  }) {
    if (rawUrl.startsWith('data:image')) {
      try {
        final commaIdx = rawUrl.indexOf(',');
        final b64 = commaIdx != -1 ? rawUrl.substring(commaIdx + 1) : rawUrl;
        final bytes = base64Decode(b64.trim().replaceAll('\n', '').replaceAll('\r', ''));
        return Image.memory(
          bytes,
          height: height,
          width: double.infinity,
          fit: fit,
          errorBuilder: (_, _, _) => _buildImageErrorBox(height: height),
        );
      } catch (e) {
        debugPrint('Base64 image decode error: $e');
        return _buildImageErrorBox(height: height);
      }
    }

    final resolved = ApiService.resolveAssetUrl(rawUrl);
    return Image.network(
      resolved,
      height: height,
      width: double.infinity,
      fit: fit,
      errorBuilder: (_, _, _) => _buildImageErrorBox(height: height),
    );
  }

  Widget _buildImageErrorBox({double? height}) {
    return Container(
      height: height ?? 120,
      width: double.infinity,
      color: Colors.grey.shade200,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.broken_image_outlined, size: 28, color: Colors.grey.shade500),
            const SizedBox(height: 4),
            Text(
              'Gagal memuat foto',
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showImageDialog(String imageUrl, String title) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            InteractiveViewer(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: _buildPhotoPreview(imageUrl, fit: BoxFit.contain),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close, color: Colors.white, size: 28),
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChips(List<CreatorApplication> apps) {
    final clientCount = apps.where((a) => a.type == 'client_verification').length;
    final creatorCount = apps.where((a) => a.type != 'client_verification').length;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _buildFilterChip(
              label: 'Semua (${apps.length})',
              isSelected: _typeFilter == 'all',
              isDark: isDark,
              onTap: () => setState(() => _typeFilter = 'all'),
            ),
            const SizedBox(width: 8),
            _buildFilterChip(
              label: '🔵 Verifikasi Klien ($clientCount)',
              isSelected: _typeFilter == 'client',
              isDark: isDark,
              onTap: () => setState(() => _typeFilter = 'client'),
            ),
            const SizedBox(width: 8),
            _buildFilterChip(
              label: '🟢 Upgrade Kreator ($creatorCount)',
              isSelected: _typeFilter == 'creator',
              isDark: isDark,
              onTap: () => setState(() => _typeFilter = 'creator'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required bool isSelected,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected
              ? AppTheme.primaryPurple
              : (isDark ? const Color(0xFF1E1C2B) : Colors.grey.shade100),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? AppTheme.primaryPurple
                : (isDark ? AppTheme.inputBorder : Colors.grey.shade300),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
            color: isSelected
                ? Colors.white
                : (isDark ? Colors.white70 : Colors.grey.shade800),
          ),
        ),
      ),
    );
  }

  Widget _buildAppList(
    List<CreatorApplication> apps, {
    bool showActions = false,
    String emptyMessage = 'Tidak ada pengajuan dalam daftar ini.',
  }) {
    final filtered = _filterApps(apps);

    return Column(
      children: [
        _buildFilterChips(apps),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.inbox_outlined, color: Colors.grey.shade400, size: 64),
                        const SizedBox(height: 12),
                        Text(
                          _typeFilter == 'all'
                              ? emptyMessage
                              : 'Tidak ada pengajuan untuk kategori ini.',
                          style: const TextStyle(color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  itemCount: filtered.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 16),
                  itemBuilder: (context, index) =>
                      _buildApplicationCard(filtered[index], showActions: showActions),
                ),
        ),
      ],
    );
  }

  Future<void> _approvePackage(String id) async {
    setState(() => _isLoading = true);
    final result = await AdminService.approveCreatorService(id);
    if (!mounted) return;
    setState(() => _isLoading = false);
    if (result['status'] == true) {
      AppSweetAlert.success(
        context,
        'Paket disetujui dan sekarang tampil di publik.',
        title: 'Paket Disetujui',
      );
      _loadApplications();
    } else {
      _showError(result['message']?.toString() ?? 'Gagal menyetujui paket.');
    }
  }

  void _showRejectPackageDialog(String id) {
    _rejectNoteController.clear();
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Tolak Paket Event'),
        content: TextField(
          controller: _rejectNoteController,
          autofocus: true,
          minLines: 2,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Alasan penolakan',
            hintText: 'Jelaskan perbaikan yang perlu dilakukan EO',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              final note = _rejectNoteController.text.trim();
              if (note.length < 3) {
                _showError('Alasan penolakan minimal 3 karakter.');
                return;
              }
              Navigator.pop(dialogContext);
              _rejectPackage(id, note);
            },
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            child: const Text('Tolak Paket'),
          ),
        ],
      ),
    );
  }

  Future<void> _rejectPackage(String id, String note) async {
    setState(() => _isLoading = true);
    final result = await AdminService.rejectCreatorService(id, note);
    if (!mounted) return;
    setState(() => _isLoading = false);
    if (result['status'] == true) {
      AppSweetAlert.warning(
        context,
        'Paket ditolak. Catatan dikirim ke pemilik.',
        title: 'Paket Ditolak',
      );
      _loadApplications();
    } else {
      _showError(result['message']?.toString() ?? 'Gagal menolak paket.');
    }
  }

  Widget _buildPackageReviewCard(
    Map<String, dynamic> package, {
    bool showActions = true,
  }) {
    final creator = package['creator'] is Map
        ? Map<String, dynamic>.from(package['creator'] as Map)
        : <String, dynamic>{};
    final rawImageUrl = (package['thumbnail_url']?.toString() ?? '').trim();
    final hasImage = rawImageUrl.isNotEmpty && rawImageUrl != 'null';
    final status = package['status']?.toString() ?? 'pending';
    final packageType = package['package_type']?.toString() ?? 'Paket Creator';
    final creatorRole = creator['sub_role']?.toString() ?? '';
    final creatorName = creator['name']?.toString() ?? 'Tidak diketahui';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                onTap: () => _showPackageDetailDialog(package),
                borderRadius: BorderRadius.circular(8),
                child: hasImage
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Stack(
                          children: [
                            SizedBox(
                              width: 96,
                              height: 76,
                              child: _buildPhotoPreview(
                                rawImageUrl,
                                height: 76,
                                fit: BoxFit.cover,
                              ),
                            ),
                            Positioned(
                              right: 4,
                              bottom: 4,
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.65),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Icon(
                                  Icons.zoom_in,
                                  size: 13,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    : _packageThumbnailPlaceholder(),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      package['title']?.toString() ?? 'Paket Event',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_packageTypeLabel(packageType)} • ${_creatorRoleLabel(creatorRole)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Creator: $creatorName',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Rp ${package['price'] ?? '0'}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              _packageStatusBadge(status),
            ],
          ),
          if ((package['description']?.toString() ?? '').isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              package['description'].toString(),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          if ((package['review_note']?.toString() ?? '').isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Catatan admin: ${package['review_note']}',
              style: TextStyle(color: Colors.red.shade700, fontSize: 12),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              OutlinedButton.icon(
                onPressed: () => _showPackageDetailDialog(package),
                icon: const Icon(Icons.visibility_outlined, size: 16),
                label: const Text('Lihat Detail'),
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                ),
              ),
              if (showActions)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OutlinedButton(
                      onPressed: () =>
                          _showRejectPackageDialog(package['id'].toString()),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      ),
                      child: const Text('Tolak'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: () => _approvePackage(package['id'].toString()),
                      icon: const Icon(Icons.check, size: 16),
                      label: const Text('Setujui & Publikasikan'),
                      style: FilledButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }

  void _showPackageDetailDialog(Map<String, dynamic> package) {
    final creator = package['creator'] is Map
        ? Map<String, dynamic>.from(package['creator'] as Map)
        : <String, dynamic>{};
    final rawImageUrl = (package['thumbnail_url']?.toString() ?? '').trim();
    final hasImage = rawImageUrl.isNotEmpty && rawImageUrl != 'null';
    final status = package['status']?.toString() ?? 'pending';
    final packageType = package['package_type']?.toString() ?? 'Paket Creator';
    final creatorRole = creator['sub_role']?.toString() ?? '';
    final creatorName = creator['name']?.toString() ?? 'Tidak diketahui';
    final creatorUsername = creator['username']?.toString() ?? '';
    final creatorEmail = creator['email']?.toString() ?? '-';
    final creatorAvatar = creator['avatar_url']?.toString() ?? '';
    final isPending = status == 'pending';
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showDialog(
      context: context,
      builder: (dialogCtx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680, maxHeight: 780),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Theme.of(context).primaryColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.inventory_2_outlined,
                        color: Theme.of(context).primaryColor,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Detail Paket Kreator',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Informasi lengkap paket layanan kreator',
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _packageStatusBadge(status),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(Icons.close),
                      tooltip: 'Tutup',
                      onPressed: () => Navigator.pop(dialogCtx),
                    ),
                  ],
                ),
              ),

              // Scrollable Body
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Image Preview
                      if (hasImage) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Stack(
                            children: [
                              Container(
                                width: double.infinity,
                                height: 260,
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: _buildPhotoPreview(
                                  rawImageUrl,
                                  height: 260,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              Positioned(
                                right: 12,
                                bottom: 12,
                                child: FilledButton.tonalIcon(
                                  onPressed: () => _showImageDialog(
                                    rawImageUrl,
                                    package['title']?.toString() ?? 'Thumbnail Paket',
                                  ),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.black.withValues(alpha: 0.65),
                                    foregroundColor: Colors.white,
                                  ),
                                  icon: const Icon(Icons.zoom_in, size: 18),
                                  label: const Text('Perbesar Foto'),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                      ] else ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
                          decoration: BoxDecoration(
                            color: isDark ? Colors.grey.shade900 : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isDark ? Colors.grey.shade800 : Colors.grey.shade300,
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.image_not_supported_outlined,
                                  size: 48, color: Colors.grey.shade400),
                              const SizedBox(height: 8),
                              Text(
                                'Kreator tidak mengunggah gambar thumbnail untuk paket ini.',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                      ],

                      // Title & Badges
                      Text(
                        package['title']?.toString() ?? 'Paket Kreator',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Theme.of(context).primaryColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              _packageTypeLabel(packageType),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Theme.of(context).primaryColor,
                              ),
                            ),
                          ),
                          if (creatorRole.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.blue.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                _creatorRoleLabel(creatorRole),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.blue,
                                ),
                              ),
                            ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.grey.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Kategori: ${package['category'] ?? '-'}',
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark ? Colors.grey.shade300 : Colors.grey.shade700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Price & Duration Banner
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Theme.of(context).primaryColor.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Theme.of(context).primaryColor.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Harga Layanan',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Rp ${package['price'] ?? '0'}',
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    color: Theme.of(context).primaryColor,
                                  ),
                                ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  'Estimasi Pengerjaan',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    const Icon(Icons.schedule, size: 16, color: Colors.grey),
                                    const SizedBox(width: 4),
                                    Text(
                                      package['duration_info']?.toString() ?? 'Fleksibel',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Creator Info Section
                      const Text(
                        'Informasi Kreator',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.grey.shade900 : Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
                          ),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 26,
                              backgroundColor: Theme.of(context).primaryColor.withValues(alpha: 0.2),
                              backgroundImage: creatorAvatar.isNotEmpty
                                  ? NetworkImage(ApiService.resolveAssetUrl(creatorAvatar))
                                  : null,
                              child: creatorAvatar.isEmpty
                                  ? Text(
                                      creatorName.isNotEmpty ? creatorName[0].toUpperCase() : 'C',
                                      style: TextStyle(
                                        color: Theme.of(context).primaryColor,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 18,
                                      ),
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    creatorName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                    ),
                                  ),
                                  if (creatorUsername.isNotEmpty)
                                    Text(
                                      '@$creatorUsername',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                                      ),
                                    ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Icon(Icons.email_outlined,
                                          size: 14,
                                          color: isDark ? Colors.grey.shade400 : Colors.grey.shade600),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          creatorEmail,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Description Section
                      const Text(
                        'Deskripsi Layanan & Paket',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.grey.shade900 : Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
                          ),
                        ),
                        child: Text(
                          (package['description']?.toString() ?? '').isNotEmpty
                              ? package['description'].toString()
                              : 'Tidak ada deskripsi detail untuk paket ini.',
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.5,
                            color: isDark ? Colors.grey.shade200 : Colors.grey.shade800,
                          ),
                        ),
                      ),

                      // Rejection Alert Note (if any)
                      if ((package['review_note']?.toString() ?? '').isNotEmpty) ...[
                        const SizedBox(height: 20),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.red.shade200),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.error_outline, color: Colors.red.shade700, size: 20),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Catatan Penolakan Admin:',
                                      style: TextStyle(
                                        color: Colors.red.shade900,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      package['review_note'].toString(),
                                      style: TextStyle(
                                        color: Colors.red.shade800,
                                        fontSize: 12,
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              // Footer Actions
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
                    ),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogCtx),
                      child: const Text('Tutup'),
                    ),
                    if (isPending) ...[
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () {
                              Navigator.pop(dialogCtx);
                              _showRejectPackageDialog(package['id'].toString());
                            },
                            icon: const Icon(Icons.close, size: 16),
                            style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                            label: const Text('Tolak'),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.icon(
                            onPressed: () {
                              Navigator.pop(dialogCtx);
                              _approvePackage(package['id'].toString());
                            },
                            icon: const Icon(Icons.check, size: 16),
                            label: const Text('Setujui & Publikasikan'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _packageThumbnailPlaceholder() {
    return Container(
      width: 96,
      height: 76,
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.image_outlined, color: Colors.grey.shade400, size: 26),
          const SizedBox(height: 2),
          Text(
            'Tanpa Foto',
            style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
          ),
        ],
      ),
    );
  }

  String _packageTypeLabel(String type) {
    const labels = {
      'foto_paket': 'Paket Fotografi',
      'video_paket': 'Paket Videografi',
      'mua_paket': 'Paket Makeup Artist',
      'wo_paket': 'Paket Wedding Organizer',
      'eo_paket': 'Paket Event Organizer',
      'desain_paket': 'Paket Desain',
      'drone_paket': 'Paket Drone',
      'konten_paket': 'Paket Konten',
    };
    return labels[type] ?? type.replaceAll('_', ' ');
  }

  static const List<String> _supportedPackageTypes = [
    'foto_paket',
    'video_paket',
    'mua_paket',
    'wo_paket',
    'eo_paket',
    'desain_paket',
    'drone_paket',
    'konten_paket',
  ];

  String _packageTypeFor(Map<String, dynamic> package) {
    final storedType = package['package_type']?.toString().trim() ?? '';
    if (storedType.isNotEmpty) return storedType;

    if (package['category'] == 'eo_event_package') return 'eo_paket';

    final creator = package['creator'] is Map
        ? Map<String, dynamic>.from(package['creator'] as Map)
        : <String, dynamic>{};
    return switch (creator['sub_role']?.toString()) {
      'photographer' || 'fotografer' => 'foto_paket',
      'videographer' || 'videografer' => 'video_paket',
      'makeup_artist' || 'mua' => 'mua_paket',
      'wedding_organizer' || 'wo' => 'wo_paket',
      'event_organizer' || 'eo' => 'eo_paket',
      'desainer' || 'designer' => 'desain_paket',
      'drone_pilot' || 'drone' || 'pilot_drone' => 'drone_paket',
      'content_creator' || 'konten_kreator' || 'ugc' => 'konten_paket',
      _ => '',
    };
  }

  String _creatorRoleLabel(String role) {
    const labels = {
      'photographer': 'Fotografer',
      'videographer': 'Videografer',
      'makeup_artist': 'Makeup Artist',
      'wedding_organizer': 'Wedding Organizer',
      'event_organizer': 'Event Organizer',
      'desainer': 'Desainer',
      'drone_pilot': 'Pilot Drone',
      'content_creator': 'Konten Kreator',
    };
    return labels[role] ?? role.replaceAll('_', ' ');
  }

  Widget _packageStatusBadge(String status) {
    final isApproved = status == 'active';
    final isRejected = status == 'rejected';
    final color = isApproved
        ? Colors.green
        : isRejected
        ? Colors.red
        : Colors.orange;
    final label = isApproved
        ? 'Tayang'
        : isRejected
        ? 'Ditolak'
        : 'Pending';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color.shade700,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildPackageReviewList() {
    final packageTypes = {
      ..._supportedPackageTypes,
      ..._creatorPackages.map(_packageTypeFor).where((type) => type.isNotEmpty),
    }.toList()..sort();
    final filteredPackages = _creatorPackages.where((package) {
      final type = _packageTypeFor(package);
      final status = package['status']?.toString() ?? 'pending';
      final matchesType =
          _packageTypeFilter == 'Semua' || type == _packageTypeFilter;
      final matchesStatus =
          _packageStatusFilter == 'Semua' || status == _packageStatusFilter;
      return matchesType && matchesStatus;
    }).toList();

    if (_creatorPackages.isEmpty) {
      return const Center(
        child: Text('Belum ada pengajuan paket dari creator.'),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final typeFilter = DropdownButtonFormField<String>(
                initialValue: _packageTypeFilter,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Jenis Paket',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: [
                  const DropdownMenuItem(
                    value: 'Semua',
                    child: Text('Semua jenis'),
                  ),
                  ...packageTypes.map(
                    (type) => DropdownMenuItem(
                      value: type,
                      child: Text(
                        _packageTypeLabel(type),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
                onChanged: (value) =>
                    setState(() => _packageTypeFilter = value ?? 'Semua'),
              );
              final statusFilter = DropdownButtonFormField<String>(
                initialValue: _packageStatusFilter,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Status',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: const [
                  DropdownMenuItem(value: 'Semua', child: Text('Semua status')),
                  DropdownMenuItem(
                    value: 'pending',
                    child: Text('Menunggu Review'),
                  ),
                  DropdownMenuItem(
                    value: 'active',
                    child: Text('Tayang Publik'),
                  ),
                  DropdownMenuItem(value: 'rejected', child: Text('Ditolak')),
                ],
                onChanged: (value) =>
                    setState(() => _packageStatusFilter = value ?? 'Semua'),
              );

              if (constraints.maxWidth < 600) {
                return Column(
                  children: [
                    typeFilter,
                    const SizedBox(height: 8),
                    statusFilter,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: typeFilter),
                  const SizedBox(width: 12),
                  Expanded(child: statusFilter),
                ],
              );
            },
          ),
        ),
        Expanded(
          child: filteredPackages.isEmpty
              ? Center(
                  child: Text(
                    'Tidak ada paket yang cocok dengan filter.',
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                )
              : ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  itemCount: filteredPackages.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final package = filteredPackages[index];
                    return _buildPackageReviewCard(
                      package,
                      showActions: package['status'] == 'pending',
                    );
                  },
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 900;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: (!isDesktop && Navigator.canPop(context))
          ? AppBar(
              automaticallyImplyLeading: true,
              elevation: 0,
              backgroundColor: Colors.transparent,
            )
          : null,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            color: Theme.of(context).cardColor,
            padding: EdgeInsets.fromLTRB(
              isDesktop ? 32 : 16,
              isDesktop ? 24 : 16,
              isDesktop ? 32 : 16,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppBreadcrumbs(
                  padding: const EdgeInsets.only(bottom: 12),
                  items: [
                    BreadcrumbItem(
                      label: 'Dasbor Admin',
                      icon: Icons.admin_panel_settings_rounded,
                      onTap: () {
                        if (Navigator.canPop(context)) {
                          Navigator.pop(context);
                        }
                      },
                    ),
                    const BreadcrumbItem(
                      label: 'Verifikasi Akun',
                      icon: Icons.verified_user_rounded,
                    ),
                  ],
                ),
                const Text(
                  'Verifikasi Akun & Identitas',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Kelola verifikasi KTP Klien (Centang Biru) dan Upgrade Kreator (Centang Hijau)',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? Colors.white60 : Colors.grey.shade600,
                    fontWeight: FontWeight.normal,
                  ),
                ),
                const SizedBox(height: 16),
                TabBar(
                  controller: _tabController,
                  isScrollable: true,
                  labelStyle: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                  tabs: [
                    Tab(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text('Pending'),
                          if (_pendingApps.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Badge.count(count: _pendingApps.length),
                          ],
                        ],
                      ),
                    ),
                    const Tab(text: 'Disetujui'),
                    const Tab(text: 'Ditolak'),
                    Tab(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text('Paket Creator'),
                          if (_creatorPackages
                              .where((package) => package['status'] == 'pending')
                              .isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Badge.count(
                              count: _creatorPackages
                                  .where((package) => package['status'] == 'pending')
                                  .length,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Divider(
            height: 1,
            thickness: 1,
            color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
          ),
          Expanded(
            child: _isLoading &&
                    _pendingApps.isEmpty &&
                    _approvedApps.isEmpty &&
                    _creatorPackages.isEmpty
                ? ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: 4,
                    itemBuilder: (context, index) => const AdminAppSkeleton(),
                  )
                : TabBarView(
                    controller: _tabController,
                    children: [
                      _buildAppList(_pendingApps, showActions: true),
                      _buildAppList(_approvedApps),
                      _buildAppList(_rejectedApps),
                      _buildPackageReviewList(),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
