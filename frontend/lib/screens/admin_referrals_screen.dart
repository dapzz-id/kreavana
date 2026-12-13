import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../app/theme.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../widgets/app_pagination_bar.dart';
import '../widgets/user_profile_modal.dart';
import 'not_found_screen.dart';

class AdminReferralsScreen extends StatefulWidget {
  final UserModel user;

  const AdminReferralsScreen({super.key, required this.user});

  @override
  State<AdminReferralsScreen> createState() => _AdminReferralsScreenState();
}

class _AdminReferralsScreenState extends State<AdminReferralsScreen> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;

  bool _isLoading = true;
  String? _errorMessage;

  int _totalReferrals = 0;
  int _uniqueReferrers = 0;
  int _referralsThisMonth = 0;

  List<Map<String, dynamic>> _items = [];
  int _currentPage = 1;
  int _totalItems = 0;
  static const int _pageSize = 15;

  @override
  void initState() {
    super.initState();
    if (widget.user.isAdmin) {
      _loadReferrals(page: 1);
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadReferrals({int page = 1}) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final query = _searchController.text.trim();
    final params = <String>[
      'page=$page',
      'per_page=$_pageSize',
      if (query.isNotEmpty) 'search=${Uri.encodeQueryComponent(query)}',
    ];

    try {
      final res = await ApiService.get('admin/referrals?${params.join('&')}');
      if (!mounted) return;
      if (res['status'] == true && res['data'] is Map) {
        final data = Map<String, dynamic>.from(res['data'] as Map);
        final summary = data['summary'] is Map
            ? Map<String, dynamic>.from(data['summary'] as Map)
            : <String, dynamic>{};
        final pagination = data['pagination'] is Map
            ? Map<String, dynamic>.from(data['pagination'] as Map)
            : <String, dynamic>{};
        final rawItems = data['items'] is List ? data['items'] as List : [];

        setState(() {
          _totalReferrals =
              int.tryParse('${summary['total_referrals'] ?? 0}') ?? 0;
          _uniqueReferrers =
              int.tryParse('${summary['unique_referrers'] ?? 0}') ?? 0;
          _referralsThisMonth =
              int.tryParse('${summary['referrals_this_month'] ?? 0}') ?? 0;
          _items = rawItems
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          _currentPage =
              int.tryParse('${pagination['current_page'] ?? page}') ?? page;
          _totalItems =
              int.tryParse('${pagination['total'] ?? _items.length}') ??
                  _items.length;
          _isLoading = false;
        });
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage =
              res['message']?.toString() ?? 'Gagal memuat catatan referral.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Terjadi kesalahan jaringan saat memuat data referral.';
      });
    }
  }

  void _onSearchChanged(String _) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) _loadReferrals(page: 1);
    });
  }

  String _formatDate(String? iso) {
    if (iso == null || iso.isEmpty) return '-';
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return iso;
    return DateFormat('dd MMM yyyy, HH:mm').format(parsed.toLocal());
  }

  @override
  Widget build(BuildContext context) {
    // Defense-in-depth secondary RBAC guard
    if (!widget.user.isAdmin) {
      return const NotFoundScreen();
    }

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF0F0D17) : const Color(0xFFF8FAFC);
    final cardColor = isDark ? AppTheme.cardBg : Colors.white;
    final borderColor = isDark ? AppTheme.inputBorder : const Color(0xFFE2E8F0);
    final mutedColor = isDark ? AppTheme.textMuted : Colors.grey.shade600;

    return Scaffold(
      backgroundColor: bgColor,
      body: RefreshIndicator(
        onRefresh: () => _loadReferrals(page: _currentPage),
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF7C3AED).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.card_giftcard_rounded,
                    color: Color(0xFF7C3AED),
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Catatan Referral Pengguna',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Rekaman pengguna yang mendaftar memakai kode referral. Saat ini bersifat pencatatan (belum dapat diuangkan).',
                        style: TextStyle(fontSize: 13, color: mutedColor),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => _loadReferrals(page: _currentPage),
                  icon: const Icon(Icons.refresh_rounded),
                  tooltip: 'Muat Ulang',
                ),
              ],
            ),
            const SizedBox(height: 20),

            // KPI Summary Cards
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 720;
                final cards = [
                  _buildKpiCard(
                    title: 'Total Referral Tercatat',
                    value: '$_totalReferrals',
                    icon: Icons.how_to_reg_rounded,
                    color: const Color(0xFF7C3AED),
                    cardColor: cardColor,
                    borderColor: borderColor,
                    mutedColor: mutedColor,
                  ),
                  _buildKpiCard(
                    title: 'Pengundang Unik (Referrer)',
                    value: '$_uniqueReferrers',
                    icon: Icons.people_alt_rounded,
                    color: const Color(0xFF2563EB),
                    cardColor: cardColor,
                    borderColor: borderColor,
                    mutedColor: mutedColor,
                  ),
                  _buildKpiCard(
                    title: 'Referral Bulan Ini',
                    value: '$_referralsThisMonth',
                    icon: Icons.calendar_month_rounded,
                    color: const Color(0xFF059669),
                    cardColor: cardColor,
                    borderColor: borderColor,
                    mutedColor: mutedColor,
                  ),
                ];

                if (isWide) {
                  return Row(
                    children: [
                      Expanded(child: cards[0]),
                      const SizedBox(width: 14),
                      Expanded(child: cards[1]),
                      const SizedBox(width: 14),
                      Expanded(child: cards[2]),
                    ],
                  );
                }
                return Column(
                  children: [
                    cards[0],
                    const SizedBox(height: 12),
                    cards[1],
                    const SizedBox(height: 12),
                    cards[2],
                  ],
                );
              },
            ),
            const SizedBox(height: 20),

            // Search Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor),
              ),
              child: TextField(
                controller: _searchController,
                onChanged: _onSearchChanged,
                decoration: InputDecoration(
                  hintText:
                      'Cari kode referral, nama pengundang, atau email pengguna baru...',
                  hintStyle: TextStyle(fontSize: 13, color: mutedColor),
                  prefixIcon: Icon(Icons.search_rounded, color: mutedColor),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            _loadReferrals(page: 1);
                          },
                        )
                      : null,
                  border: InputBorder.none,
                ),
              ),
            ),
            const SizedBox(height: 18),

            // Content
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_errorMessage != null)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  children: [
                    const Icon(Icons.error_outline_rounded,
                        size: 36, color: Color(0xFFEF4444)),
                    const SizedBox(height: 8),
                    Text(_errorMessage!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () => _loadReferrals(page: _currentPage),
                      child: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              )
            else if (_items.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.card_giftcard_outlined,
                      size: 46,
                      color: mutedColor.withValues(alpha: 0.6),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Belum Ada Catatan Referral',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Catatan akan muncul otomatis saat pengguna baru mendaftar dengan memasukkan kode referral.',
                      style: TextStyle(fontSize: 13, color: mutedColor),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              )
            else ...[
              ..._items.map((item) => _buildReferralRowCard(
                    item: item,
                    cardColor: cardColor,
                    borderColor: borderColor,
                    mutedColor: mutedColor,
                  )),
              const SizedBox(height: 12),
              AppPaginationBar(
                currentPage: _currentPage,
                totalItems: _totalItems,
                pageSize: _pageSize,
                itemLabel: 'catatan referral',
                onPageChanged: (newPage) => _loadReferrals(page: newPage),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildKpiCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required Color cardColor,
    required Color borderColor,
    required Color mutedColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontSize: 12, color: mutedColor),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReferralRowCard({
    required Map<String, dynamic> item,
    required Color cardColor,
    required Color borderColor,
    required Color mutedColor,
  }) {
    final codeUsed = (item['referral_code_used'] ?? '-').toString();
    final createdAt = _formatDate(item['created_at']?.toString());
    final referrer = item['referrer'] is Map
        ? Map<String, dynamic>.from(item['referrer'] as Map)
        : null;
    final referred = item['referred_user'] is Map
        ? Map<String, dynamic>.from(item['referred_user'] as Map)
        : null;
    final affiliatedInst = referred?['affiliated_institution'] is Map
        ? Map<String, dynamic>.from(referred!['affiliated_institution'] as Map)
        : null;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF7C3AED).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  codeUsed,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF7C3AED),
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'Tercatat',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF059669),
                  ),
                ),
              ),
              const Spacer(),
              Text(
                createdAt,
                style: TextStyle(fontSize: 11.5, color: mutedColor),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 24,
            runSpacing: 10,
            children: [
              _buildUserSummaryChip(
                label: 'Pengundang (Pemilik Kode)',
                userMap: referrer,
                mutedColor: mutedColor,
              ),
              _buildUserSummaryChip(
                label: 'Pengguna Baru Terdaftar',
                userMap: referred,
                mutedColor: mutedColor,
              ),
            ],
          ),
          if (affiliatedInst != null &&
              (affiliatedInst['name']?.toString().isNotEmpty ?? false)) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.account_balance_rounded,
                    size: 14, color: Color(0xFF0284C7)),
                const SizedBox(width: 6),
                Text(
                  'Afiliasi Instansi/Institusi: ${affiliatedInst['name']} (${affiliatedInst['institution_code'] ?? '-'})',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF0369A1),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildUserSummaryChip({
    required String label,
    required Map<String, dynamic>? userMap,
    required Color mutedColor,
  }) {
    if (userMap == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 11, color: mutedColor)),
          const SizedBox(height: 2),
          const Text('-', style: TextStyle(fontWeight: FontWeight.w600)),
        ],
      );
    }

    final id = userMap['id']?.toString() ?? '';
    final name = (userMap['name'] ?? '-').toString();
    final username = (userMap['username'] ?? '').toString();
    final email = (userMap['email'] ?? '').toString();

    return InkWell(
      onTap: id.isEmpty
          ? null
          : () => UserProfileModal.show(
                context,
                userId: id,
                initialName: name,
                initialUsername: username,
                initialAvatarUrl: userMap['avatar_url']?.toString(),
                initialRole: userMap['role']?.toString(),
                currentUser: widget.user,
              ),
      borderRadius: BorderRadius.circular(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 11, color: mutedColor)),
          const SizedBox(height: 2),
          Text(
            '$name (@$username)',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          Text(
            email,
            style: TextStyle(fontSize: 11.5, color: mutedColor),
          ),
        ],
      ),
    );
  }
}
