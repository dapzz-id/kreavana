import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';

import '../../../models/opportunity_model.dart';
import '../../../models/user_model.dart';
import '../../../services/ai_service.dart';
import '../../../services/api_service.dart';
import '../../../services/app_router.dart';
import '../../../services/recommendation_service.dart';
import '../../../services/user_store.dart';
import '../../../widgets/app_pagination_bar.dart';
import '../../../widgets/auth_guard_dialog.dart';
import '../../../widgets/opportunity_detail_sheet.dart';
import '../../../widgets/upgrade_plan_modal.dart';
import '../../../widgets/user_profile_modal.dart';
import 'eo_design_tokens.dart';

/// Optional callback hook for fetching creator recommendations (useful in tests).
typedef EoVendorListFetcher = Future<RecommendationResponse> Function({
  String? subRole,
  String? region,
  int page,
  int perPage,
});

/// Optional callback hook for fetching AI recommendations (useful in tests).
typedef EoAiRecommendationsFetcher = Future<Map<String, dynamic>?> Function({
  String? role,
  String? niche,
  String? subRole,
  String? location,
  double? lat,
  double? lng,
});

/// Unified "Vendor Mitra Rekomendasi" SaaS module for the Event Organizer dashboard.
class EoVendorPartnerSection extends StatefulWidget {
  final UserModel user;
  final bool isDark;
  final List<Map<String, dynamic>> initialVendors;
  final VoidCallback onViewAll;
  final EoVendorListFetcher? onFetchVendors;
  final EoAiRecommendationsFetcher? onFetchAiRecommendations;

  const EoVendorPartnerSection({
    super.key,
    required this.user,
    required this.isDark,
    required this.initialVendors,
    required this.onViewAll,
    this.onFetchVendors,
    this.onFetchAiRecommendations,
  });

  @override
  State<EoVendorPartnerSection> createState() => _EoVendorPartnerSectionState();
}

class _EoVendorPartnerSectionState extends State<EoVendorPartnerSection> {
  static const int _pageSize = 8;

  static const List<Map<String, dynamic>> _categories = [
    {'id': 'all', 'label': 'Semua', 'icon': Icons.apps_rounded},
    {'id': 'corporate', 'label': 'Corporate', 'icon': Icons.business_center_outlined},
    {'id': 'photographer', 'label': 'Photographer', 'icon': Icons.camera_alt_outlined},
    {'id': 'event_organizer', 'label': 'Event Organizer', 'icon': Icons.festival_outlined},
    {'id': 'school', 'label': 'School / Institusi', 'icon': Icons.school_outlined},
    {'id': 'videographer', 'label': 'Videographer', 'icon': Icons.videocam_outlined},
    {'id': 'wedding_organizer', 'label': 'Wedding Organizer', 'icon': Icons.celebration_outlined},
    {'id': 'editor', 'label': 'Editor', 'icon': Icons.movie_edit},
    {'id': 'mc', 'label': 'MC', 'icon': Icons.mic_external_on_outlined},
    {'id': 'makeup_artist', 'label': 'Makeup Artist', 'icon': Icons.brush_outlined},
    {'id': 'singer', 'label': 'Singer / Musisi', 'icon': Icons.music_note_outlined},
    {'id': 'community', 'label': 'Komunitas', 'icon': Icons.groups_outlined},
  ];

  static const List<String> _cities = [
    'Jakarta',
    'Bandung',
    'Surabaya',
    'Bekasi',
    'Tangerang',
    'Yogyakarta',
    'Semarang',
    'Bali',
    'Medan',
    'Makassar',
  ];

  String _selectedCategory = 'all';
  String _locationMode = 'all'; // 'all', 'gps', 'city'
  String _selectedCity = 'Jakarta';
  double? _gpsLat;
  double? _gpsLng;
  bool _gpsLoading = false;

  bool _isLoadingVendors = false;
  bool _hasFilteredOnce = false;
  String? _vendorError;
  List<Map<String, dynamic>> _vendors = [];
  int _currentPage = 1;

  // AI recommendation panel state
  bool _isLoadingAi = false;
  String? _aiSummary;
  String? _aiError;
  List<Map<String, dynamic>> _aiMatches = [];
  List<String> _aiTips = [];

