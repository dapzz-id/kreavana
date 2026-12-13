import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../models/opportunity_model.dart';
import '../../../models/user_model.dart';
import '../../../services/api_service.dart';
import '../../../services/photographer_studio_service.dart';
import '../../../services/profile_completeness_service.dart';
import 'photographer_design_tokens.dart';

/// 1. Visual-First Editorial Studio Hero Banner for Photographers.
class PhotographerHeroBanner extends StatelessWidget {
  final UserModel user;
  final bool isDark;
  final String? featuredPortfolioImageUrl;
  final int portfolioCount;
  final int completedShootsCount;
  final VoidCallback onUploadPhoto;
  final VoidCallback onManagePackagesAndSchedule;

  const PhotographerHeroBanner({
    super.key,
    required this.user,
    required this.isDark,
    this.featuredPortfolioImageUrl,
    required this.portfolioCount,
    required this.completedShootsCount,
    required this.onUploadPhoto,
    required this.onManagePackagesAndSchedule,
  });

  @override
  Widget build(BuildContext context) {
    final name = user.name.trim().isNotEmpty ? user.name.trim() : 'Fotografer';
    final hasBg = featuredPortfolioImageUrl != null &&
        featuredPortfolioImageUrl!.trim().isNotEmpty;
    final isRising = completedShootsCount <= 2 && portfolioCount > 0;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: PhotographerDesignTokens.studioCharcoal,
        borderRadius: BorderRadius.circular(PhotographerDesignTokens.radiusCard),
        border: Border.all(
          color: PhotographerDesignTokens.primaryAccent.withValues(alpha: 0.25),
        ),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: PhotographerDesignTokens.studioCharcoal
                      .withValues(alpha: 0.12),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          if (hasBg)
            Positioned.fill(
              child: CachedNetworkImage(
                imageUrl: ApiService.resolveAssetUrl(featuredPortfolioImageUrl!),
                fit: BoxFit.cover,
                errorWidget: (_, _, _) => Container(
                  color: PhotographerDesignTokens.studioCharcoal,
                ),
              ),
            ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    PhotographerDesignTokens.studioCharcoal
                        .withValues(alpha: hasBg ? 0.92 : 1.0),
                    const Color(0xFF451A03)
                        .withValues(alpha: hasBg ? 0.84 : 0.94),
                    PhotographerDesignTokens.primaryDeep
                        .withValues(alpha: hasBg ? 0.72 : 0.88),
                  ],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _pill(
                      icon: Icons.camera_alt_outlined,
                      label: 'STUDIO FOTOGRAFER',
                      bg: Colors.white.withValues(alpha: 0.14),
                      border: Colors.white.withValues(alpha: 0.28),
                    ),
                    if (user.isCreatorVerified)
                      _pill(
                        icon: Icons.verified_rounded,
                        label: 'Terverifikasi',
                        bg: PhotographerDesignTokens.statusSuccess
                            .withValues(alpha: 0.25),
                        border: PhotographerDesignTokens.statusSuccess
                            .withValues(alpha: 0.6),
                      )
                    else if (isRising)
                      _pill(
                        icon: Icons.auto_awesome_rounded,
                        label: 'Talenta Baru',
                        bg: PhotographerDesignTokens.warmAmber
                            .withValues(alpha: 0.25),
                        border: PhotographerDesignTokens.warmAmber
                            .withValues(alpha: 0.65),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'Halo, $name!',
                  style: const TextStyle(
                    fontFamily: PhotographerDesignTokens.primaryFontFamily,
                    fontFamilyFallback: PhotographerDesignTokens.fontFallback,
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Pantau jadwal pemotretan, progres editing hasil foto, paket layanan, dan kuota penyimpanan cloud Anda dalam satu studio kerja.',
                  style: TextStyle(
                    fontFamily: PhotographerDesignTokens.primaryFontFamily,
                    fontFamilyFallback: PhotographerDesignTokens.fontFallback,
                    fontSize: 13,
                    color: Colors.white.withValues(alpha: 0.82),
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    ElevatedButton.icon(
                      onPressed: onUploadPhoto,
                      icon: const Icon(Icons.add_photo_alternate_outlined,
                          size: 17),
                      label: const Text('Upload Portofolio'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: PhotographerDesignTokens.primaryAccent,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 11),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                              PhotographerDesignTokens.radiusControl),
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: onManagePackagesAndSchedule,
                      icon: const Icon(Icons.tune_rounded, size: 17),
                      label: const Text('Paket & Jadwal Sesi'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.45)),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 11),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                              PhotographerDesignTokens.radiusControl),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _pill({
    required IconData icon,
    required String label,
    required Color bg,
    required Color border,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius:
            BorderRadius.circular(PhotographerDesignTokens.radiusPill),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontFamily: PhotographerDesignTokens.primaryFontFamily,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

/// 2. Four Real Database-Backed KPI Cards (Zero Mockups).
class PhotographerMetricCardsRow extends StatelessWidget {
  final bool isDark;
  final Map<String, dynamic> summary;
  final void Function(String actionKey) onTapCard;

  const PhotographerMetricCardsRow({
    super.key,
    required this.isDark,
    required this.summary,
    required this.onTapCard,
  });

  @override
  Widget build(BuildContext context) {
    final upcoming = (summary['upcoming_shoots_count'] as num?)?.toInt() ?? 0;
    final editing = (summary['editing_queue_count'] as num?)?.toInt() ?? 0;
    final portfolio = (summary['portfolio_count'] as num?)?.toInt() ?? 0;
    final packages = (summary['active_packages_count'] as num?)?.toInt() ?? 0;
    final monthlyIncome =
        summary['monthly_income']?.toString() ?? 'Rp 0';
    final escrowHeld =
        summary['escrow_held_formatted']?.toString() ?? 'Rp 0';

    final accent = PhotographerDesignTokens.accentFor(isDark);
    final cards = [
      (
        label: 'Jadwal Sesi Aktif',
        value: '$upcoming',
        sub: upcoming > 0 ? 'Terkonfirmasi di kontrak' : 'Belum ada sesi aktif',
        icon: Icons.event_available_rounded,
        color: accent,
        action: 'foto_booking',
      ),
      (
        label: 'Antrean Editing',
        value: '$editing',
        sub: editing > 0 ? 'Perlu seleksi / kirim hasil' : 'Semua hasil terkirim',
        icon: Icons.auto_fix_high_rounded,
        color: accent,
        action: 'proyek_saya',
      ),
      (
        label: 'Portofolio & Paket',
        value: '$portfolio / $packages',
        sub: '$portfolio karya • $packages paket aktif',
        icon: Icons.collections_rounded,
        color: accent,
        action: 'foto_galeri',
      ),
      (
        label: 'Pendapatan Bulan Ini',
        value: monthlyIncome,
        sub: 'Escrow tertahan: $escrowHeld',
        icon: Icons.account_balance_wallet_outlined,
        color: accent,
        action: 'pembayaran',
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 680;
        if (isCompact) {
          return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.38,
            ),
            itemCount: cards.length,
            itemBuilder: (_, i) => _buildCard(cards[i]),
          );
        }
        return Row(
          children: [
            for (var i = 0; i < cards.length; i++) ...[
              Expanded(child: _buildCard(cards[i])),
              if (i < cards.length - 1) const SizedBox(width: 12),
            ],
          ],
        );
      },
    );
  }

  Widget _buildCard(
    ({
      String label,
      String value,
      String sub,
      IconData icon,
      Color color,
      String action,
    }) item,
  ) {
    return InkWell(
      onTap: () => onTapCard(item.action),
      borderRadius: BorderRadius.circular(PhotographerDesignTokens.radiusCard),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: PhotographerDesignTokens.cardDecoration(isDark),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    item.label,
                    style: PhotographerDesignTokens.bodyStyle(
                      isDark,
                      size: 12,
                      weight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: item.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(item.icon, size: 17, color: item.color),
                ),
              ],
            ),
            const SizedBox(height: 10),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                item.value,
                style: PhotographerDesignTokens.headingStyle(
                  isDark,
                  size: 21,
                  weight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              item.sub,
              style: PhotographerDesignTokens.bodyStyle(isDark, size: 11),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

/// 3. Upcoming Shoots (Mini Call Sheet + Weekend Availability) & Post-Production Pipeline.
class PhotographerShootsAndPipelineSection extends StatefulWidget {
  final bool isDark;
  final List<Map<String, dynamic>> upcomingShoots;
  final List<Map<String, dynamic>> postProductionQueue;
  final List<Map<String, dynamic>> weekendAvailability;
  final VoidCallback onManageSchedule;
  final VoidCallback onOpenProjects;

  const PhotographerShootsAndPipelineSection({
    super.key,
    required this.isDark,
    required this.upcomingShoots,
    required this.postProductionQueue,
    required this.weekendAvailability,
    required this.onManageSchedule,
    required this.onOpenProjects,
  });

  @override
  State<PhotographerShootsAndPipelineSection> createState() =>
      _PhotographerShootsAndPipelineSectionState();
}

class _PhotographerShootsAndPipelineSectionState
    extends State<PhotographerShootsAndPipelineSection> {
  int _activeTab = 0; // 0 = Jadwal Pemotretan, 1 = Antrean Editing & Kirim

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final currencyFmt = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: PhotographerDesignTokens.cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header + Tab Toggle
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _tabChip(
                    index: 0,
                    label:
                        'Jadwal Pemotretan (${widget.upcomingShoots.length})',
                    icon: Icons.calendar_today_rounded,
                  ),
                  const SizedBox(width: 8),
                  _tabChip(
                    index: 1,
                    label:
                        'Pasca-Pemotretan (${widget.postProductionQueue.length})',
                    icon: Icons.photo_filter_rounded,
                  ),
                ],
              ),
              TextButton.icon(
                onPressed: _activeTab == 0
                    ? widget.onManageSchedule
                    : widget.onOpenProjects,
                style: TextButton.styleFrom(
                  foregroundColor: PhotographerDesignTokens.accentFor(isDark),
                ),
                icon: Icon(
                  _activeTab == 0
                      ? Icons.event_note_rounded
                      : Icons.open_in_new_rounded,
                  size: 15,
                ),
                label: Text(
                  _activeTab == 0 ? 'Atur Kalender' : 'Buka Proyek Saya',
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          if (_activeTab == 0) ...[
            // Weekend availability strip
            if (widget.weekendAvailability.isNotEmpty) ...[
              Text(
                'Ketersediaan Akhir Pekan (Anti Double-Booking)',
                style: PhotographerDesignTokens.bodyStyle(
                  isDark,
                  size: 11.5,
                  weight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: widget.weekendAvailability.map((w) {
                  final status = w['status']?.toString() ?? 'available';
                  final Color color;
                  final String statusText;
                  switch (status) {
                    case 'blocked':
                      color = PhotographerDesignTokens.statusDanger;
                      statusText = 'Diblokir';
                      break;
                    case 'full':
                      color = PhotographerDesignTokens.statusWarning;
                      statusText = 'Penuh';
                      break;
                    case 'booked':
                      color = PhotographerDesignTokens.primaryAccent;
                      statusText =
                          '${w['bookings_count']}/${w['max_capacity']} Sesi';
                      break;
                    default:
                      color = PhotographerDesignTokens.statusSuccess;
                      statusText = 'Tersedia';
                  }
                  return Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: isDark ? 0.16 : 0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: color.withValues(alpha: 0.35)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.circle, size: 8, color: color),
                        const SizedBox(width: 6),
                        Text(
                          '${w['day_label']} · ',
                          style: PhotographerDesignTokens.bodyStyle(
                            isDark,
                            size: 11.5,
                            weight: FontWeight.w600,
                            color: PhotographerDesignTokens.headingColor(isDark),
                          ),
                        ),
                        Text(
                          statusText,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: color,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
            ],

            // Upcoming Shoots Call Sheet List
            if (widget.upcomingShoots.isEmpty)
              _emptyBox(
                icon: Icons.camera_enhance_outlined,
                title: 'Belum ada jadwal pemotretan terkonfirmasi',
                subtitle:
                    'Aktifkan paket fotografi Anda dan lamar peluang proyek agar jadwal sesi muncul di sini.',
              )
            else
              Column(
                children: widget.upcomingShoots.map((s) {
                  final price = (s['agreed_price'] as num?)?.toDouble() ?? 0;
                  final escrow = (s['escrow_amount'] as num?)?.toDouble() ?? 0;
                  final isEscrowSafe = escrow > 0 ||
                      ['paid', 'escrow_held', 'released']
                          .contains(s['payment_status']?.toString());
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: PhotographerDesignTokens.innerBg(isDark),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: PhotographerDesignTokens.cardBorder(isDark),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: PhotographerDesignTokens.primaryAccent
                                .withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.camera_alt_rounded,
                            color: PhotographerDesignTokens.primaryAccent,
                            size: 19,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s['title']?.toString() ?? 'Sesi Pemotretan',
                                style: PhotographerDesignTokens.headingStyle(
                                  isDark,
                                  size: 13.5,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${s['client_name'] ?? 'Klien'} • ${s['scheduled_start_date'] ?? 'Jadwal fleksibel'}',
                                style: PhotographerDesignTokens.bodyStyle(
                                    isDark,
                                    size: 11.5),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              currencyFmt.format(price),
                              style: PhotographerDesignTokens.headingStyle(
                                isDark,
                                size: 12.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: (isEscrowSafe
                                        ? PhotographerDesignTokens.statusSuccess
                                        : PhotographerDesignTokens.statusWarning)
                                    .withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                isEscrowSafe ? 'Escrow Aman' : 'Menunggu DP',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: isEscrowSafe
                                      ? PhotographerDesignTokens.statusSuccess
                                      : PhotographerDesignTokens.statusWarning,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
          ] else ...[
            // Post-Production Pipeline (RAW -> Editing -> Siap Kirim -> ACC)
            if (widget.postProductionQueue.isEmpty)
              _emptyBox(
                icon: Icons.check_circle_outline_rounded,
                title: 'Tidak ada antrean editing tertunda',
                subtitle:
                    'Setelah sesi pemotretan berjalan, progres seleksi RAW, editing, dan upload hasil foto akan dipantau di sini.',
              )
            else
              Column(
                children: widget.postProductionQueue.map((item) {
                  final progress =
                      ((item['worker_progress'] as num?)?.toInt() ?? 0)
                          .clamp(0, 100);
                  final stage = item['stage_label']?.toString() ??
                      'Editing & Retouching';
                  final deliverables =
                      (item['deliverables_count'] as num?)?.toInt() ?? 0;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: PhotographerDesignTokens.innerBg(isDark),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: PhotographerDesignTokens.cardBorder(isDark),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                item['title']?.toString() ?? 'Proyek Foto',
                                style: PhotographerDesignTokens.headingStyle(
                                  isDark,
                                  size: 13.5,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: PhotographerDesignTokens.warmAmber
                                    .withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                stage,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: PhotographerDesignTokens.warmAmber,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: progress / 100,
                            minHeight: 6,
                            backgroundColor:
                                PhotographerDesignTokens.cardBorder(isDark),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              PhotographerDesignTokens.primaryAccent,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Progres $progress% • $deliverables file hasil terunggah',
                              style: PhotographerDesignTokens.bodyStyle(
                                  isDark,
                                  size: 11),
                            ),
                            InkWell(
                              onTap: widget.onOpenProjects,
                              child: const Text(
                                'Upload Hasil →',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: PhotographerDesignTokens.primaryAccent,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
          ],
        ],
      ),
    );
  }

  Widget _tabChip({
    required int index,
    required String label,
    required IconData icon,
  }) {
    final selected = _activeTab == index;
    final isDark = widget.isDark;
    return InkWell(
      onTap: () => setState(() => _activeTab = index),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? PhotographerDesignTokens.primaryAccent
              : PhotographerDesignTokens.innerBg(isDark),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: selected
                  ? Colors.white
                  : PhotographerDesignTokens.mutedColor(isDark),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected
                    ? Colors.white
                    : PhotographerDesignTokens.headingColor(isDark),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyBox({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    final isDark = widget.isDark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
      decoration: BoxDecoration(
        color: PhotographerDesignTokens.innerBg(isDark),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: PhotographerDesignTokens.cardBorder(isDark),
        ),
      ),
      child: Column(
        children: [
          Icon(icon,
              size: 30, color: PhotographerDesignTokens.mutedColor(isDark)),
          const SizedBox(height: 8),
          Text(
            title,
            style: PhotographerDesignTokens.headingStyle(isDark, size: 13.5),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: PhotographerDesignTokens.bodyStyle(isDark, size: 12),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

/// 4. Visual Portfolio Showcase Strip (Real portfolio_items from DB).
class PhotographerPortfolioShowcaseSection extends StatelessWidget {
  final bool isDark;
  final List<Map<String, dynamic>> recentPortfolio;
  final VoidCallback onUploadPhoto;
  final VoidCallback onOpenGallery;

  const PhotographerPortfolioShowcaseSection({
    super.key,
    required this.isDark,
    required this.recentPortfolio,
    required this.onUploadPhoto,
    required this.onOpenGallery,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: PhotographerDesignTokens.cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Galeri Portofolio Terbaru',
                    style: PhotographerDesignTokens.headingStyle(isDark,
                        size: 15.5),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Karya visual yang tampil langsung ke calon klien & EO',
                    style: PhotographerDesignTokens.bodyStyle(isDark, size: 12),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    onPressed: onOpenGallery,
                    style: TextButton.styleFrom(
                      foregroundColor:
                          PhotographerDesignTokens.accentFor(isDark),
                    ),
                    child: const Text('Lihat Galeri'),
                  ),
                  const SizedBox(width: 4),
                  ElevatedButton.icon(
                    onPressed: onUploadPhoto,
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: const Text('Tambah'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: PhotographerDesignTokens.primaryAccent,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (recentPortfolio.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: PhotographerDesignTokens.primaryAccent
                    .withValues(alpha: isDark ? 0.12 : 0.05),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: PhotographerDesignTokens.primaryAccent
                      .withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.auto_awesome_rounded,
                    color: PhotographerDesignTokens.primaryAccent,
                    size: 28,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Mulai Bangun Etalase Foto Anda',
                          style: PhotographerDesignTokens.headingStyle(isDark,
                              size: 13.5),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Upload minimal 1 karya foto terbaik agar profil Anda otomatis muncul di kategori Talenta Baru meskipun rating masih 0.',
                          style: PhotographerDesignTokens.bodyStyle(isDark,
                              size: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth < 520 ? 2 : 3;
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: cols,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 1.32,
                  ),
                  itemCount: recentPortfolio.length,
                  itemBuilder: (_, idx) {
                    final item = recentPortfolio[idx];
                    final rawUrl = item['image_url']?.toString() ?? '';
                    return InkWell(
                      onTap: onOpenGallery,
                      borderRadius: BorderRadius.circular(10),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (rawUrl.isNotEmpty)
                              CachedNetworkImage(
                                imageUrl: ApiService.resolveAssetUrl(rawUrl),
                                fit: BoxFit.cover,
                                errorWidget: (_, _, _) => Container(
                                  color: PhotographerDesignTokens.cardBorder(
                                      isDark),
                                  child: const Icon(Icons.broken_image_outlined),
                                ),
                              )
                            else
                              Container(
                                color:
                                    PhotographerDesignTokens.cardBorder(isDark),
                                child: const Icon(Icons.photo_outlined),
                              ),
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 6),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.bottomCenter,
                                    end: Alignment.topCenter,
                                    colors: [
                                      Colors.black.withValues(alpha: 0.78),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                                child: Text(
                                  item['title']?.toString() ?? 'Karya Foto',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
        ],
      ),
    );
  }
}

/// 5. Active Photography Opportunities Feed with Map Shortcut.
class PhotographerOpportunitiesSection extends StatelessWidget {
  final bool isDark;
  final List<OpportunityModel> opportunities;
  final void Function(OpportunityModel opp) onTapOpportunity;
  final VoidCallback onOpenMap;
  final VoidCallback onViewAll;

  const PhotographerOpportunitiesSection({
    super.key,
    required this.isDark,
    required this.opportunities,
    required this.onTapOpportunity,
    required this.onOpenMap,
    required this.onViewAll,
  });

  @override
  Widget build(BuildContext context) {
    final photoOpps = opportunities.where((o) {
      final slug = o.subRoleSlug.toLowerCase();
      final title = o.title.toLowerCase();
      final matchesRole = slug.contains('photo') ||
          slug.contains('foto') ||
          title.contains('foto') ||
          title.contains('photo') ||
          o.requirements.any((r) =>
              r.subRoleSlug.toLowerCase().contains('photo') ||
              r.subRoleSlug.toLowerCase().contains('foto'));
      return matchesRole;
    }).toList();

    final displayList =
        (photoOpps.isNotEmpty ? photoOpps : opportunities).take(4).toList();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: PhotographerDesignTokens.cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Peluang Pemotretan Aktif',
                    style: PhotographerDesignTokens.headingStyle(isDark,
                        size: 15.5),
                  ),
                  Text(
                    'Event & kebutuhan foto yang masih terbuka untuk dilamar',
                    style: PhotographerDesignTokens.bodyStyle(isDark, size: 12),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OutlinedButton.icon(
                    onPressed: onOpenMap,
                    style: OutlinedButton.styleFrom(
                      foregroundColor:
                          PhotographerDesignTokens.accentFor(isDark),
                      side: BorderSide(
                        color: PhotographerDesignTokens.cardBorder(isDark),
                      ),
                    ),
                    icon: const Icon(Icons.map_outlined, size: 15),
                    label: const Text('Peta Lokasi',
                        style: TextStyle(fontSize: 12)),
                  ),
                  const SizedBox(width: 6),
                  TextButton(
                    onPressed: onViewAll,
                    style: TextButton.styleFrom(
                      foregroundColor:
                          PhotographerDesignTokens.accentFor(isDark),
                    ),
                    child: const Text('Lihat Semua'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (displayList.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Center(
                child: Text(
                  'Belum ada peluang fotografi terbuka saat ini.',
                  style: PhotographerDesignTokens.bodyStyle(isDark, size: 12.5),
                ),
              ),
            )
          else
            Column(
              children: displayList.map((opp) {
                return InkWell(
                  onTap: () => onTapOpportunity(opp),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: PhotographerDesignTokens.innerBg(isDark),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: PhotographerDesignTokens.cardBorder(isDark),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                opp.title,
                                style: PhotographerDesignTokens.headingStyle(
                                    isDark,
                                    size: 13.5),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${opp.location ?? 'Indonesia'} • ${opp.budgetRange ?? 'Budget Fleksibel'}',
                                style: PhotographerDesignTokens.bodyStyle(
                                    isDark,
                                    size: 11.5),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: PhotographerDesignTokens.primaryAccent,
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }
}

/// 6. Right Studio Sidebar Panel: Profile Completeness, Gear & Niches, Cloud Storage Meter, Quick Actions, Reputation.
class PhotographerRightSidebarPanel extends StatelessWidget {
  final UserModel user;
  final bool isDark;
  final Map<String, dynamic> summary;
  final Map<String, dynamic> studioProfile;
  final VoidCallback onViewProfile;
  final VoidCallback onStudioProfileUpdated;
  final VoidCallback onOpenStorage;
  final void Function(String actionKey) onTapQuickAction;

  const PhotographerRightSidebarPanel({
    super.key,
    required this.user,
    required this.isDark,
    required this.summary,
    required this.studioProfile,
    required this.onViewProfile,
    required this.onStudioProfileUpdated,
    required this.onOpenStorage,
    required this.onTapQuickAction,
  });

  @override
  Widget build(BuildContext context) {
    final accent = PhotographerDesignTokens.accentFor(isDark);
    final completeness = ProfileCompleteness.calculate(user);

    final gear = ((studioProfile['photography_gear'] as List?) ?? const [])
        .map((e) => e.toString())
        .toList();
    final niches = ((studioProfile['photography_niches'] as List?) ?? const [])
        .map((e) => e.toString())
        .toList();
    final areas =
        ((studioProfile['photography_service_areas'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList();

    final usedBytes = (summary['used_storage_bytes'] as num?)?.toInt() ??
        user.usedStorageBytes;
    final limitBytes = (summary['storage_limit_bytes'] as num?)?.toInt() ??
        user.storageLimitBytes;
    final pct = (summary['storage_usage_percent'] as num?)?.toInt() ??
        (limitBytes > 0 ? ((usedBytes / limitBytes) * 100).round().clamp(0, 100) : 0);

    final avgRating = (summary['average_rating'] as num?)?.toDouble() ?? 0.0;
    final totalReviews = (summary['total_reviews'] as num?)?.toInt() ?? 0;
    final completedShoots =
        (summary['completed_shoots_count'] as num?)?.toInt() ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Kartu Profil & Bar Progress Kelengkapan Profil (Konsisten Lintas Role)
        Container(
          padding: const EdgeInsets.all(18),
          decoration: PhotographerDesignTokens.cardDecoration(isDark),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: accent.withValues(alpha: isDark ? 0.2 : 0.12),
                    backgroundImage: user.avatarUrl?.isNotEmpty == true
                        ? CachedNetworkImageProvider(
                            ApiService.resolveAssetUrl(user.avatarUrl!),
                          )
                        : null,
                    child: user.avatarUrl?.isNotEmpty != true
                        ? Icon(Icons.person_rounded, color: accent, size: 22)
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PhotographerDesignTokens.headingStyle(
                            isDark,
                            size: 14,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Fotografer',
                          style: PhotographerDesignTokens.bodyStyle(
                            isDark,
                            size: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: onViewProfile,
                    style: TextButton.styleFrom(
                      foregroundColor: accent,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text(
                      'Profil',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Kelengkapan profil',
                    style: PhotographerDesignTokens.bodyStyle(
                      isDark,
                      size: 11.5,
                    ),
                  ),
                  Text(
                    '${completeness.percentage}%',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: accent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: (completeness.percentage / 100.0).clamp(0.0, 1.0),
                  minHeight: 6,
                  backgroundColor: PhotographerDesignTokens.cardBorder(isDark),
                  valueColor: AlwaysStoppedAnimation<Color>(accent),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => ProfileCompleteness.showChecklistModal(
                    context,
                    user,
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: accent,
                    side: BorderSide(
                      color: PhotographerDesignTokens.cardBorder(isDark),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        PhotographerDesignTokens.radiusControl,
                      ),
                    ),
                  ),
                  child: const Text(
                    'Lengkapi Profil',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 2. Kartu Gear & Spesialisasi Foto (Murni Identitas Teknis Fotografer)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: PhotographerDesignTokens.cardDecoration(isDark),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Gear & Spesialisasi Foto',
                    style: PhotographerDesignTokens.headingStyle(isDark,
                        size: 14.5),
                  ),
                  TextButton(
                    onPressed: () =>
                        _showEditStudioDialog(context, gear, niches, areas),
                    style: TextButton.styleFrom(
                      foregroundColor: accent,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text(
                      'Edit',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _chipSection(
                title: 'Niche Fotografi',
                items: niches,
                emptyLabel: 'Belum diatur (misal: Wedding, Produk, Wisuda)',
                color: accent,
              ),
              const SizedBox(height: 10),
              _chipSection(
                title: 'Kamera & Gear Utama',
                items: gear,
                emptyLabel: 'Belum diisi (misal: Sony A7IV, 85mm f/1.4)',
                color: accent,
              ),
              const SizedBox(height: 10),
              _chipSection(
                title: 'Cakupan Area',
                items: areas,
                emptyLabel: 'Belum diatur (misal: Jabodetabek, Bandung)',
                color: accent,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 3. Cloud Storage Quota Meter (Critical for Hi-Res Photographers)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: PhotographerDesignTokens.cardDecoration(isDark),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.cloud_done_outlined,
                        size: 18,
                        color: accent,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Cloud Storage Foto',
                        style: PhotographerDesignTokens.headingStyle(isDark,
                            size: 14),
                      ),
                    ],
                  ),
                  Text(
                    '$pct%',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: pct >= 85
                          ? PhotographerDesignTokens.statusDanger
                          : accent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: (pct / 100).clamp(0.0, 1.0),
                  minHeight: 7,
                  backgroundColor: PhotographerDesignTokens.cardBorder(isDark),
                  valueColor: AlwaysStoppedAnimation<Color>(
                    pct >= 85
                        ? PhotographerDesignTokens.statusDanger
                        : accent,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${PhotographerDesignTokens.formatBytes(usedBytes)} terpakai dari ${PhotographerDesignTokens.formatBytes(limitBytes)} (MinIO/S3 — tidak memakan memori internal perangkat).',
                style: PhotographerDesignTokens.bodyStyle(isDark, size: 11.5),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: onOpenStorage,
                icon: const Icon(Icons.folder_open_rounded, size: 15),
                label: const Text('Kelola File & Cache',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: accent,
                  side: BorderSide(
                    color: PhotographerDesignTokens.cardBorder(isDark),
                  ),
                  minimumSize: const Size(double.infinity, 36),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // C. Quick Studio Actions
        Container(
          padding: const EdgeInsets.all(16),
          decoration: PhotographerDesignTokens.cardDecoration(isDark),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Aksi Cepat Studio',
                style:
                    PhotographerDesignTokens.headingStyle(isDark, size: 14.5),
              ),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 2.2,
                children: [
                  _quickActionBtn(Icons.payments_outlined, 'Paket Foto',
                      () => onTapQuickAction('foto_paket')),
                  _quickActionBtn(Icons.calendar_month_outlined, 'Kapasitas',
                      () => onTapQuickAction('kapasitas_jadwal')),
                  _quickActionBtn(Icons.handshake_outlined, 'Tim MUA/Video',
                      () => onTapQuickAction('kolaborasi')),
                  _quickActionBtn(Icons.map_outlined, 'Peta Job',
                      () => onTapQuickAction('peluang_lokasi')),
                  _quickActionBtn(Icons.storefront_outlined, 'Jual Preset',
                      () => onTapQuickAction('marketplace')),
                  _quickActionBtn(Icons.account_balance_wallet_outlined,
                      'Tarik Saldo', () => onTapQuickAction('pembayaran')),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // D. Reputation & Verified Completions Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: PhotographerDesignTokens.cardDecoration(isDark),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Reputasi Fotografer',
                    style: PhotographerDesignTokens.headingStyle(isDark,
                        size: 14.5),
                  ),
                  Row(
                    children: [
                      const Icon(Icons.star_rounded,
                          size: 17, color: Colors.amber),
                      const SizedBox(width: 4),
                      Text(
                        avgRating > 0 ? avgRating.toStringAsFixed(1) : '0.0',
                        style: PhotographerDesignTokens.headingStyle(isDark,
                            size: 14),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '$totalReviews ulasan terverifikasi • $completedShoots sesi foto selesai',
                style: PhotographerDesignTokens.bodyStyle(isDark, size: 12),
              ),
              const SizedBox(height: 6),
              Text(
                'Sesi yang selesai tanpa rating klien tetap tercatat dan menaikkan peringkat rekomendasi Anda secara otomatis setelah 7 hari.',
                style: PhotographerDesignTokens.bodyStyle(isDark, size: 11),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _chipSection({
    required String title,
    required List<String> items,
    required String emptyLabel,
    required Color color,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: PhotographerDesignTokens.bodyStyle(
            isDark,
            size: 11,
            weight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 5),
        if (items.isEmpty)
          Text(
            emptyLabel,
            style: PhotographerDesignTokens.bodyStyle(isDark, size: 11.5),
          )
        else
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: items.map((label) {
              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: isDark ? 0.16 : 0.09),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: color.withValues(alpha: 0.3)),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white : color,
                  ),
                ),
              );
            }).toList(),
          ),
      ],
    );
  }

  Widget _quickActionBtn(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: PhotographerDesignTokens.innerBg(isDark),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: PhotographerDesignTokens.cardBorder(isDark),
          ),
        ),
        child: Row(
          children: [
            Icon(icon,
                size: 16, color: PhotographerDesignTokens.primaryAccent),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                label,
                style: PhotographerDesignTokens.headingStyle(
                  isDark,
                  size: 11.5,
                  weight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showEditStudioDialog(
    BuildContext context,
    List<String> initialGear,
    List<String> initialNiches,
    List<String> initialAreas,
  ) async {
    final gearCtrl = TextEditingController(text: initialGear.join(', '));
    final areaCtrl = TextEditingController(text: initialAreas.join(', '));
    final selectedNiches = Set<String>.from(initialNiches);
    const presetNiches = [
      'Wedding',
      'Prewedding',
      'Produk & UMKM',
      'Event & Konser',
      'Wisuda',
      'Potret & Studio',
      'Arsitektur & Properti',
      'Kuliner (F&B)',
      'Fashion',
    ];

    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Atur Gear & Spesialisasi Fotografi'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Pilih Niche Fotografi Anda:',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: presetNiches.map((niche) {
                    final selected = selectedNiches.contains(niche);
                    return FilterChip(
                      label: Text(niche, style: const TextStyle(fontSize: 11.5)),
                      selected: selected,
                      onSelected: (v) {
                        setDialogState(() {
                          if (v) {
                            selectedNiches.add(niche);
                          } else {
                            selectedNiches.remove(niche);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: gearCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Daftar Kamera, Lensa & Lighting (pisahkan koma)',
                    hintText: 'Sony A7IV, 85mm f/1.4, Godox AD200',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: areaCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Cakupan Area Layanan (pisahkan koma)',
                    hintText: 'Jakarta, Bekasi, Bandung',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(dialogCtx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      setDialogState(() => saving = true);
                      final gearList = gearCtrl.text
                          .split(',')
                          .map((e) => e.trim())
                          .where((e) => e.isNotEmpty)
                          .toList();
                      final areaList = areaCtrl.text
                          .split(',')
                          .map((e) => e.trim())
                          .where((e) => e.isNotEmpty)
                          .toList();
                      final res =
                          await PhotographerStudioService.updateStudioProfile(
                        gear: gearList,
                        niches: selectedNiches.toList(),
                        serviceAreas: areaList,
                      );
                      if (!dialogCtx.mounted) return;
                      Navigator.pop(dialogCtx);
                      if (res['status'] == true) {
                        onStudioProfileUpdated();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                  'Profil gear & spesialisasi berhasil disimpan.'),
                            ),
                          );
                        }
                      } else if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(res['message']?.toString() ??
                                'Gagal menyimpan profil studio.'),
                          ),
                        );
                      }
                    },
              child: Text(saving ? 'Menyimpan...' : 'Simpan'),
            ),
          ],
        ),
      ),
    );
    gearCtrl.dispose();
    areaCtrl.dispose();
  }
}
