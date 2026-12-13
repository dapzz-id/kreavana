import 'package:flutter/material.dart';
import '../../../models/opportunity_model.dart';
import '../../../models/user_model.dart';
import '../../../services/videographer_studio_service.dart';
import '../../../services/profile_completeness_service.dart';
import 'videographer_design_tokens.dart';

/// 1. Cinema Production Suite Hero Banner for Videographer
class VideographerHeroBanner extends StatelessWidget {
  final UserModel user;
  final bool isDark;
  final VoidCallback onUploadShowreel;
  final VoidCallback onManagePackages;

  const VideographerHeroBanner({
    super.key,
    required this.user,
    required this.isDark,
    required this.onUploadShowreel,
    required this.onManagePackages,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isCompact = screenWidth < 600;
    final name = user.name.trim().isNotEmpty ? user.name.trim() : 'Videografer';

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isCompact ? 18 : 24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            VideographerDesignTokens.studioCharcoal,
            VideographerDesignTokens.studioSlate,
            VideographerDesignTokens.primaryDeep,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: VideographerDesignTokens.primaryBright.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.2),
                  ),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.fiber_manual_record_rounded,
                        size: 10, color: Color(0xFFFB7185)),
                    SizedBox(width: 6),
                    Text(
                      'STUDIO PRODUKSI VIDEOGRAFER',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              if (user.isVerified)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: VideographerDesignTokens.statusSuccess
                        .withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.verified_rounded,
                          size: 13, color: Color(0xFF86EFAC)),
                      SizedBox(width: 4),
                      Text(
                        'Terverifikasi',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFDCFCE7),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Halo, $name!',
            style: TextStyle(
              fontFamily: VideographerDesignTokens.primaryFontFamily,
              fontSize: isCompact ? 20 : 24,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Pantau jadwal syuting, pipeline editing & color grading, paket video, serta kuota cloud footage Anda dalam satu suite produksi.',
            style: TextStyle(
              fontSize: isCompact ? 12.5 : 13.5,
              color: Colors.white.withValues(alpha: 0.84),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              ElevatedButton.icon(
                onPressed: onUploadShowreel,
                style: ElevatedButton.styleFrom(
                  backgroundColor: VideographerDesignTokens.primaryBright,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.video_library_outlined, size: 17),
                label: const Text(
                  'Upload Showreel',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
              OutlinedButton.icon(
                onPressed: onManagePackages,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.movie_creation_outlined, size: 17),
                label: const Text(
                  'Paket & Jadwal Syuting',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 2. Real Database-Backed 4 KPI Cards (1-Tone Cinema Crimson)
class VideographerKpiRow extends StatelessWidget {
  final bool isDark;
  final Map<String, dynamic> summary;
  final VoidCallback onTapShoots;
  final VoidCallback onTapPipeline;
  final VoidCallback onTapShowreel;
  final VoidCallback onTapWallet;

  const VideographerKpiRow({
    super.key,
    required this.isDark,
    required this.summary,
    required this.onTapShoots,
    required this.onTapPipeline,
    required this.onTapShowreel,
    required this.onTapWallet,
  });

  @override
  Widget build(BuildContext context) {
    final shoots = (summary['upcoming_shoots_count'] as num?)?.toInt() ?? 0;
    final nextDays = summary['next_shoot_countdown_days'];
    final pipeline = (summary['post_production_count'] as num?)?.toInt() ?? 0;
    final showreels = (summary['showreel_count'] as num?)?.toInt() ?? 0;
    final packages = (summary['active_packages_count'] as num?)?.toInt() ?? 0;
    final income = (summary['monthly_income'] ?? 'Rp 0').toString();
    final escrow = (summary['escrow_held_formatted'] ?? 'Rp 0').toString();

    final accent = VideographerDesignTokens.accentFor(isDark);
    final shootSubtitle = nextDays is num
        ? (nextDays == 0
            ? 'Syuting terdekat: Hari Ini'
            : 'Syuting terdekat: H-${nextDays.toInt()}')
        : (shoots > 0 ? 'Call sheet terjadwal' : 'Belum ada jadwal syuting');

    final items = [
      (
        label: 'Jadwal Syuting Aktif',
        value: '$shoots',
        sub: shootSubtitle,
        icon: Icons.videocam_outlined,
        onTap: onTapShoots,
      ),
      (
        label: 'Pipeline Editing',
        value: '$pipeline',
        sub: pipeline > 0
            ? 'Rough cut / color grading'
            : 'Semua render terkirim',
        icon: Icons.movie_edit,
        onTap: onTapPipeline,
      ),
      (
        label: 'Showreel & Paket',
        value: '$showreels / $packages',
        sub: '$showreels video · $packages paket aktif',
        icon: Icons.video_collection_outlined,
        onTap: onTapShowreel,
      ),
      (
        label: 'Pendapatan Bulan Ini',
        value: income,
        sub: 'Escrow tertahan: $escrow',
        icon: Icons.account_balance_wallet_outlined,
        onTap: onTapWallet,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth > 780
            ? 4
            : (constraints.maxWidth > 460 ? 2 : 1);
        const gap = 12.0;
        final cardWidth = (constraints.maxWidth - (gap * (cols - 1))) / cols;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: items.map((item) {
            return SizedBox(
              width: cardWidth,
              child: InkWell(
                onTap: item.onTap,
                borderRadius:
                    BorderRadius.circular(VideographerDesignTokens.radiusCard),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: VideographerDesignTokens.cardDecoration(isDark),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.label,
                              style: VideographerDesignTokens.bodyStyle(
                                isDark,
                                size: 12,
                                weight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(item.icon, size: 16, color: accent),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        item.value,
                        style: VideographerDesignTokens.headingStyle(
                          isDark,
                          size: 20,
                          weight: FontWeight.w800,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.sub,
                        style: VideographerDesignTokens.bodyStyle(
                          isDark,
                          size: 11.5,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

/// 3. Production Suite Card: Tab 1 (Call Sheet Syuting) & Tab 2 (4-Stage Video Post-Production)
class VideographerProductionSuiteCard extends StatefulWidget {
  final bool isDark;
  final List<Map<String, dynamic>> upcomingShoots;
  final List<Map<String, dynamic>> postProductionPipeline;
  final VoidCallback onOpenAllProjects;
  final VoidCallback onOpenSchedule;

  const VideographerProductionSuiteCard({
    super.key,
    required this.isDark,
    required this.upcomingShoots,
    required this.postProductionPipeline,
    required this.onOpenAllProjects,
    required this.onOpenSchedule,
  });

  @override
  State<VideographerProductionSuiteCard> createState() =>
      _VideographerProductionSuiteCardState();
}

class _VideographerProductionSuiteCardState
    extends State<VideographerProductionSuiteCard> {
  int _activeTab = 0; // 0 = Call Sheet Syuting, 1 = Pipeline Pascaproduksi

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final accent = VideographerDesignTokens.accentFor(isDark);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: VideographerDesignTokens.cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 10,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _tabButton(
                    index: 0,
                    label:
                        'Jadwal Syuting (${widget.upcomingShoots.length})',
                    icon: Icons.videocam_outlined,
                  ),
                  const SizedBox(width: 8),
                  _tabButton(
                    index: 1,
                    label:
                        'Pipeline Editing (${widget.postProductionPipeline.length})',
                    icon: Icons.movie_edit,
                  ),
                ],
              ),
              TextButton.icon(
                onPressed: widget.onOpenAllProjects,
                style: TextButton.styleFrom(foregroundColor: accent),
                icon: const Icon(Icons.open_in_new_rounded, size: 15),
                label: const Text(
                  'Semua Proyek',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_activeTab == 0) _buildShootsList(isDark) else _buildPipelineList(isDark),
        ],
      ),
    );
  }

  Widget _tabButton({
    required int index,
    required String label,
    required IconData icon,
  }) {
    final selected = _activeTab == index;
    final isDark = widget.isDark;
    final accent = VideographerDesignTokens.accentFor(isDark);
    return InkWell(
      onTap: () => setState(() => _activeTab = index),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? accent : VideographerDesignTokens.innerBg(isDark),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected
                ? accent
                : VideographerDesignTokens.cardBorder(isDark),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: selected
                  ? Colors.white
                  : VideographerDesignTokens.mutedColor(isDark),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected
                    ? Colors.white
                    : VideographerDesignTokens.headingColor(isDark),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildShootsList(bool isDark) {
    final accent = VideographerDesignTokens.accentFor(isDark);
    if (widget.upcomingShoots.isEmpty) {
      return _emptyBox(
        icon: Icons.videocam_off_outlined,
        title: 'Belum Ada Jadwal Syuting Terdaftar',
        subtitle:
            'Saat klien mengonfirmasi kontrak produksi video, call sheet & status escrow akan otomatis tampil di sini.',
        ctaLabel: 'Atur Kapasitas Syuting',
        onTap: widget.onOpenSchedule,
        isDark: isDark,
      );
    }

    return Column(
      children: widget.upcomingShoots.map((shoot) {
        final title = (shoot['title'] ?? 'Produksi Video').toString();
        final client = (shoot['client_name'] ?? 'Klien Kreavana').toString();
        final startDate = (shoot['scheduled_start_date'] ?? '-').toString();
        final countdown =
            (shoot['countdown_label'] ?? 'Jadwal Fleksibel').toString();
        final daysRemaining = shoot['days_remaining'] is num
            ? (shoot['days_remaining'] as num).toInt()
            : null;
        final paymentStatus = (shoot['payment_status'] ?? 'unpaid').toString();
        final isEscrow =
            paymentStatus == 'escrow_held' || paymentStatus == 'paid';
        final isUrgent =
            daysRemaining != null && daysRemaining >= 0 && daysRemaining <= 5;
        final badgeColor = isUrgent
            ? VideographerDesignTokens.statusWarning
            : accent;

        return InkWell(
          onTap: widget.onOpenAllProjects,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: VideographerDesignTokens.innerBg(isDark),
              borderRadius: BorderRadius.circular(10),
              border:
                  Border.all(color: VideographerDesignTokens.cardBorder(isDark)),
            ),
            child: Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    countdown,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: badgeColor,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: VideographerDesignTokens.headingStyle(
                          isDark,
                          size: 13.5,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Klien: $client • Tanggal: $startDate',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: VideographerDesignTokens.bodyStyle(
                          isDark,
                          size: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: (isEscrow
                            ? VideographerDesignTokens.statusSuccess
                            : VideographerDesignTokens.statusWarning)
                        .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    isEscrow ? 'Escrow Aman' : 'Menunggu DP',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: isEscrow
                          ? VideographerDesignTokens.statusSuccess
                          : VideographerDesignTokens.statusWarning,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildPipelineList(bool isDark) {
    final accent = VideographerDesignTokens.accentFor(isDark);
    if (widget.postProductionPipeline.isEmpty) {
      return _emptyBox(
        icon: Icons.check_circle_outline_rounded,
        title: 'Tidak Ada Antrean Editing Aktif',
        subtitle:
            'Semua proyek pascaproduksi, color grading, dan render final Anda sudah selesai dikirim.',
        ctaLabel: 'Buka Proyek Saya',
        onTap: widget.onOpenAllProjects,
        isDark: isDark,
      );
    }

    return Column(
      children: widget.postProductionPipeline.map((item) {
        final title = (item['title'] ?? 'Produksi Video').toString();
        final stage =
            (item['stage_label'] ?? 'Assembly & Rough Cut').toString();
        final progress =
            ((item['worker_progress'] as num?)?.toInt() ?? 0).clamp(0, 100);
        final deliverables =
            (item['deliverables_count'] as num?)?.toInt() ?? 0;

        return InkWell(
          onTap: widget.onOpenAllProjects,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: VideographerDesignTokens.innerBg(isDark),
              borderRadius: BorderRadius.circular(10),
              border:
                  Border.all(color: VideographerDesignTokens.cardBorder(isDark)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: VideographerDesignTokens.headingStyle(
                          isDark,
                          size: 13.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        stage,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: progress / 100.0,
                          minHeight: 6,
                          backgroundColor:
                              VideographerDesignTokens.cardBorder(isDark),
                          valueColor: AlwaysStoppedAnimation<Color>(accent),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '$progress%',
                      style: VideographerDesignTokens.headingStyle(
                        isDark,
                        size: 12,
                      ),
                    ),
                  ],
                ),
                if (deliverables > 0) ...[
                  const SizedBox(height: 5),
                  Text(
                    '$deliverables file draft/master telah diunggah ke Cloud Kreavana',
                    style: VideographerDesignTokens.bodyStyle(
                      isDark,
                      size: 11,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _emptyBox({
    required IconData icon,
    required String title,
    required String subtitle,
    required String ctaLabel,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    final accent = VideographerDesignTokens.accentFor(isDark);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      decoration: BoxDecoration(
        color: VideographerDesignTokens.innerBg(isDark),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: VideographerDesignTokens.cardBorder(isDark)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 28, color: VideographerDesignTokens.mutedColor(isDark)),
          const SizedBox(height: 8),
          Text(
            title,
            style: VideographerDesignTokens.headingStyle(isDark, size: 13.5),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: VideographerDesignTokens.bodyStyle(
              isDark,
              size: 12,
              height: 1.4,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: onTap,
            style: OutlinedButton.styleFrom(
              foregroundColor: accent,
              side: BorderSide(color: accent.withValues(alpha: 0.45)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(ctaLabel),
          ),
        ],
      ),
    );
  }
}

/// 4. Showreel & Portfolio Grid Preview (100% DB)
class VideographerShowreelCard extends StatelessWidget {
  final bool isDark;
  final List<Map<String, dynamic>> items;
  final VoidCallback onUpload;
  final VoidCallback onOpenGallery;

  const VideographerShowreelCard({
    super.key,
    required this.isDark,
    required this.items,
    required this.onUpload,
    required this.onOpenGallery,
  });

  @override
  Widget build(BuildContext context) {
    final accent = VideographerDesignTokens.accentFor(isDark);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: VideographerDesignTokens.cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.play_circle_outline_rounded, size: 18, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Showreel & Portofolio Video Terbaru',
                  style: VideographerDesignTokens.headingStyle(isDark, size: 15),
                ),
              ),
              TextButton(
                onPressed: onOpenGallery,
                style: TextButton.styleFrom(foregroundColor: accent),
                child: const Text(
                  'Lihat Galeri',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (items.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: VideographerDesignTokens.innerBg(isDark),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: VideographerDesignTokens.cardBorder(isDark),
                ),
              ),
              child: Column(
                children: [
                  Icon(Icons.movie_creation_outlined,
                      size: 28,
                      color: VideographerDesignTokens.mutedColor(isDark)),
                  const SizedBox(height: 8),
                  Text(
                    'Belum Ada Showreel Diunggah',
                    style:
                        VideographerDesignTokens.headingStyle(isDark, size: 13),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Unggah cuplikan showreel 15–60 detik agar klien & EO melihat gaya sinematografi Anda.',
                    style:
                        VideographerDesignTokens.bodyStyle(isDark, size: 11.5),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: onUpload,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      elevation: 0,
                    ),
                    icon: const Icon(Icons.upload_rounded, size: 15),
                    label: const Text('Upload Showreel'),
                  ),
                ],
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth > 680 ? 3 : 2;
                const gap = 10.0;
                final w = (constraints.maxWidth - (gap * (cols - 1))) / cols;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: items.take(6).map((p) {
                    final title = (p['title'] ?? 'Showreel').toString();
                    final category = (p['category'] ?? 'Videografi').toString();
                    final img = (p['image_url'] ?? '').toString();
                    return InkWell(
                      onTap: onOpenGallery,
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: w,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: AspectRatio(
                                aspectRatio: 16 / 9,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    if (img.isNotEmpty)
                                      Image.network(
                                        img,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, _, _) =>
                                            _placeholderThumb(isDark),
                                      )
                                    else
                                      _placeholderThumb(isDark),
                                    Center(
                                      child: Container(
                                        padding: const EdgeInsets.all(6),
                                        decoration: BoxDecoration(
                                          color: Colors.black
                                              .withValues(alpha: 0.55),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.play_arrow_rounded,
                                          size: 20,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: VideographerDesignTokens.headingStyle(
                                isDark,
                                size: 12.5,
                              ),
                            ),
                            Text(
                              category,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: VideographerDesignTokens.bodyStyle(
                                isDark,
                                size: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _placeholderThumb(bool isDark) {
    return Container(
      color: VideographerDesignTokens.innerBg(isDark),
      child: Icon(
        Icons.videocam_outlined,
        color: VideographerDesignTokens.mutedColor(isDark),
      ),
    );
  }
}

/// 5. Videography Opportunities Card (Real DB)
class VideographerOpportunitiesCard extends StatelessWidget {
  final bool isDark;
  final List<OpportunityModel> opportunities;
  final VoidCallback onExploreAll;
  final ValueChanged<OpportunityModel> onTapOpportunity;

  const VideographerOpportunitiesCard({
    super.key,
    required this.isDark,
    required this.opportunities,
    required this.onExploreAll,
    required this.onTapOpportunity,
  });

  @override
  Widget build(BuildContext context) {
    final accent = VideographerDesignTokens.accentFor(isDark);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: VideographerDesignTokens.cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.work_outline_rounded, size: 18, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Peluang Produksi Video Rekomendasi',
                  style: VideographerDesignTokens.headingStyle(isDark, size: 15),
                ),
              ),
              TextButton(
                onPressed: onExploreAll,
                style: TextButton.styleFrom(foregroundColor: accent),
                child: const Text(
                  'Jelajahi Semua',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (opportunities.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: VideographerDesignTokens.innerBg(isDark),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: VideographerDesignTokens.cardBorder(isDark),
                ),
              ),
              child: Text(
                'Belum ada brief videografi terbuka saat ini. Coba cek semua peluang proyek yang tersedia.',
                style: VideographerDesignTokens.bodyStyle(isDark, size: 12),
              ),
            )
          else
            Column(
              children: opportunities.take(4).map((opp) {
                return InkWell(
                  onTap: () => onTapOpportunity(opp),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: VideographerDesignTokens.innerBg(isDark),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: VideographerDesignTokens.cardBorder(isDark),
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
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: VideographerDesignTokens.headingStyle(
                                  isDark,
                                  size: 13.5,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${opp.location} • ${opp.budgetRange}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: VideographerDesignTokens.bodyStyle(
                                  isDark,
                                  size: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 14,
                          color: accent,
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

/// 6. Right Sidebar Panel: Separate Profile Completeness Card + Camera Rig & Formats + Cloud Footage Storage + Quick Actions
class VideographerRightPanel extends StatelessWidget {
  final UserModel user;
  final bool isDark;
  final Map<String, dynamic> summary;
  final Map<String, dynamic> studioProfile;
  final VoidCallback onProfileUpdated;
  final VoidCallback onCompleteProfile;
  final VoidCallback onViewProfile;
  final ValueChanged<String> onTapAction;

  const VideographerRightPanel({
    super.key,
    required this.user,
    required this.isDark,
    required this.summary,
    required this.studioProfile,
    required this.onProfileUpdated,
    required this.onCompleteProfile,
    required this.onViewProfile,
    required this.onTapAction,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildProfileCompletenessCard(),
        const SizedBox(height: 16),
        _buildRigAndSpecsCard(context),
        const SizedBox(height: 16),
        _buildCloudStorageCard(),
        const SizedBox(height: 16),
        _buildQuickActionsCard(),
        const SizedBox(height: 16),
        _buildProCard(),
      ],
    );
  }

  /// Dedicated top card for Videographer profile & completeness progress bar.
  Widget _buildProfileCompletenessCard() {
    final pct = ProfileCompleteness.calculate(user).percentage;
    final accent = VideographerDesignTokens.accentFor(isDark);
    final isComplete = pct >= 100;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: VideographerDesignTokens.cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: accent.withValues(alpha: 0.14),
                backgroundImage:
                    (user.avatarUrl != null && user.avatarUrl!.isNotEmpty)
                        ? NetworkImage(user.avatarUrl!)
                        : null,
                child: (user.avatarUrl == null || user.avatarUrl!.isEmpty)
                    ? Icon(Icons.videocam_rounded, size: 20, color: accent)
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
                      style: VideographerDesignTokens.headingStyle(
                        isDark,
                        size: 14,
                      ),
                    ),
                    Text(
                      'Videographer',
                      style: VideographerDesignTokens.bodyStyle(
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
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                ),
                child: const Text(
                  'Profil',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Kelengkapan Profil',
                style: VideographerDesignTokens.bodyStyle(
                  isDark,
                  size: 12,
                  weight: FontWeight.w600,
                ),
              ),
              Text(
                '$pct%',
                style: VideographerDesignTokens.headingStyle(
                  isDark,
                  size: 12.5,
                  weight: FontWeight.w800,
                ).copyWith(
                  color: isComplete
                      ? VideographerDesignTokens.statusSuccess
                      : accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (pct / 100.0).clamp(0.0, 1.0),
              minHeight: 7,
              backgroundColor: VideographerDesignTokens.cardBorder(isDark),
              valueColor: AlwaysStoppedAnimation<Color>(
                isComplete ? VideographerDesignTokens.statusSuccess : accent,
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: onCompleteProfile,
              style: OutlinedButton.styleFrom(
                foregroundColor: accent,
                side: BorderSide(color: accent.withValues(alpha: 0.45)),
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: Icon(
                isComplete
                    ? Icons.verified_outlined
                    : Icons.checklist_rounded,
                size: 15,
              ),
              label: Text(
                isComplete ? 'Profil Sudah Lengkap' : 'Lengkapi Profil',
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRigAndSpecsCard(BuildContext context) {
    final accent = VideographerDesignTokens.accentFor(isDark);
    final gear = ((studioProfile['video_gear'] as List?) ?? const [])
        .map((e) => e.toString())
        .where((e) => e.isNotEmpty)
        .toList();
    final capabilities =
        ((studioProfile['video_capabilities'] as List?) ?? const [])
            .map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toList();
    final niches = ((studioProfile['video_niches'] as List?) ?? const [])
        .map((e) => e.toString())
        .where((e) => e.isNotEmpty)
        .toList();
    final areas = ((studioProfile['video_service_areas'] as List?) ?? const [])
        .map((e) => e.toString())
        .where((e) => e.isNotEmpty)
        .toList();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: VideographerDesignTokens.cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.video_settings_outlined, size: 17, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Rig Kamera & Spesialisasi Video',
                  style: VideographerDesignTokens.headingStyle(isDark, size: 14),
                ),
              ),
              TextButton(
                onPressed: () =>
                    _openEditDialog(context, gear, capabilities, niches, areas),
                style: TextButton.styleFrom(
                  foregroundColor: accent,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                ),
                child: const Text(
                  'Edit',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _chipGroup(
            'Kamera, Gimbal & Audio Rig',
            gear,
            'Belum diisi (misal: Sony FX3, DJI RS4 Pro, Sennheiser Mic)',
          ),
          const SizedBox(height: 10),
          _chipGroup(
            'Format Output & Kapabilitas',
            capabilities,
            'Belum diatur (misal: 4K 60fps 10-bit, S-Log3 Grading)',
          ),
          const SizedBox(height: 10),
          _chipGroup(
            'Genre Video',
            niches,
            'Belum diatur (misal: Company Profile, Wedding Cinema, TVC)',
          ),
          const SizedBox(height: 10),
          _chipGroup(
            'Cakupan Area Syuting',
            areas,
            'Belum diatur (misal: Jabodetabek, Bandung, Bali)',
          ),
        ],
      ),
    );
  }

  Widget _chipGroup(String label, List<String> values, String emptyHint) {
    final accent = VideographerDesignTokens.accentFor(isDark);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: VideographerDesignTokens.bodyStyle(
            isDark,
            size: 11.5,
            weight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        if (values.isEmpty)
          Text(
            emptyHint,
            style: VideographerDesignTokens.bodyStyle(isDark, size: 11.5),
          )
        else
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: values
                .map(
                  (v) => Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.11),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      v,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: accent,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
      ],
    );
  }

  Widget _buildCloudStorageCard() {
    final usedBytes = (summary['used_storage_bytes'] as num?)?.toInt() ?? 0;
    final maxBytes =
        (summary['max_storage_bytes'] as num?)?.toInt() ?? (512 * 1024 * 1024);
    final pct = ((summary['storage_percent'] as num?)?.toDouble() ?? 0.0)
        .clamp(0.0, 100.0);
    final isHigh = pct >= 80;
    final barColor = isHigh
        ? VideographerDesignTokens.statusDanger
        : VideographerDesignTokens.statusSuccess;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: VideographerDesignTokens.cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.cloud_done_outlined, size: 17, color: barColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Cloud Storage Footage & Draft',
                  style: VideographerDesignTokens.headingStyle(isDark, size: 14),
                ),
              ),
              Text(
                '${pct.toStringAsFixed(0)}%',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: barColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: pct / 100.0,
              minHeight: 7,
              backgroundColor: VideographerDesignTokens.cardBorder(isDark),
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${VideographerDesignTokens.formatBytes(usedBytes)} terpakai dari ${VideographerDesignTokens.formatBytes(maxBytes)} (MinIO/S3 — tidak memakan memori internal perangkat).',
            style: VideographerDesignTokens.bodyStyle(
              isDark,
              size: 11.5,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionsCard() {
    final accent = VideographerDesignTokens.accentFor(isDark);
    const actions = [
      (icon: Icons.payments_outlined, label: 'Paket Video'),
      (icon: Icons.videocam_outlined, label: 'Jadwal Syuting'),
      (icon: Icons.event_available_outlined, label: 'Kapasitas & Jadwal'),
      (icon: Icons.account_balance_wallet_outlined, label: 'Tarik Saldo'),
    ];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: VideographerDesignTokens.cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Aksi Cepat Produksi',
            style: VideographerDesignTokens.headingStyle(isDark, size: 14),
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 2.3,
            children: actions.map((a) {
              return InkWell(
                onTap: () => onTapAction(a.label),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: VideographerDesignTokens.innerBg(isDark),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: VideographerDesignTokens.cardBorder(isDark),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(a.icon, size: 16, color: accent),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          a.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: VideographerDesignTokens.headingStyle(
                            isDark,
                            size: 11.5,
                            weight: FontWeight.w600,
                          ),
                        ),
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

  Widget _buildProCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            VideographerDesignTokens.primaryDeep,
            VideographerDesignTokens.primaryAccent,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius:
            BorderRadius.circular(VideographerDesignTokens.radiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.workspace_premium_rounded,
                  size: 18, color: Color(0xFFFDE68A)),
              SizedBox(width: 6),
              Text(
                'Upgrade Kuota Footage Pro',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Nikmati cloud storage hingga 20 GB untuk pengiriman draft 4K & boost rekomendasi proyek komersial.',
            style: TextStyle(
              fontSize: 11.5,
              color: Colors.white.withValues(alpha: 0.88),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => onTapAction('Upgrade Paket'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: VideographerDesignTokens.primaryDeep,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                'Lihat Paket Upgrade',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openEditDialog(
    BuildContext context,
    List<String> currentGear,
    List<String> currentCapabilities,
    List<String> currentNiches,
    List<String> currentAreas,
  ) async {
    final gearCtrl = TextEditingController(text: currentGear.join(', '));
    final areaCtrl = TextEditingController(text: currentAreas.join(', '));
    final selectedCapabilities = {...currentCapabilities};
    final selectedNiches = {...currentNiches};

    const capabilityOptions = [
      '4K 60fps 10-bit',
      'S-Log3 / DaVinci Grading',
      'Vertical Reels (9:16)',
      'Multi-Cam Setup',
      'Drone Aerial 4K',
      'Live Streaming',
      'Wireless Audio Pro',
    ];
    const nicheOptions = [
      'Company Profile',
      'Wedding Cinema',
      'TVC / Iklan Komersial',
      'Aftermovie Event',
      'Music Video',
      'Dokumenter',
      'Konten Reels / TikTok',
    ];

    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text(
            'Edit Rig Kamera & Spesialisasi Video',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Kamera, Gimbal & Audio Rig (pisahkan dengan koma)',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: gearCtrl,
                    decoration: const InputDecoration(
                      hintText: 'Sony FX3, 24-70mm GM II, DJI RS4 Pro, Aputure',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Format Output & Kapabilitas',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: capabilityOptions.map((c) {
                      final active = selectedCapabilities.contains(c);
                      return FilterChip(
                        label: Text(c, style: const TextStyle(fontSize: 11.5)),
                        selected: active,
                        onSelected: (v) {
                          setModalState(() {
                            if (v) {
                              selectedCapabilities.add(c);
                            } else {
                              selectedCapabilities.remove(c);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Genre Video',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: nicheOptions.map((n) {
                      final active = selectedNiches.contains(n);
                      return FilterChip(
                        label: Text(n, style: const TextStyle(fontSize: 11.5)),
                        selected: active,
                        onSelected: (v) {
                          setModalState(() {
                            if (v) {
                              selectedNiches.add(n);
                            } else {
                              selectedNiches.remove(n);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Cakupan Area Syuting (pisahkan dengan koma)',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: areaCtrl,
                    decoration: const InputDecoration(
                      hintText: 'Jabodetabek, Bandung, Surabaya, Bali',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ],
              ),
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
                      setModalState(() => saving = true);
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
                          await VideographerStudioService.updateStudioProfile(
                        gear: gearList,
                        capabilities: selectedCapabilities.toList(),
                        niches: selectedNiches.toList(),
                        serviceAreas: areaList,
                      );

                      if (!dialogCtx.mounted) return;
                      Navigator.pop(dialogCtx);

                      if (res['status'] == true) {
                        onProfileUpdated();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Profil rig & spesialisasi video tersimpan ke database.',
                              ),
                            ),
                          );
                        }
                      } else if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              (res['message'] ??
                                      'Gagal memperbarui profil video.')
                                  .toString(),
                            ),
                          ),
                        );
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: VideographerDesignTokens.primaryAccent,
                foregroundColor: Colors.white,
              ),
              child: saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    gearCtrl.dispose();
    areaCtrl.dispose();
  }
}
