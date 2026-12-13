import 'package:flutter/material.dart';
import '../../../models/opportunity_model.dart';
import '../../../models/user_model.dart';
import '../../../services/editor_studio_service.dart';
import '../../../services/profile_completeness_service.dart';
import 'editor_design_tokens.dart';

/// 1. Post-Production & Editing Suite Hero Banner (1-Tone Amethyst Violet)
class EditorHeroBanner extends StatelessWidget {
  final UserModel user;
  final bool isDark;
  final VoidCallback onOpenQueue;
  final VoidCallback onOpenPricing;

  const EditorHeroBanner({
    super.key,
    required this.user,
    required this.isDark,
    required this.onOpenQueue,
    required this.onOpenPricing,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isCompact = screenWidth < 600;
    final name = user.name.trim().isNotEmpty ? user.name.trim() : 'Editor';

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isCompact ? 18 : 24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            EditorDesignTokens.suiteDark,
            EditorDesignTokens.suiteSlate,
            EditorDesignTokens.primaryDeep,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: EditorDesignTokens.primaryBright.withValues(alpha: 0.35),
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
                  border:
                      Border.all(color: Colors.white.withValues(alpha: 0.2)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.auto_fix_high_rounded,
                        size: 12, color: Color(0xFFE9D5FF)),
                    SizedBox(width: 6),
                    Text(
                      'POST-PRODUCTION SUITE',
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
                    color: EditorDesignTokens.statusSuccess
                        .withValues(alpha: 0.24),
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
              fontFamily: EditorDesignTokens.primaryFontFamily,
              fontSize: isCompact ? 20 : 24,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Pantau antrean edit & tenggat SLA terdekat, kelola putaran revisi klien, dan kirim master lewat cloud storage Kreavana.',
            style: TextStyle(
              fontSize: isCompact ? 12.5 : 13.5,
              color: Colors.white.withValues(alpha: 0.85),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              ElevatedButton.icon(
                onPressed: onOpenQueue,
                style: ElevatedButton.styleFrom(
                  backgroundColor: EditorDesignTokens.primaryBright,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.list_alt_rounded, size: 17),
                label: const Text(
                  'Buka Antrean Edit',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
              OutlinedButton.icon(
                onPressed: onOpenPricing,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.payments_outlined, size: 17),
                label: const Text(
                  'Paket & Tarif Edit',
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

/// 2. 4 Real DB KPI Cards (1-Tone Post-Production Amethyst Violet)
class EditorKpiRow extends StatelessWidget {
  final bool isDark;
  final Map<String, dynamic> summary;
  final VoidCallback onTapQueue;
  final VoidCallback onTapProjects;
  final VoidCallback onTapPortfolio;
  final VoidCallback onTapWallet;

  const EditorKpiRow({
    super.key,
    required this.isDark,
    required this.summary,
    required this.onTapQueue,
    required this.onTapProjects,
    required this.onTapPortfolio,
    required this.onTapWallet,
  });

  @override
  Widget build(BuildContext context) {
    final activeQueue = (summary['active_queue_count'] as num?)?.toInt() ?? 0;
    final revisions =
        (summary['revisions_pending_count'] as num?)?.toInt() ?? 0;
    final deadlineLabel =
        (summary['nearest_deadline_label'] ?? 'Aman').toString();
    final portfolio = (summary['portfolio_count'] as num?)?.toInt() ?? 0;
    final packages = (summary['active_packages_count'] as num?)?.toInt() ?? 0;
    final completed =
        (summary['completed_projects_count'] as num?)?.toInt() ?? 0;
    final income = (summary['monthly_income'] ?? 'Rp 0').toString();
    final escrow = (summary['escrow_held_formatted'] ?? 'Rp 0').toString();

    final accent = EditorDesignTokens.accentFor(isDark);

    final items = [
      (
        label: 'Antrean Edit Aktif',
        value: '$activeQueue',
        sub: revisions > 0
            ? '$revisions proyek perlu revisi'
            : (activeQueue > 0 ? 'Semua on-track' : 'Antrean kosong'),
        icon: Icons.pending_actions_outlined,
        onTap: onTapQueue,
      ),
      (
        label: 'Tenggat SLA Terdekat',
        value: deadlineLabel,
        sub: deadlineLabel == 'Aman'
            ? 'Belum ada deadline mendesak'
            : 'Prioritas pengiriman draft',
        icon: Icons.timer_outlined,
        onTap: onTapProjects,
      ),
      (
        label: 'Karya & Paket Edit',
        value: '$portfolio / $packages',
        sub: '$completed proyek selesai · $packages paket',
        icon: Icons.collections_outlined,
        onTap: onTapPortfolio,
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
                    BorderRadius.circular(EditorDesignTokens.radiusCard),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: EditorDesignTokens.cardDecoration(isDark),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.label,
                              style: EditorDesignTokens.bodyStyle(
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
                        style: EditorDesignTokens.headingStyle(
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
                        style: EditorDesignTokens.bodyStyle(isDark, size: 11.5),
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

/// 3. Editing Desk & Revision Queue Card (2 Tabs: Antrean Edit & SLA, Selesai & Terkirim)
class EditorQueueAndHistoryCard extends StatefulWidget {
  final bool isDark;
  final List<Map<String, dynamic>> editingQueue;
  final List<Map<String, dynamic>> deliveredHistory;
  final VoidCallback onOpenProjects;
  final VoidCallback onExploreOpportunities;

  const EditorQueueAndHistoryCard({
    super.key,
    required this.isDark,
    required this.editingQueue,
    required this.deliveredHistory,
    required this.onOpenProjects,
    required this.onExploreOpportunities,
  });

  @override
  State<EditorQueueAndHistoryCard> createState() =>
      _EditorQueueAndHistoryCardState();
}

class _EditorQueueAndHistoryCardState extends State<EditorQueueAndHistoryCard> {
  int _activeTab = 0;

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final accent = EditorDesignTokens.accentFor(isDark);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: EditorDesignTokens.cardDecoration(isDark),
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
                  _tabBtn(
                    index: 0,
                    label: 'Antrean Edit & SLA (${widget.editingQueue.length})',
                    icon: Icons.pending_actions_outlined,
                  ),
                  const SizedBox(width: 8),
                  _tabBtn(
                    index: 1,
                    label:
                        'Terkirim & Selesai (${widget.deliveredHistory.length})',
                    icon: Icons.done_all_rounded,
                  ),
                ],
              ),
              TextButton.icon(
                onPressed: widget.onOpenProjects,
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
          if (_activeTab == 0) _buildQueueList(isDark) else _buildDeliveredList(isDark),
        ],
      ),
    );
  }

  Widget _tabBtn({
    required int index,
    required String label,
    required IconData icon,
  }) {
    final selected = _activeTab == index;
    final isDark = widget.isDark;
    final accent = EditorDesignTokens.accentFor(isDark);
    return InkWell(
      onTap: () => setState(() => _activeTab = index),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? accent : EditorDesignTokens.innerBg(isDark),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? accent : EditorDesignTokens.cardBorder(isDark),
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
                  : EditorDesignTokens.mutedColor(isDark),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected
                    ? Colors.white
                    : EditorDesignTokens.headingColor(isDark),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQueueList(bool isDark) {
    final accent = EditorDesignTokens.accentFor(isDark);
    if (widget.editingQueue.isEmpty) {
      return _emptyBox(
        icon: Icons.check_circle_outline_rounded,
        title: 'Meja Editing Sedang Kosong',
        subtitle:
            'Belum ada proyek editing aktif. Jelajahi peluang post-production untuk mulai menerima brief klien.',
        ctaLabel: 'Cari Peluang Editing',
        onTap: widget.onExploreOpportunities,
        isDark: isDark,
      );
    }

    return Column(
      children: widget.editingQueue.map((item) {
        final title = (item['title'] ?? 'Proyek Editing').toString();
        final stage = (item['stage_label'] ?? 'Rough Cut / Base Retouch').toString();
        final countdown = (item['countdown_label'] ?? 'Fleksibel').toString();
        final days = item['days_remaining'] is num
            ? (item['days_remaining'] as num).toInt()
            : null;
        final needsRevision = item['needs_revision'] == true;
        final progress =
            ((item['worker_progress'] as num?)?.toInt() ?? 0).clamp(0, 100);
        final isUrgent = days != null && days <= 2;
        final badgeColor = needsRevision
            ? EditorDesignTokens.statusDanger
            : (isUrgent ? EditorDesignTokens.statusWarning : accent);

        return InkWell(
          onTap: widget.onOpenProjects,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: EditorDesignTokens.innerBg(isDark),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: needsRevision
                    ? EditorDesignTokens.statusDanger.withValues(alpha: 0.45)
                    : EditorDesignTokens.cardBorder(isDark),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        countdown,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: badgeColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: EditorDesignTokens.headingStyle(
                          isDark,
                          size: 13.5,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: (needsRevision
                                ? EditorDesignTokens.statusDanger
                                : accent)
                            .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        stage,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: needsRevision
                              ? EditorDesignTokens.statusDanger
                              : accent,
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
                          backgroundColor: EditorDesignTokens.cardBorder(isDark),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            needsRevision
                                ? EditorDesignTokens.statusWarning
                                : accent,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '$progress%',
                      style: EditorDesignTokens.headingStyle(isDark, size: 12),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildDeliveredList(bool isDark) {
    if (widget.deliveredHistory.isEmpty) {
      return _emptyBox(
        icon: Icons.cloud_upload_outlined,
        title: 'Belum Ada Pengiriman Master',
        subtitle:
            'Proyek yang sudah dikirim ke klien untuk review atau disetujui akan terekam rapi di sini.',
        ctaLabel: 'Buka Proyek Saya',
        onTap: widget.onOpenProjects,
        isDark: isDark,
      );
    }

    return Column(
      children: widget.deliveredHistory.map((item) {
        final title = (item['title'] ?? 'Proyek Editing').toString();
        final status = (item['worker_status'] ?? 'completed').toString();
        final deliverables =
            (item['deliverables_count'] as num?)?.toInt() ?? 0;
        final isCompleted = status == 'completed';
        final color = isCompleted
            ? EditorDesignTokens.statusSuccess
            : EditorDesignTokens.statusWarning;

        return InkWell(
          onTap: widget.onOpenProjects,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: EditorDesignTokens.innerBg(isDark),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: EditorDesignTokens.cardBorder(isDark)),
            ),
            child: Row(
              children: [
                Icon(
                  isCompleted
                      ? Icons.verified_rounded
                      : Icons.hourglass_bottom_rounded,
                  size: 18,
                  color: color,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: EditorDesignTokens.headingStyle(
                          isDark,
                          size: 13.5,
                        ),
                      ),
                      Text(
                        deliverables > 0
                            ? '$deliverables file master/draft di Cloud Kreavana'
                            : 'Pengiriman tercatat pada kontrak proyek',
                        style: EditorDesignTokens.bodyStyle(isDark, size: 11.5),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    isCompleted ? 'Disetujui' : 'Menunggu ACC',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: color,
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

  Widget _emptyBox({
    required IconData icon,
    required String title,
    required String subtitle,
    required String ctaLabel,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    final accent = EditorDesignTokens.accentFor(isDark);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      decoration: BoxDecoration(
        color: EditorDesignTokens.innerBg(isDark),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: EditorDesignTokens.cardBorder(isDark)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 28, color: EditorDesignTokens.mutedColor(isDark)),
          const SizedBox(height: 8),
          Text(
            title,
            style: EditorDesignTokens.headingStyle(isDark, size: 13.5),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: EditorDesignTokens.bodyStyle(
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

/// 4. Editing Opportunities Card (Real DB)
class EditorOpportunitiesCard extends StatelessWidget {
  final bool isDark;
  final List<OpportunityModel> opportunities;
  final VoidCallback onExploreAll;
  final ValueChanged<OpportunityModel> onTapOpportunity;

  const EditorOpportunitiesCard({
    super.key,
    required this.isDark,
    required this.opportunities,
    required this.onExploreAll,
    required this.onTapOpportunity,
  });

  @override
  Widget build(BuildContext context) {
    final accent = EditorDesignTokens.accentFor(isDark);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: EditorDesignTokens.cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.work_outline_rounded, size: 18, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Peluang Editing & Post-Production',
                  style: EditorDesignTokens.headingStyle(isDark, size: 15),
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
                color: EditorDesignTokens.innerBg(isDark),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: EditorDesignTokens.cardBorder(isDark)),
              ),
              child: Text(
                'Belum ada brief editing terbuka saat ini. Coba lihat semua peluang proyek yang tersedia.',
                style: EditorDesignTokens.bodyStyle(isDark, size: 12),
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
                      color: EditorDesignTokens.innerBg(isDark),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: EditorDesignTokens.cardBorder(isDark),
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
                                style: EditorDesignTokens.headingStyle(
                                  isDark,
                                  size: 13.5,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${opp.location} • ${opp.budgetRange}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: EditorDesignTokens.bodyStyle(
                                  isDark,
                                  size: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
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

/// 5. Right Panel: Separate Profile Completeness + Software & SLA + Cloud Footage Storage + Quick Actions + Pro
class EditorRightPanel extends StatelessWidget {
  final UserModel user;
  final bool isDark;
  final Map<String, dynamic> summary;
  final Map<String, dynamic> studioProfile;
  final VoidCallback onProfileUpdated;
  final VoidCallback onCompleteProfile;
  final VoidCallback onViewProfile;
  final ValueChanged<String> onTapAction;

  const EditorRightPanel({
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
        _buildSoftwareAndSlaCard(context),
        const SizedBox(height: 16),
        _buildCloudStorageCard(),
        const SizedBox(height: 16),
        _buildQuickActionsCard(),
        const SizedBox(height: 16),
        _buildProCard(),
      ],
    );
  }

  Widget _buildProfileCompletenessCard() {
    final pct = ProfileCompleteness.calculate(user).percentage;
    final accent = EditorDesignTokens.accentFor(isDark);
    final isComplete = pct >= 100;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: EditorDesignTokens.cardDecoration(isDark),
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
                    ? Icon(Icons.auto_fix_high_rounded, size: 19, color: accent)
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
                      style: EditorDesignTokens.headingStyle(isDark, size: 14),
                    ),
                    Text(
                      'Post-Production Editor',
                      style: EditorDesignTokens.bodyStyle(isDark, size: 11.5),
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
                style: EditorDesignTokens.bodyStyle(
                  isDark,
                  size: 12,
                  weight: FontWeight.w600,
                ),
              ),
              Text(
                '$pct%',
                style: EditorDesignTokens.headingStyle(
                  isDark,
                  size: 12.5,
                  weight: FontWeight.w800,
                ).copyWith(
                  color: isComplete ? EditorDesignTokens.statusSuccess : accent,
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
              backgroundColor: EditorDesignTokens.cardBorder(isDark),
              valueColor: AlwaysStoppedAnimation<Color>(
                isComplete ? EditorDesignTokens.statusSuccess : accent,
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
                isComplete ? Icons.verified_outlined : Icons.checklist_rounded,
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

  Widget _buildSoftwareAndSlaCard(BuildContext context) {
    final accent = EditorDesignTokens.accentFor(isDark);
    final software = ((studioProfile['editor_software'] as List?) ?? const [])
        .map((e) => e.toString())
        .where((e) => e.isNotEmpty)
        .toList();
    final specialties =
        ((studioProfile['editor_specialties'] as List?) ?? const [])
            .map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toList();
    final sla = (studioProfile['editor_turnaround_sla'] ?? '').toString();
    final formats =
        ((studioProfile['editor_output_formats'] as List?) ?? const [])
            .map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toList();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: EditorDesignTokens.cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.tune_outlined, size: 17, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Software, Spesialisasi & SLA',
                  style: EditorDesignTokens.headingStyle(isDark, size: 14),
                ),
              ),
              TextButton(
                onPressed: () => _openEditDialog(
                  context,
                  software,
                  specialties,
                  sla,
                  formats,
                ),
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
            'Software Utama',
            software,
            'Belum diatur (misal: DaVinci Resolve, Premiere Pro, Lightroom)',
          ),
          const SizedBox(height: 10),
          _chipGroup(
            'Spesialisasi Editing',
            specialties,
            'Belum diatur (misal: Reels Short-Form, Color Grading, Retouching)',
          ),
          const SizedBox(height: 10),
          _chipGroup(
            'Standar Turnaround SLA',
            sla.isNotEmpty ? [sla] : const [],
            'Belum diatur (misal: 2 - 3 Hari Kerja)',
          ),
          const SizedBox(height: 10),
          _chipGroup(
            'Format Pengiriman',
            formats,
            'Belum diatur (misal: 4K H.265, Vertical 9:16, Hi-Res JPEG)',
          ),
        ],
      ),
    );
  }

  Widget _chipGroup(String label, List<String> values, String emptyHint) {
    final accent = EditorDesignTokens.accentFor(isDark);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: EditorDesignTokens.bodyStyle(
            isDark,
            size: 11.5,
            weight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        if (values.isEmpty)
          Text(
            emptyHint,
            style: EditorDesignTokens.bodyStyle(isDark, size: 11.5),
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
        ? EditorDesignTokens.statusDanger
        : EditorDesignTokens.statusSuccess;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: EditorDesignTokens.cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.cloud_done_outlined, size: 17, color: barColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Cloud Storage Proxy & Draft',
                  style: EditorDesignTokens.headingStyle(isDark, size: 14),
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
              backgroundColor: EditorDesignTokens.cardBorder(isDark),
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${EditorDesignTokens.formatBytes(usedBytes)} terpakai dari ${EditorDesignTokens.formatBytes(maxBytes)} (MinIO/S3 — kirim draft & terima RAW tanpa membebani memori internal).',
            style: EditorDesignTokens.bodyStyle(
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
    final accent = EditorDesignTokens.accentFor(isDark);
    const actions = [
      (icon: Icons.list_alt_outlined, label: 'Antrean Edit'),
      (icon: Icons.payments_outlined, label: 'Paket & Tarif Edit'),
      (icon: Icons.collections_outlined, label: 'Portofolio Edit'),
      (icon: Icons.account_balance_wallet_outlined, label: 'Tarik Saldo'),
    ];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: EditorDesignTokens.cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Aksi Cepat Editing',
            style: EditorDesignTokens.headingStyle(isDark, size: 14),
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
                    color: EditorDesignTokens.innerBg(isDark),
                    borderRadius: BorderRadius.circular(10),
                    border:
                        Border.all(color: EditorDesignTokens.cardBorder(isDark)),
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
                          style: EditorDesignTokens.headingStyle(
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
            EditorDesignTokens.primaryDeep,
            EditorDesignTokens.primaryAccent,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(EditorDesignTokens.radiusCard),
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
                'Upgrade Suite Editor Pro',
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
            'Dapatkan cloud storage hingga 20 GB untuk pengiriman file master 4K/RAW & prioritas rekomendasi proyek editing.',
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
                foregroundColor: EditorDesignTokens.primaryDeep,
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
    List<String> currentSoftware,
    List<String> currentSpecialties,
    String currentSla,
    List<String> currentFormats,
  ) async {
    final selectedSoftware = {...currentSoftware};
    final selectedSpecialties = {...currentSpecialties};
    final selectedFormats = {...currentFormats};
    var selectedSla = currentSla;

    const softwareOptions = [
      'DaVinci Resolve',
      'Adobe Premiere Pro',
      'After Effects',
      'Final Cut Pro',
      'Adobe Lightroom',
      'Adobe Photoshop',
      'CapCut Pro',
      'Adobe Audition',
    ];
    const specialtyOptions = [
      'Reels / TikTok Short-Form',
      'YouTube Long-Form',
      'Wedding Highlight Film',
      'Color Grading Cinema',
      'Photo Retouching & Beauty',
      'Sound Design & Mixing',
      'Motion Graphics / Subtitle',
    ];
    const slaOptions = [
      'Express 24 Jam',
      '2 - 3 Hari Kerja',
      '4 - 7 Hari Kerja',
      'Custom Proyek Besar',
    ];
    const formatOptions = [
      '4K H.265 / ProRes',
      'Vertical 9:16 Reels',
      'Hi-Res JPEG / TIFF',
      'Include Project File',
    ];

    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text(
            'Edit Software, Spesialisasi & SLA Editing',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          content: SizedBox(
            width: 470,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Software Utama',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: softwareOptions.map((sw) {
                      return FilterChip(
                        label: Text(sw, style: const TextStyle(fontSize: 11.5)),
                        selected: selectedSoftware.contains(sw),
                        onSelected: (v) {
                          setModalState(() {
                            if (v) {
                              selectedSoftware.add(sw);
                            } else {
                              selectedSoftware.remove(sw);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Spesialisasi Editing',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: specialtyOptions.map((sp) {
                      return FilterChip(
                        label: Text(sp, style: const TextStyle(fontSize: 11.5)),
                        selected: selectedSpecialties.contains(sp),
                        onSelected: (v) {
                          setModalState(() {
                            if (v) {
                              selectedSpecialties.add(sp);
                            } else {
                              selectedSpecialties.remove(sp);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Standar Turnaround SLA',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: slaOptions.map((s) {
                      return ChoiceChip(
                        label: Text(s, style: const TextStyle(fontSize: 11.5)),
                        selected: selectedSla == s,
                        onSelected: (v) {
                          setModalState(() {
                            selectedSla = v ? s : '';
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Format Pengiriman',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: formatOptions.map((f) {
                      return FilterChip(
                        label: Text(f, style: const TextStyle(fontSize: 11.5)),
                        selected: selectedFormats.contains(f),
                        onSelected: (v) {
                          setModalState(() {
                            if (v) {
                              selectedFormats.add(f);
                            } else {
                              selectedFormats.remove(f);
                            }
                          });
                        },
                      );
                    }).toList(),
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
                      final res =
                          await EditorStudioService.updateStudioProfile(
                        software: selectedSoftware.toList(),
                        specialties: selectedSpecialties.toList(),
                        turnaroundSla: selectedSla,
                        outputFormats: selectedFormats.toList(),
                      );

                      if (!dialogCtx.mounted) return;
                      Navigator.pop(dialogCtx);

                      if (res['status'] == true) {
                        onProfileUpdated();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Profil software & SLA editing tersimpan ke database.',
                              ),
                            ),
                          );
                        }
                      } else if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              (res['message'] ??
                                      'Gagal menyimpan profil editor.')
                                  .toString(),
                            ),
                          ),
                        );
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: EditorDesignTokens.primaryAccent,
                foregroundColor: Colors.white,
              ),
              child: Text(saving ? 'Menyimpan...' : 'Simpan'),
            ),
          ],
        ),
      ),
    );
  }
}
