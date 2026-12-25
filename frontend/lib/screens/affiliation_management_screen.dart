import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../features/auth/services/auth_service.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../services/app_router.dart';
import '../services/profile_service.dart';
import '../widgets/app_pagination_bar.dart';

class AffiliationManagementScreen extends StatefulWidget {
  final UserModel user;
  final ValueChanged<UserModel>? onUserUpdated;

  const AffiliationManagementScreen({
    super.key,
    required this.user,
    this.onUserUpdated,
  });

  @override
  State<AffiliationManagementScreen> createState() =>
      _AffiliationManagementScreenState();
}

class _AffiliationManagementScreenState
    extends State<AffiliationManagementScreen> {
  late UserModel _user;
  final TextEditingController _codeController = TextEditingController();
  bool _isLoading = true;
  bool _isBusy = false;
  String? _lookupInfo;
  String? _error;
  String? _notice;

  // Organization state
  Map<String, dynamic>? _reputation;
  List<Map<String, dynamic>> _affiliates = [];
  int _currentPage = 1;
  int _totalItems = 0;
  final int _perPage = 10;
  bool _allowMemberUnlink = true;

  @override
  void initState() {
    super.initState();
    _user = widget.user;
    _allowMemberUnlink = _user.allowMemberUnlink ?? true;
    _loadData();
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _refreshProfile() async {
    final res = await ProfileService.getProfile();
    if (!mounted) return;
    if (res['status'] == true && res['data'] is Map) {
      final userData = Map<String, dynamic>.from(res['data'] as Map);
      final updated = UserModel.fromJson(userData);
      await AuthService.saveUserData(userData);
      currentUserNotifier.value = updated;
      widget.onUserUpdated?.call(updated);
      setState(() {
        _user = updated;
        if (updated.allowMemberUnlink != null) {
          _allowMemberUnlink = updated.allowMemberUnlink!;
        }
      });
    }
  }

  Future<void> _loadData({int page = 1}) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    await _refreshProfile();
    if (!mounted) return;

    if (_user.isOrganization && _user.id != null) {
      final results = await Future.wait([
        ApiService.get(
          'institutions/${Uri.encodeComponent(_user.id!)}/reputation?top_limit=10',
        ),
        ProfileService.getAffiliates(page: page, perPage: _perPage),
      ]);

      if (!mounted) return;

      final repRes = results[0];
      final affRes = results[1];

      setState(() {
        if (repRes['status'] == true && repRes['data'] is Map) {
          _reputation = Map<String, dynamic>.from(repRes['data'] as Map);
        }
        if (affRes['status'] == true && affRes['data'] is Map) {
          final data = Map<String, dynamic>.from(affRes['data'] as Map);
          _allowMemberUnlink = data['allow_member_unlink'] != false;
          final rawItems = data['items'];
          _affiliates = rawItems is List
              ? rawItems
                  .whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList()
              : [];
          final pag = data['pagination'] is Map
              ? Map<String, dynamic>.from(data['pagination'] as Map)
              : <String, dynamic>{};
          _currentPage = int.tryParse('${pag['current_page'] ?? page}') ?? page;
          _totalItems =
              int.tryParse('${pag['total'] ?? _affiliates.length}') ??
                  _affiliates.length;
        }
        _isLoading = false;
      });
    } else {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _lookupCode() async {
    final code = _codeController.text.trim();
    if (code.isEmpty) {
      setState(() => _lookupInfo = 'Masukkan kode corporate atau institusi.');
      return;
    }
    setState(() {
      _isBusy = true;
      _lookupInfo = null;
      _error = null;
    });

    final res = await AuthService.lookupInstitutionCode(code);
    if (!mounted) return;
    setState(() {
      _isBusy = false;
      if (res['status'] == true && res['data'] is Map) {
        final name = res['data']['name']?.toString() ?? 'Organisasi';
        final orgType = res['data']['organization_type']?.toString() ?? '';
        _lookupInfo = 'Ditemukan: $name (${_orgTypeLabel(orgType)})';
      } else {
        _lookupInfo = res['message']?.toString() ?? 'Kode tidak ditemukan.';
      }
    });
  }

  Future<void> _linkCode() async {
    final code = _codeController.text.trim();
    if (code.isEmpty) {
      setState(() => _error = 'Masukkan kode corporate atau institusi.');
      return;
    }
    setState(() {
      _isBusy = true;
      _error = null;
      _notice = null;
    });

    final res = await ProfileService.linkAffiliation(code);
    if (!mounted) return;
    if (res['status'] == true) {
      _codeController.clear();
      setState(() {
        _lookupInfo = null;
        _notice = res['message']?.toString() ?? 'Akun berhasil ditautkan.';
        _isBusy = false;
      });
      await _loadData();
    } else {
      setState(() {
        _error = res['message']?.toString() ?? 'Gagal menautkan akun.';
        _isBusy = false;
      });
    }
  }

  Future<void> _unlinkSelf() async {
    setState(() {
      _isBusy = true;
      _error = null;
      _notice = null;
    });

    final res = await ProfileService.unlinkAffiliation();
    if (!mounted) return;
    if (res['status'] == true) {
      setState(() {
        _notice =
            res['message']?.toString() ?? 'Tautan akun berhasil dilepas.';
        _isBusy = false;
      });
      await _loadData();
    } else {
      setState(() {
        _error = res['message']?.toString() ?? 'Gagal melepas tautan akun.';
        _isBusy = false;
      });
    }
  }

  Future<void> _toggleOrgPolicy(bool allow) async {
    setState(() {
      _isBusy = true;
      _error = null;
      _notice = null;
    });
    final res = await ProfileService.updateAffiliationPolicy(allow);
    if (!mounted) return;
    setState(() => _isBusy = false);
    if (res['status'] == true) {
      setState(() {
        _allowMemberUnlink = allow;
        _notice = res['message']?.toString() ??
            'Kebijakan organisasi berhasil diperbarui.';
      });
      await _loadData(page: _currentPage);
    } else {
      setState(() {
        _error = res['message']?.toString() ?? 'Gagal memperbarui kebijakan.';
      });
    }
  }

  Future<void> _toggleMemberPolicy(String memberId, bool nextAllow) async {
    setState(() {
      _isBusy = true;
      _error = null;
      _notice = null;
    });
    final res = await ProfileService.updateAffiliateMemberUnlinkPolicy(
      memberId,
      nextAllow,
    );
    if (!mounted) return;
    setState(() => _isBusy = false);
    if (res['status'] == true) {
      setState(() {
        _notice = res['message']?.toString() ??
            'Kebijakan anggota berhasil diperbarui.';
      });
      await _loadData(page: _currentPage);
    } else {
      setState(() {
        _error = res['message']?.toString() ?? 'Gagal mengubah kebijakan.';
      });
    }
  }

  Future<void> _removeMember(String memberId, String name) async {
    setState(() {
      _isBusy = true;
      _error = null;
      _notice = null;
    });
    final res = await ProfileService.removeAffiliateMember(memberId);
    if (!mounted) return;
    setState(() => _isBusy = false);
    if (res['status'] == true) {
      setState(() {
        _notice = res['message']?.toString() ??
            '$name berhasil dilepas dari organisasi.';
      });
      await _loadData(page: _currentPage);
    } else {
      setState(() {
        _error = res['message']?.toString() ?? 'Gagal melepas anggota.';
      });
    }
  }

  String _orgTypeLabel(String type) {
    switch (type.toLowerCase()) {
      case 'corporate':
        return 'Corporate / Perusahaan';
      case 'institution':
        return 'Institusi Pendidikan';
      case 'government':
        return 'Instansi Pemerintah';
      default:
        return 'Organisasi';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _user.isOrganization
              ? 'Afiliasi & Reputasi Organisasi'
              : 'Afiliasi Corporate / Institusi',
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () => _loadData(page: _currentPage),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_error != null) ...[
                    _buildBanner(_error!, isError: true),
                    const SizedBox(height: 12),
                  ],
                  if (_notice != null) ...[
                    _buildBanner(_notice!, isError: false),
                    const SizedBox(height: 12),
                  ],
                  if (_user.isOrganization)
                    _buildOrganizationView(isDark)
                  else
                    _buildMemberView(isDark),
                ],
              ),
            ),
    );
  }

  Widget _buildBanner(String text, {required bool isError}) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isError
            ? Colors.red.withValues(alpha: 0.1)
            : Colors.green.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isError
              ? Colors.red.withValues(alpha: 0.4)
              : Colors.green.withValues(alpha: 0.4),
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: isError ? Colors.red.shade700 : Colors.green.shade800,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildOrganizationView(bool isDark) {
    final code = _user.institutionCode ?? '-';
    final avgRating = (_reputation?['average_rating'] ?? 0).toString();
    final totalReviews = (_reputation?['total_reviews'] ?? 0).toString();
    final totalMembers = (_reputation?['total_members'] ?? 0).toString();
    final completedProjects =
        (_reputation?['completed_projects_count'] ?? 0).toString();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Kode Corporate / Institusi',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  'Bagikan kode ini ke karyawan, alumni, atau kreator terafiliasi agar ulasan mereka masuk ke reputasi organisasi Anda.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: SelectableText(
                        code,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: code == '-'
                          ? null
                          : () {
                              Clipboard.setData(ClipboardData(text: code));
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Kode $code disalin.')),
                              );
                            },
                      icon: const Icon(Icons.copy_rounded),
                      tooltip: 'Salin Kode',
                    ),
                  ],
                ),
                const Divider(height: 24),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Izinkan Sub-Akun Buatan Organisasi Lepas Tautan Sendiri',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Akun yang mendaftar mandiri selalu bisa melepas tautan (resign). Jika dimatikan, akun yang dibuat oleh organisasi Anda terkunci sampai dilepas admin.',
                    style: TextStyle(fontSize: 12),
                  ),
                  value: _allowMemberUnlink,
                  onChanged: _isBusy ? null : _toggleOrgPolicy,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _statItem('Rating', '$avgRating ★'),
                _statItem('Ulasan', totalReviews),
                _statItem('Anggota', totalMembers),
                _statItem('Proyek', completedProjects),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Daftar Anggota & Kontribusi Review',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        if (_affiliates.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Center(
                child: Text(
                  'Belum ada anggota atau lulusan yang terhubung dengan kode organisasi Anda.',
                ),
              ),
            ),
          )
        else ...[
          ..._affiliates.map((m) {
            final id = m['id']?.toString() ?? '';
            final name = m['name']?.toString() ?? 'Anggota';
            final username = m['username']?.toString() ?? '';
            final isSub = m['is_sub_account'] == true;
            final allowSelf = m['allow_self_unlink'] == true;
            final totalRev = m['total_reviews'] ?? 0;
            final avg = m['average_rating'] ?? 0;
            final completed = m['completed_projects'] ?? 0;

            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                '@$username · ${isSub ? "Sub-Akun (${allowSelf ? "Boleh Unlink" : "Terkunci"})" : "Tautan Kode Mandiri"}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Rating: $avg ★ · $totalRev ulasan · $completed proyek selesai',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        if (isSub)
                          OutlinedButton(
                            onPressed: _isBusy
                                ? null
                                : () => _toggleMemberPolicy(id, !allowSelf),
                            child: Text(
                              allowSelf ? 'Kunci Unlink' : 'Izinkan Unlink',
                            ),
                          ),
                        OutlinedButton(
                          onPressed: _isBusy
                              ? null
                              : () => _removeMember(id, name),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.red,
                            side: const BorderSide(color: Colors.red),
                          ),
                          child: const Text('Lepas dari Organisasi'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
          if (_totalItems > _perPage)
            AppPaginationBar(
              currentPage: _currentPage,
              totalItems: _totalItems,
              pageSize: _perPage,
              itemLabel: 'anggota',
              onPageChanged: (page) => _loadData(page: page),
            ),
        ],
      ],
    );
  }

  Widget _statItem(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
        ),
      ],
    );
  }

  Widget _buildMemberView(bool isDark) {
    final hasOrg = _user.affiliatedInstitutionId != null &&
        _user.affiliatedInstitutionId!.isNotEmpty;

    if (hasOrg) {
      final canUnlink = _user.affiliationCanUnlink ?? !_user.affiliationIsSubAccount;
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _user.affiliatedInstitutionName ?? 'Organisasi Terafiliasi',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                'Kode: ${_user.affiliatedInstitutionCode ?? "-"} · ${_orgTypeLabel(_user.affiliatedOrganizationType ?? "")}',
                style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 10),
              Text(
                _user.affiliationIsSubAccount
                    ? 'Status: Akun dibuat oleh organisasi.'
                    : 'Status: Tautan mandiri menggunakan kode organisasi.',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 14),
              if (canUnlink)
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _isBusy ? null : _unlinkSelf,
                    icon: const Icon(Icons.link_off_rounded),
                    label: Text(
                      _isBusy
                          ? 'Memproses...'
                          : 'Lepas Tautan (Resign / Keluar)',
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(color: Colors.red),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                )
              else
                _buildBanner(
                  _user.affiliationUnlinkReason ??
                      'Pelepasan tautan mandiri dikunci oleh kebijakan organisasi.',
                  isError: true,
                ),
            ],
          ),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Hubungkan Kode Corporate / Institusi',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'Masukkan kode resmi perusahaan (CORP-...), institusi (INST-...), atau instansi (GOV-...) agar profil Anda terafiliasi.',
              style: TextStyle(
                fontSize: 12.5,
                color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _codeController,
              decoration: const InputDecoration(
                labelText: 'Kode Corporate / Institusi',
                hintText: 'Contoh: CORP-XXXXXXX / INST-XXXXXXX',
                border: OutlineInputBorder(),
              ),
            ),
            if (_lookupInfo != null) ...[
              const SizedBox(height: 8),
              Text(
                _lookupInfo!,
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                OutlinedButton(
                  onPressed: _isBusy ? null : _lookupCode,
                  child: const Text('Cek Kode'),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isBusy ? null : _linkCode,
                    child: Text(_isBusy ? 'Menautkan...' : 'Tautkan Akun'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