  @override
  void initState() {
    super.initState();
    _vendors = List<Map<String, dynamic>>.from(widget.initialVendors);
  }

  @override
  void didUpdateWidget(covariant EoVendorPartnerSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_hasFilteredOnce && widget.initialVendors != oldWidget.initialVendors) {
      _vendors = List<Map<String, dynamic>>.from(widget.initialVendors);
    }
  }

  UserModel get _effectiveUser {
    final notifierUser = currentUserNotifier.value;
    if (notifierUser != null && !notifierUser.isGuest) return notifierUser;
    return widget.user;
  }

  bool get _hasProAccess {
    final tier = _effectiveUser.subscriptionTier.toLowerCase().trim();
    return tier == 'plus' || tier == 'pro' || tier == 'super';
  }

  String get _activeLocationLabel {
    switch (_locationMode) {
      case 'gps':
        return _gpsLat != null ? 'Lokasi GPS Aktif' : 'Lokasi Pengguna (GPS)';
      case 'city':
        return _selectedCity;
      default:
        return 'Semua Lokasi (GPS)';
    }
  }

  String get _selectedCategoryLabel {
    for (final c in _categories) {
      if (c['id'] == _selectedCategory) return c['label'] as String;
    }
    return 'Semua';
  }

  Future<void> _activateGpsFilter() async {
    setState(() => _gpsLoading = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (serviceEnabled &&
          permission != LocationPermission.denied &&
          permission != LocationPermission.deniedForever) {
        final pos = await Geolocator.getLastKnownPosition() ??
            await Geolocator.getCurrentPosition(
              locationSettings: const LocationSettings(
                accuracy: LocationAccuracy.low,
                timeLimit: Duration(seconds: 6),
              ),
            );
        if (mounted) {
          setState(() {
            _gpsLat = pos.latitude;
            _gpsLng = pos.longitude;
          });
        }
      }
    } catch (_) {
      // Fallback safely without blocking location filtering
    } finally {
      if (mounted) {
        setState(() {
          _gpsLoading = false;
          _locationMode = 'gps';
        });
        await _fetchFilteredVendors(page: 1);
      }
    }
  }

  Future<void> _fetchFilteredVendors({int page = 1}) async {
    setState(() {
      _isLoadingVendors = true;
      _hasFilteredOnce = true;
      _vendorError = null;
      _currentPage = page;
    });

    final String? regionParam = _locationMode == 'city' ? _selectedCity : null;
    final String? subRoleParam = _selectedCategory == 'all' ? null : _selectedCategory;

    try {
      final fetcher = widget.onFetchVendors ??
          ({
            String? subRole,
            String? region,
            int page = 1,
            int perPage = 20,
          }) =>
              RecommendationService.getCreatorRecommendations(
                subRole: subRole,
                region: region,
                page: page,
                perPage: perPage,
              );

      final res = await fetcher(
        subRole: subRoleParam,
        region: regionParam,
        page: page,
        perPage: _pageSize,
      );

      if (!mounted) return;
      setState(() {
        _vendors = res.data.map((m) => m.toDashboardMap()).toList();
        _isLoadingVendors = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoadingVendors = false;
        _vendorError = 'Gagal memuat data vendor mitra dari server.';
      });
    }
  }

  Future<void> _fetchAiRecommendations() async {
    if (_isLoadingAi) return;
    if (_effectiveUser.isGuest) {
      AuthGuardDialog.show(context, actionName: 'menggunakan Rekomendasi AI Vendor');
      return;
    }

    setState(() {
      _isLoadingAi = true;
      _aiError = null;
    });

    final locationParam = switch (_locationMode) {
      'gps' => 'Lokasi Sekarang',
      'city' => _selectedCity,
      _ => 'Seluruh Indonesia',
    };

    try {
      final fetcher = widget.onFetchAiRecommendations ??
          ({
            String? role,
            String? niche,
            String? subRole,
            String? location,
            double? lat,
            double? lng,
          }) =>
              AiService.getRecommendations(
                role: role,
                niche: niche,
                subRole: subRole,
                location: location,
                lat: lat,
                lng: lng,
              );

      final res = await fetcher(
        role: 'client',
        niche: 'Event & Vendor',
        subRole: _selectedCategory,
        location: locationParam,
        lat: _gpsLat,
        lng: _gpsLng,
      );

      if (!mounted) return;

      if (res != null && AiService.isProSubscriptionRequiredError(res)) {
        setState(() => _isLoadingAi = false);
        UpgradePlanModal.show(context, user: _effectiveUser);
        return;
      }

      if (res != null && (res['status'] == true || res['success'] == true)) {
        final data = res['data'] is Map ? Map<String, dynamic>.from(res['data']) : <String, dynamic>{};
        final rawMatched = (data['matched_items'] is List) ? List<dynamic>.from(data['matched_items']) : const [];
        final rawRecs = (data['recommendations'] is List) ? List<dynamic>.from(data['recommendations']) : const [];
        setState(() {
          _isLoadingAi = false;
          _aiSummary = data['summary']?.toString();
          _aiMatches = rawMatched.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
          _aiTips = rawRecs
              .map((r) => r is Map ? (r['description'] ?? r['title'] ?? '').toString() : r.toString())
              .where((s) => s.trim().isNotEmpty)
              .take(3)
              .toList();
        });
      } else {
        setState(() {
          _isLoadingAi = false;
          _aiError = res?['message']?.toString() ?? 'Tidak dapat memuat rekomendasi AI saat ini.';
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoadingAi = false;
        _aiError = 'Layanan rekomendasi AI belum dapat dijangkau.';
      });
    }
  }

  void _openLocationModal() {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: EoDesignTokens.cardBg(widget.isDark),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EoDesignTokens.radiusCard),
          side: BorderSide(color: EoDesignTokens.cardBorder(widget.isDark)),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined, color: EoDesignTokens.primaryBlue, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Filter Lokasi Vendor (GPS)',
                        style: EoDesignTokens.headingStyle(widget.isDark, size: 15),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () => Navigator.of(ctx).pop(),
                      tooltip: 'Tutup',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _LocationOptionTile(
                  icon: Icons.public_rounded,
                  title: 'Semua Lokasi',
                  subtitle: 'Tampilkan vendor mitra terverifikasi dari seluruh kota',
                  selected: _locationMode == 'all',
                  isDark: widget.isDark,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    setState(() => _locationMode = 'all');
                    _fetchFilteredVendors(page: 1);
                  },
                ),
                const SizedBox(height: 8),
                _LocationOptionTile(
                  icon: Icons.my_location_rounded,
                  title: 'Lokasi Saya Sekarang (GPS)',
                  subtitle: 'Gunakan koordinat GPS perangkat untuk rekomendasi terdekat',
                  selected: _locationMode == 'gps',
                  isDark: widget.isDark,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _activateGpsFilter();
                  },
                ),
                const SizedBox(height: 14),
                Text(
                  'Atau Pilih Kota',
                  style: EoDesignTokens.bodyStyle(
                    widget.isDark,
                    size: 12,
                    weight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _cities.map((city) {
                    final selected = _locationMode == 'city' && _selectedCity == city;
                    return ChoiceChip(
                      label: Text(city),
                      selected: selected,
                      selectedColor: EoDesignTokens.primaryBlueSoft,
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                        color: selected
                            ? EoDesignTokens.primaryBlue
                            : EoDesignTokens.headingColor(widget.isDark),
                      ),
                      side: BorderSide(
                        color: selected
                            ? EoDesignTokens.primaryBlue
                            : EoDesignTokens.cardBorder(widget.isDark),
                      ),
                      onSelected: (_) {
                        Navigator.of(ctx).pop();
                        setState(() {
                          _locationMode = 'city';
                          _selectedCity = city;
                        });
                        _fetchFilteredVendors(page: 1);
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final safePage = AppPaginationBar.safePage(_currentPage, _vendors.length, pageSize: _pageSize);
    final visibleVendors = _vendors.length > _pageSize
        ? AppPaginationBar.slicePage(_vendors, safePage, pageSize: _pageSize)
        : _vendors;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: EoDesignTokens.cardDecoration(widget.isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header Row ───────────────────────────────────────────────────
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: widget.isDark
                                ? EoDesignTokens.primaryBlue.withValues(alpha: 0.2)
                                : EoDesignTokens.primaryBlueSoft,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.verified_outlined,
                            color: EoDesignTokens.primaryBlue,
                            size: 16,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Vendor Mitra Rekomendasi',
                          style: EoDesignTokens.headingStyle(widget.isDark, size: 16),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Vendor terbaik dan terverifikasi untuk kebutuhan event Anda.',
                      style: EoDesignTokens.bodyStyle(widget.isDark, size: 12),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: widget.onViewAll,
                icon: const Icon(Icons.arrow_forward_rounded, size: 15),
                iconAlignment: IconAlignment.end,
                label: const Text(
                  'Lihat Semua',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: EoDesignTokens.primaryBlue,
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // ── Filter Controls Toolbar (GPS + AI Button + 12 Categories) ────
          SizedBox(
            width: double.infinity,
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
              // GPS / Location Picker
              Tooltip(
                message: 'Filter vendor berdasarkan lokasi atau GPS',
                child: OutlinedButton.icon(
                  onPressed: _gpsLoading ? null : _openLocationModal,
                  icon: _gpsLoading
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          _locationMode == 'gps'
                              ? Icons.my_location_rounded
                              : Icons.location_on_outlined,
                          size: 16,
                          color: EoDesignTokens.primaryBlue,
                        ),
                  label: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_activeLocationLabel),
                      const SizedBox(width: 2),
                      const Icon(Icons.keyboard_arrow_down_rounded, size: 16),
                    ],
                  ),
                  style: EoDesignTokens.secondaryButtonStyle(
                    widget.isDark,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  ),
                ),
              ),

              // AI Recommendations Button + Premium Badge if needed
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!_hasProAccess)
                    Container(
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: EoDesignTokens.statusWarningBg,
                        borderRadius: BorderRadius.circular(EoDesignTokens.radiusPill),
                        border: Border.all(
                          color: EoDesignTokens.statusWarning.withValues(alpha: 0.4),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.workspace_premium_rounded,
                            size: 12,
                            color: Color(0xFFB45309),
                          ),
                          SizedBox(width: 4),
                          Text(
                            'PRO',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFB45309),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ElevatedButton.icon(
                    onPressed: _isLoadingAi ? null : _fetchAiRecommendations,
                    icon: _isLoadingAi
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.auto_awesome_rounded, size: 15),
                    label: Text(
                      _isLoadingAi
                          ? 'Mencari Mitra AI...'
                          : 'Dapatkan Rekomendasi AI',
                    ),
                    style: EoDesignTokens.primaryButtonStyle(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    ),
                  ),
                ],
              ),
            ],
            ),
          ),

          const SizedBox(height: 12),

          // ── 12 Category Filter Pills ───────────────────────────────────────
          LayoutBuilder(
            builder: (context, constraints) {
              Widget buildPill(Map<String, dynamic> cat) {
                final id = cat['id'] as String;
                final label = cat['label'] as String;
                final icon = cat['icon'] as IconData;
                final selected = _selectedCategory == id;

                return Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      if (_selectedCategory == id) return;
                      setState(() => _selectedCategory = id);
                      _fetchFilteredVendors(page: 1);
                    },
                    borderRadius: BorderRadius.circular(EoDesignTokens.radiusPill),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: selected
                            ? EoDesignTokens.primaryBlue
                            : (widget.isDark
                                ? EoDesignTokens.bgDark
                                : EoDesignTokens.bgOffWhite),
                        borderRadius: BorderRadius.circular(EoDesignTokens.radiusPill),
                        border: Border.all(
                          color: selected
                              ? EoDesignTokens.primaryBlue
                              : EoDesignTokens.cardBorder(widget.isDark),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            icon,
                            size: 13.5,
                            color: selected
                                ? Colors.white
                                : EoDesignTokens.mutedColor(widget.isDark),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            label,
                            style: TextStyle(
                              fontFamily: EoDesignTokens.primaryFontFamily,
                              fontFamilyFallback: EoDesignTokens.fontFallback,
                              fontSize: 12,
                              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                              color: selected
                                  ? Colors.white
                                  : EoDesignTokens.headingColor(widget.isDark),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }

              if (constraints.maxWidth >= 640) {
                return Wrap(
                  spacing: 6,
                  runSpacing: 8,
                  children: _categories.map(buildPill).toList(),
                );
              }

              return SizedBox(
                height: 34,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _categories.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (context, index) => buildPill(_categories[index]),
                ),
              );
            },
          ),

          // ── Inline AI Result Banner (if fetched or error) ─────────────────
          if (_aiError != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: EoDesignTokens.statusDangerBg,
                borderRadius: BorderRadius.circular(EoDesignTokens.radiusControl),
                border: Border.all(
                  color: EoDesignTokens.statusDanger.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    size: 16,
                    color: EoDesignTokens.statusDanger,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _aiError!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: EoDesignTokens.statusDanger,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else if (_aiSummary != null || _aiMatches.isNotEmpty) ...[
            const SizedBox(height: 14),
            _buildAiResultBox(),
          ],

          const SizedBox(height: 16),

          // ── Vendor Cards List / Loading / Empty State ──────────────────────
          if (_isLoadingVendors)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(strokeWidth: 2.5),
                    SizedBox(height: 10),
                    Text(
                      'Memuat vendor mitra terverifikasi...',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            )
          else if (_vendorError != null)
            _buildEmptyState(
              icon: Icons.cloud_off_rounded,
              title: 'Gagal Memuat Vendor',
              subtitle: _vendorError!,
              actionLabel: 'Coba Lagi',
              onAction: () => _fetchFilteredVendors(page: _currentPage),
            )
          else if (visibleVendors.isEmpty)
            _buildEmptyState(
              icon: Icons.storefront_outlined,
              title: 'Belum Ada Vendor di Kategori $_selectedCategoryLabel',
              subtitle:
                  'Belum ditemukan vendor mitra aktif untuk filter "$_selectedCategoryLabel • $_activeLocationLabel". Coba pilih kategori Semua atau lokasi lain.',
              actionLabel: 'Reset Filter',
              onAction: () {
                setState(() {
                  _selectedCategory = 'all';
                  _locationMode = 'all';
                });
                _fetchFilteredVendors(page: 1);
              },
            )
          else ...[
            SizedBox(
              height: 286,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: visibleVendors.length,
                separatorBuilder: (_, _) => const SizedBox(width: 14),
                itemBuilder: (context, index) => _EoVendorPartnerCard(
                  vendor: visibleVendors[index],
                  user: _effectiveUser,
                  isDark: widget.isDark,
                ),
              ),
            ),
            if (_vendors.length > _pageSize) ...[
              const SizedBox(height: 12),
              AppPaginationBar(
                totalItems: _vendors.length,
                currentPage: safePage,
                pageSize: _pageSize,
                accentColor: EoDesignTokens.primaryBlue,
                itemLabel: 'vendor',
                onPageChanged: (p) => setState(() => _currentPage = p),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildAiResultBox() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: widget.isDark ? EoDesignTokens.bgDark : EoDesignTokens.primaryBlueSoft,
        borderRadius: BorderRadius.circular(EoDesignTokens.radiusControl),
        border: Border.all(
          color: EoDesignTokens.primaryBlue.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome_rounded, size: 15, color: EoDesignTokens.primaryBlue),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Analisis Rekomendasi AI ($_selectedCategoryLabel • $_activeLocationLabel)',
                  style: EoDesignTokens.headingStyle(widget.isDark, size: 12.5),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 16),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                tooltip: 'Tutup ringkasan AI',
                onPressed: () {
                  setState(() {
                    _aiSummary = null;
                    _aiMatches = [];
                    _aiTips = [];
                  });
                },
              ),
            ],
          ),
          if (_aiSummary != null && _aiSummary!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              _aiSummary!,
              style: EoDesignTokens.bodyStyle(widget.isDark, size: 12, height: 1.45),
            ),
          ],
          if (_aiTips.isNotEmpty) ...[
            const SizedBox(height: 8),
            ..._aiTips.map(
              (tip) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 5),
                      child: Icon(Icons.circle, size: 5, color: EoDesignTokens.primaryBlue),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        tip,
                        style: EoDesignTokens.bodyStyle(widget.isDark, size: 11.5),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (_aiMatches.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _aiMatches.take(4).map((m) {
                final type = (m['type'] ?? '').toString();
                final title = (m['title'] ?? m['name'] ?? '-').toString();
                final id = (m['id'] ?? '').toString();
                return ActionChip(
                  avatar: Icon(
                    type == 'opportunity' ? Icons.event_note_outlined : Icons.verified_outlined,
                    size: 14,
                    color: EoDesignTokens.primaryBlue,
                  ),
                  label: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: EoDesignTokens.headingColor(widget.isDark),
                    ),
                  ),
                  backgroundColor: EoDesignTokens.cardBg(widget.isDark),
                  side: BorderSide(color: EoDesignTokens.cardBorder(widget.isDark)),
                  onPressed: () {
                    if (id.isEmpty) return;
                    if (type == 'opportunity') {
                      OpportunityDetailSheet.show(
                        context,
                        opportunity: OpportunityModel(
                          id: id,
                          title: title,
                          description: (m['description'] ?? '').toString(),
                          type: 'project',
                          subRoleSlug: (m['sub_role'] ?? '').toString(),
                          location: (m['location'] ?? 'Indonesia').toString(),
                          budgetRange: (m['budget_range'] ?? '').toString(),
                          status: (m['status'] ?? 'open').toString(),
                        ),
                        currentUserId: _effectiveUser.id ?? '',
                      );
                    } else {
                      context.push('${AppRoutes.profil}?id=$id');
                    }
                  },
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
    required String actionLabel,
    required VoidCallback onAction,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      decoration: BoxDecoration(
        color: widget.isDark ? EoDesignTokens.bgDark : EoDesignTokens.bgOffWhite,
        borderRadius: BorderRadius.circular(EoDesignTokens.radiusControl),
        border: Border.all(color: EoDesignTokens.cardBorder(widget.isDark)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 32, color: EoDesignTokens.mutedColor(widget.isDark)),
          const SizedBox(height: 10),
          Text(
            title,
            style: EoDesignTokens.headingStyle(widget.isDark, size: 13.5),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: EoDesignTokens.bodyStyle(widget.isDark, size: 12),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          OutlinedButton(
            onPressed: onAction,
            style: EoDesignTokens.secondaryButtonStyle(widget.isDark),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
  }
}

class _EoVendorPartnerCard extends StatefulWidget {
  final Map<String, dynamic> vendor;
  final UserModel user;
  final bool isDark;

  const _EoVendorPartnerCard({
    required this.vendor,
    required this.user,
    required this.isDark,
  });

  @override
  State<_EoVendorPartnerCard> createState() => _EoVendorPartnerCardState();
}

class _EoVendorPartnerCardState extends State<_EoVendorPartnerCard> {
  bool _hovered = false;

  Future<void> _openProfile({
    required String vendorId,
    required String name,
    String? rawAvatar,
  }) async {
    if (vendorId.isEmpty) return;
    final allowed = await AuthGuardDialog.check(
      context,
      actionName: 'melihat profil vendor $name',
    );
    if (!allowed || !mounted) return;
    UserProfileModal.show(
      context,
      userId: vendorId,
      initialName: name,
      initialAvatarUrl: rawAvatar,
      initialRole: 'creator',
      currentUser: widget.user,
    );
  }

  @override
  Widget build(BuildContext context) {
    final vendorId = (widget.vendor['user_id'] ?? widget.vendor['id'] ?? '').toString();
    final name = (widget.vendor['name'] ?? '-').toString();
    final rawCategory = (widget.vendor['category'] ?? 'Vendor Event').toString();
    final category = rawCategory.toLowerCase() == 'eo_event_package'
        ? 'Event'
        : rawCategory
            .split('_')
            .map((w) => w.isNotEmpty ? '${w[0].toUpperCase()}${w.substring(1)}' : '')
            .join(' ');
    final location = (widget.vendor['location'] ?? 'Indonesia').toString();
    final rating = (widget.vendor['rating'] ?? '0.0').toString();
    final reviewCount = int.tryParse((widget.vendor['review_count'] ?? '0').toString()) ?? 0;
    final startingPrice = widget.vendor['starting_price']?.toString();
    final isVerified = widget.vendor['is_verified'] == true || widget.vendor['is_verified'] == 1;

    final rawCover = widget.vendor['cover_url']?.toString() ??
        widget.vendor['thumbnail_url']?.toString() ??
        widget.vendor['avatar_url']?.toString();
    final rawAvatar = widget.vendor['avatar_url']?.toString();

    void handleOpenProfile() => _openProfile(
          vendorId: vendorId,
          name: name,
          rawAvatar: rawAvatar,
        );

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: handleOpenProfile,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 230,
          decoration: EoDesignTokens.cardDecoration(widget.isDark, hovered: _hovered),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Photo + Verification Badge
              SizedBox(
                height: 112,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (rawCover != null && rawCover.isNotEmpty)
                      CachedNetworkImage(
                        imageUrl: ApiService.resolveAssetUrl(rawCover),
                        fit: BoxFit.cover,
                        memCacheWidth: 460,
                        placeholder: (_, _) => Container(
                          color: widget.isDark ? EoDesignTokens.bgDark : EoDesignTokens.primaryBlueSoft,
                        ),
                        errorWidget: (_, _, _) => Container(
                          color: widget.isDark ? EoDesignTokens.bgDark : EoDesignTokens.primaryBlueSoft,
                          child: const Icon(Icons.storefront_outlined, color: EoDesignTokens.primaryBlue, size: 30),
                        ),
                      )
                    else
                      Container(
                        color: widget.isDark ? EoDesignTokens.bgDark : EoDesignTokens.primaryBlueSoft,
                        child: const Icon(Icons.storefront_outlined, color: EoDesignTokens.primaryBlue, size: 30),
                      ),
                    if (isVerified)
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.95),
                            borderRadius: BorderRadius.circular(EoDesignTokens.radiusPill),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.verified_rounded, size: 12, color: EoDesignTokens.statusSuccess),
                              SizedBox(width: 4),
                              Text(
                                'Terverifikasi',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: EoDesignTokens.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // Body
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Category Tag
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: widget.isDark
                              ? EoDesignTokens.primaryBlue.withValues(alpha: 0.2)
                              : EoDesignTokens.primaryBlueSoft,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          category,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: EoDesignTokens.primaryBlue,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: EoDesignTokens.headingStyle(widget.isDark, size: 13.5),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 12,
                            color: EoDesignTokens.mutedColor(widget.isDark),
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              location,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: EoDesignTokens.bodyStyle(widget.isDark, size: 11),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          const Icon(Icons.star_rounded, size: 13.5, color: EoDesignTokens.statusWarning),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              reviewCount > 0 ? '$rating ($reviewCount ulasan)' : 'Belum ada ulasan',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: EoDesignTokens.bodyStyle(widget.isDark, size: 11),
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      Text(
                        startingPrice != null && startingPrice.isNotEmpty
                            ? 'Mulai $startingPrice'
                            : 'Harga sesuai brief',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: EoDesignTokens.primaryFontFamily,
                          fontFamilyFallback: EoDesignTokens.fontFallback,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: EoDesignTokens.primaryBlue,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        height: 30,
                        child: OutlinedButton(
                          onPressed: handleOpenProfile,
                          style: EoDesignTokens.secondaryButtonStyle(
                            widget.isDark,
                            padding: EdgeInsets.zero,
                          ),
                          child: const Text(
                            'Lihat Profil',
                            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LocationOptionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  const _LocationOptionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(EoDesignTokens.radiusControl),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? EoDesignTokens.primaryBlueSoft
              : (isDark ? EoDesignTokens.bgDark : EoDesignTokens.bgOffWhite),
          borderRadius: BorderRadius.circular(EoDesignTokens.radiusControl),
          border: Border.all(
            color: selected
                ? EoDesignTokens.primaryBlue
                : EoDesignTokens.cardBorder(isDark),
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 18,
              color: selected ? EoDesignTokens.primaryBlue : EoDesignTokens.mutedColor(isDark),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: EoDesignTokens.headingStyle(isDark, size: 12.5, weight: FontWeight.w600),
                  ),
                  Text(
                    subtitle,
                    style: EoDesignTokens.bodyStyle(isDark, size: 11),
                  ),
                ],
              ),
            ),
            if (selected)
              const Icon(Icons.check_circle_rounded, size: 18, color: EoDesignTokens.primaryBlue),
          ],
        ),
      ),
    );
  }
}
