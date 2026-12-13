import 'package:flutter/material.dart';
import '../../../models/job_contract.dart';
import '../../../models/user_model.dart';
import '../../../services/profile_completeness_service.dart';
import '../../../services/wo_atelier_service.dart';
import 'wo_design_tokens.dart';

/// 1. Wedding Atelier Command Center Hero Banner (1-Tone Botanical Sage Teal)
class WoHeroBanner extends StatelessWidget {
  final UserModel user;
  final bool isDark;
  final VoidCallback onCreateWedding;
  final VoidCallback onFindVendor;

  const WoHeroBanner({
    super.key,
    required this.user,
    required this.isDark,
    required this.onCreateWedding,
    required this.onFindVendor,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isCompact = screenWidth < 600;
    final name =
        user.name.trim().isNotEmpty ? user.name.trim() : 'Wedding Organizer';

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isCompact ? 18 : 24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            WoDesignTokens.atelierDark,
            WoDesignTokens.atelierSlate,
            WoDesignTokens.primaryDeep,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: WoDesignTokens.primaryBright.withValues(alpha: 0.35),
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
                    Icon(Icons.favorite_rounded,
                        size: 11, color: Color(0xFF99F6E4)),
                    SizedBox(width: 6),
                    Text(
                      'WEDDING ATELIER COMMAND CENTER',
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
                    color:
                        WoDesignTokens.statusSuccess.withValues(alpha: 0.24),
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
              fontFamily: WoDesignTokens.primaryFontFamily,
              fontSize: isCompact ? 20 : 24,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Pantau countdown Hari-H pengantin, kelengkapan vendor inti (MUA, Dekor, Dokumentasi, Katering), dan keamanan escrow pernikahan Anda.',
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
                onPressed: onCreateWedding,
                style: ElevatedButton.styleFrom(
                  backgroundColor: WoDesignTokens.primaryBright,
                  foregroundColor: WoDesignTokens.atelierDark,
                  elevation: 0,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text(
                  'Buat Proyek Wedding',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                ),
              ),
              OutlinedButton.icon(
                onPressed: onFindVendor,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.search_rounded, size: 17),
                label: const Text(
                  'Cari Vendor Wedding',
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

/// 2. 4 Real DB KPI Cards (1-Tone Botanical Sage Teal)
class WoKpiRow extends StatelessWidget {
  final bool isDark;
  final Map<String, dynamic> summary;
  final VoidCallback onTapTotal;
  final VoidCallback onTapActive;
  final VoidCallback onTapVendors;
  final VoidCallback onTapBudget;

  const WoKpiRow({
    super.key,
    required this.isDark,
    required this.summary,
    required this.onTapTotal,
    required this.onTapActive,
    required this.onTapVendors,
    required this.onTapBudget,
  });

  @override
  Widget build(BuildContext context) {
    final total = (summary['total_weddings'] as num?)?.toInt() ?? 0;
    final active = (summary['active_weddings'] as num?)?.toInt() ?? 0;
    final nextDays = summary['next_wedding_countdown_days'];
    final vendors = (summary['vendor_partners_count'] as num?)?.toInt() ?? 0;
    final pendingProps =
        (summary['pending_proposals_count'] as num?)?.toInt() ?? 0;
    final budget = (summary['managed_budget'] ?? 'Rp 0').toString();
    final escrow = (summary['escrow_held_formatted'] ?? 'Rp 0').toString();

    final accent = WoDesignTokens.accentFor(isDark);
    final activeTrend = nextDays is num
        ? (nextDays == 0
            ? 'Hari-H terdekat: Hari Ini'
            : 'Hari-H terdekat: H-${nextDays.toInt()}')
        : (active > 0 ? 'Persiapan & Hari-H' : 'Belum ada acara berjalan');
    final vendorTrend = pendingProps > 0
        ? '$pendingProps proposal vendor menunggu'
        : '$vendors mitra terhubung';

    final items = [
      (
        label: 'Total Pernikahan',
        value: '$total',
        sub: '$total acara terdaftar',
        icon: Icons.favorite_border_rounded,
        onTap: onTapTotal,
      ),
      (
        label: 'Pernikahan Berjalan',
        value: '$active',
        sub: activeTrend,
        icon: Icons.event_available_outlined,
        onTap: onTapActive,
      ),
      (
        label: 'Vendor Wedding Mitra',
        value: '$vendors',
        sub: vendorTrend,
        icon: Icons.handshake_outlined,
        onTap: onTapVendors,
      ),
      (
        label: 'Anggaran & Escrow',
        value: budget,
        sub: 'Escrow tertahan: $escrow',
        icon: Icons.account_balance_wallet_outlined,
        onTap: onTapBudget,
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
                borderRadius: BorderRadius.circular(WoDesignTokens.radiusCard),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: WoDesignTokens.cardDecoration(isDark),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.label,
                              style: WoDesignTokens.bodyStyle(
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
                        style: WoDesignTokens.headingStyle(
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
                        style: WoDesignTokens.bodyStyle(isDark, size: 11.5),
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

/// 3. Wedding Command Center Card: Tab 1 (Hari-H Countdown & Vendor Readiness), Tab 2 (Proposals & Contracts)
class WoCommandCenterCard extends StatefulWidget {
  final bool isDark;
  final List<Map<String, dynamic>> weddingCommandList;
  final List<Map<String, dynamic>> pendingProposals;
  final List<Map<String, dynamic>> runningContracts;
  final List<Map<String, dynamic>> fallbackProjectNeeds;
  final List<JobContract> userContracts;
  final ValueChanged<Map<String, dynamic>> onTapNeed;
  final ValueChanged<Map<String, dynamic>> onTapProposal;
  final VoidCallback onViewAllProjects;
  final VoidCallback onCreateWedding;
  final VoidCallback onFindVendor;

  const WoCommandCenterCard({
    super.key,
    required this.isDark,
    required this.weddingCommandList,
    required this.pendingProposals,
    required this.runningContracts,
    required this.fallbackProjectNeeds,
    required this.userContracts,
    required this.onTapNeed,
    required this.onTapProposal,
    required this.onViewAllProjects,
    required this.onCreateWedding,
    required this.onFindVendor,
  });

  @override
  State<WoCommandCenterCard> createState() => _WoCommandCenterCardState();
}

class _WoCommandCenterCardState extends State<WoCommandCenterCard> {
  int _activeTab = 0;

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final accent = WoDesignTokens.accentFor(isDark);
    final weddings = widget.weddingCommandList.isNotEmpty
        ? widget.weddingCommandList
        : widget.fallbackProjectNeeds;
    final combinedContracts = <Map<String, dynamic>>[
      ...widget.runningContracts,
      for (final c in widget.userContracts)
        if (!widget.runningContracts.any((rc) => rc['id']?.toString() == c.id))
          {
            'id': c.id,
            'title': c.title,
            'partner_name':
                (c.creator?['name'] ?? c.client?['name'] ?? 'Vendor Wedding')
                    .toString(),
            'agreed_price': 'Rp ${c.agreedPrice.toStringAsFixed(0)}',
            'work_status': c.workStatus,
            'payment_status': c.paymentStatus,
          },
    ];

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: WoDesignTokens.cardDecoration(isDark),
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
                  _tabChip(
                    index: 0,
                    label: 'Countdown Hari-H & Vendor (${weddings.length})',
                    icon: Icons.favorite_outline_rounded,
                  ),
                  const SizedBox(width: 8),
                  _tabChip(
                    index: 1,
                    label:
                        'Proposal (${widget.pendingProposals.length}) & Kontrak (${combinedContracts.length})',
                    icon: Icons.assignment_turned_in_outlined,
                  ),
                ],
              ),
              TextButton.icon(
                onPressed: widget.onViewAllProjects,
                style: TextButton.styleFrom(foregroundColor: accent),
                icon: const Icon(Icons.open_in_new_rounded, size: 15),
                label: const Text(
                  'Kelola Semua',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_activeTab == 0)
            _buildWeddingsTab(weddings, isDark)
          else
            _buildProposalsAndContractsTab(combinedContracts, isDark),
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
    final accent = WoDesignTokens.accentFor(isDark);
    return InkWell(
      onTap: () => setState(() => _activeTab = index),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? accent : WoDesignTokens.innerBg(isDark),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? accent : WoDesignTokens.cardBorder(isDark),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color:
                  selected ? Colors.white : WoDesignTokens.mutedColor(isDark),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected
                    ? Colors.white
                    : WoDesignTokens.headingColor(isDark),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWeddingsTab(List<Map<String, dynamic>> weddings, bool isDark) {
    final accent = WoDesignTokens.accentFor(isDark);
    if (weddings.isEmpty) {
      return _emptyState(
        icon: Icons.favorite_outline_rounded,
        title: 'Belum Ada Pernikahan Aktif Terdaftar',
        subtitle:
            'Buat proyek wedding baru untuk memantau countdown Hari-H, kesiapan vendor inti (MUA, Dekor, Foto/Video), dan dana escrow.',
        ctaLabel: 'Buat Proyek Wedding',
        onTap: widget.onCreateWedding,
        isDark: isDark,
      );
    }

    return Column(
      children: weddings.take(5).map((item) {
        final title = (item['title'] ?? 'Pernikahan Tanpa Judul').toString();
        final location = (item['location'] ?? 'Indonesia').toString();
        final countdown =
            (item['countdown_label'] ?? 'Jadwal Fleksibel').toString();
        final daysRemaining = item['days_remaining'] is num
            ? (item['days_remaining'] as num).toInt()
            : null;
        final vendorFilled = (item['vendor_filled'] as num?)?.toInt() ?? 0;
        final vendorTotal =
            ((item['vendor_total'] as num?)?.toInt() ?? 1).clamp(1, 999);
        final pendingApps = (item['pending_applicants'] as num?)?.toInt() ?? 0;
        final pct = (vendorFilled / vendorTotal).clamp(0.0, 1.0);
        final isUrgent =
            daysRemaining != null && daysRemaining >= 0 && daysRemaining <= 7;
        final badgeColor =
            isUrgent ? WoDesignTokens.statusWarning : accent;

        return InkWell(
          onTap: () => widget.onTapNeed(item),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: WoDesignTokens.innerBg(isDark),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: WoDesignTokens.cardBorder(isDark)),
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
                        style: WoDesignTokens.headingStyle(
                          isDark,
                          size: 13.5,
                        ),
                      ),
                    ),
                    if (pendingApps > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: WoDesignTokens.statusWarning
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '$pendingApps pelamar',
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: WoDesignTokens.statusWarning,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      size: 13,
                      color: WoDesignTokens.mutedColor(isDark),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: WoDesignTokens.bodyStyle(isDark, size: 11.5),
                      ),
                    ),
                    Text(
                      'Vendor siap: $vendorFilled/$vendorTotal',
                      style: WoDesignTokens.bodyStyle(
                        isDark,
                        size: 11.5,
                        weight: FontWeight.w700,
                        color: pct >= 1.0
                            ? WoDesignTokens.statusSuccess
                            : accent,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: pct,
                    minHeight: 6,
                    backgroundColor: WoDesignTokens.cardBorder(isDark),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      pct >= 1.0 ? WoDesignTokens.statusSuccess : accent,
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

  Widget _buildProposalsAndContractsTab(
    List<Map<String, dynamic>> contracts,
    bool isDark,
  ) {
    final accent = WoDesignTokens.accentFor(isDark);
    if (widget.pendingProposals.isEmpty && contracts.isEmpty) {
      return _emptyState(
        icon: Icons.handshake_outlined,
        title: 'Belum Ada Proposal atau Kontrak Vendor Wedding',
        subtitle:
            'Saat MUA, fotografer, dekorasi, atau MC melamar ke proyek wedding Anda, penawaran dan kontrak escrow akan muncul di sini.',
        ctaLabel: 'Cari Vendor Wedding',
        onTap: widget.onFindVendor,
        isDark: isDark,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.pendingProposals.isNotEmpty) ...[
          Text(
            'Proposal Vendor Menunggu Review',
            style: WoDesignTokens.headingStyle(isDark, size: 13),
          ),
          const SizedBox(height: 8),
          ...widget.pendingProposals.take(4).map((p) {
            final vendor = (p['creator_name'] ?? 'Vendor Wedding').toString();
            final oppTitle =
                (p['opportunity_title'] ?? 'Proyek Wedding').toString();
            final bid = (p['bid_price'] ?? '').toString();
            return InkWell(
              onTap: () => widget.onTapProposal(p),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: WoDesignTokens.innerBg(isDark),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: WoDesignTokens.cardBorder(isDark)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: WoDesignTokens.statusWarning
                            .withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.mail_outline_rounded,
                        size: 16,
                        color: WoDesignTokens.statusWarning,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            vendor,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                WoDesignTokens.headingStyle(isDark, size: 13),
                          ),
                          Text(
                            '$oppTitle${bid.isNotEmpty ? ' • $bid' : ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                WoDesignTokens.bodyStyle(isDark, size: 11.5),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, size: 18, color: accent),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 12),
        ],
        if (contracts.isNotEmpty) ...[
          Text(
            'Kontrak Vendor Wedding Berjalan',
            style: WoDesignTokens.headingStyle(isDark, size: 13),
          ),
          const SizedBox(height: 8),
          ...contracts.take(4).map((c) {
            final title = (c['title'] ?? 'Kontrak Wedding').toString();
            final partner =
                (c['partner_name'] ?? c['creator_name'] ?? 'Vendor Wedding')
                    .toString();
            final price = (c['agreed_price'] ?? '').toString();
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: WoDesignTokens.innerBg(isDark),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: WoDesignTokens.cardBorder(isDark)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.verified_user_outlined,
                      size: 16,
                      color: accent,
                    ),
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
                          style: WoDesignTokens.headingStyle(isDark, size: 13),
                        ),
                        Text(
                          '$partner${price.isNotEmpty ? ' • $price' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: WoDesignTokens.bodyStyle(isDark, size: 11.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }

  Widget _emptyState({
    required IconData icon,
    required String title,
    required String subtitle,
    required String ctaLabel,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    final accent = WoDesignTokens.accentFor(isDark);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      decoration: BoxDecoration(
        color: WoDesignTokens.innerBg(isDark),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: WoDesignTokens.cardBorder(isDark)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 28, color: WoDesignTokens.mutedColor(isDark)),
          const SizedBox(height: 8),
          Text(
            title,
            style: WoDesignTokens.headingStyle(isDark, size: 13.5),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: WoDesignTokens.bodyStyle(isDark, size: 12, height: 1.4),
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

/// 4. Right Sidebar Panel: Separate Profile Completeness + Wedding Atelier Profile + Escrow Cashflow + Quick Actions + Pro
class WoRightPanel extends StatelessWidget {
  final UserModel user;
  final bool isDark;
  final Map<String, dynamic> summary;
  final Map<String, dynamic> atelierProfile;
  final VoidCallback onProfileUpdated;
  final VoidCallback onCompleteProfile;
  final VoidCallback onViewProfile;
  final ValueChanged<String> onTapAction;

  const WoRightPanel({
    super.key,
    required this.user,
    required this.isDark,
    required this.summary,
    required this.atelierProfile,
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
        _buildAtelierProfileCard(context),
        const SizedBox(height: 16),
        _buildCashflowCard(),
        const SizedBox(height: 16),
        _buildQuickActionsCard(),
        const SizedBox(height: 16),
        _buildProCard(),
      ],
    );
  }

  /// Dedicated top card for WO profile & completeness progress bar.
  Widget _buildProfileCompletenessCard() {
    final pct = ProfileCompleteness.calculate(user).percentage;
    final accent = WoDesignTokens.accentFor(isDark);
    final isComplete = pct >= 100;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: WoDesignTokens.cardDecoration(isDark),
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
                    ? Icon(Icons.favorite_rounded, size: 19, color: accent)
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
                      style: WoDesignTokens.headingStyle(isDark, size: 14),
                    ),
                    Text(
                      'Wedding Organizer',
                      style: WoDesignTokens.bodyStyle(isDark, size: 11.5),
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
                style: WoDesignTokens.bodyStyle(
                  isDark,
                  size: 12,
                  weight: FontWeight.w600,
                ),
              ),
              Text(
                '$pct%',
                style: WoDesignTokens.headingStyle(
                  isDark,
                  size: 12.5,
                  weight: FontWeight.w800,
                ).copyWith(
                  color: isComplete ? WoDesignTokens.statusSuccess : accent,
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
              backgroundColor: WoDesignTokens.cardBorder(isDark),
              valueColor: AlwaysStoppedAnimation<Color>(
                isComplete ? WoDesignTokens.statusSuccess : accent,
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

  Widget _buildAtelierProfileCard(BuildContext context) {
    final accent = WoDesignTokens.accentFor(isDark);
    final styles = ((atelierProfile['wo_styles'] as List?) ?? const [])
        .map((e) => e.toString())
        .where((e) => e.isNotEmpty)
        .toList();
    final guestScale = (atelierProfile['wo_guest_scale'] ?? '').toString();
    final serviceTypes =
        ((atelierProfile['wo_service_types'] as List?) ?? const [])
            .map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toList();
    final areas = ((atelierProfile['wo_service_areas'] as List?) ?? const [])
        .map((e) => e.toString())
        .where((e) => e.isNotEmpty)
        .toList();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: WoDesignTokens.cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome_outlined, size: 17, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Spesialisasi Wedding Atelier',
                  style: WoDesignTokens.headingStyle(isDark, size: 14),
                ),
              ),
              TextButton(
                onPressed: () => _openEditDialog(
                  context,
                  styles,
                  guestScale,
                  serviceTypes,
                  areas,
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
            'Konsep & Adat Pernikahan',
            styles,
            'Belum diatur (misal: Intimate, Adat Jawa/Sunda, Modern Ballroom)',
          ),
          const SizedBox(height: 10),
          _chipGroup(
            'Skala Tamu Undangan',
            guestScale.isNotEmpty ? [guestScale] : const [],
            'Belum diatur (misal: 100 - 300 pax)',
          ),
          const SizedBox(height: 10),
          _chipGroup(
            'Tipe Layanan WO',
            serviceTypes,
            'Belum diatur (misal: Full Planning, On-The-Day Crew)',
          ),
          const SizedBox(height: 10),
          _chipGroup(
            'Cakupan Area Layanan',
            areas,
            'Belum diatur (misal: Jabodetabek, Bandung, Yogyakarta, Bali)',
          ),
        ],
      ),
    );
  }

  Widget _chipGroup(String label, List<String> values, String emptyHint) {
    final accent = WoDesignTokens.accentFor(isDark);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: WoDesignTokens.bodyStyle(
            isDark,
            size: 11.5,
            weight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        if (values.isEmpty)
          Text(
            emptyHint,
            style: WoDesignTokens.bodyStyle(isDark, size: 11.5),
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

  Widget _buildCashflowCard() {
    final accent = WoDesignTokens.accentFor(isDark);
    final budget = (summary['managed_budget'] ?? 'Rp 0').toString();
    final escrow = (summary['escrow_held_formatted'] ?? 'Rp 0').toString();
    final disbursed = (summary['disbursed_formatted'] ?? 'Rp 0').toString();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: WoDesignTokens.cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.shield_outlined, size: 17, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Arus Kas & Escrow Pernikahan',
                  style: WoDesignTokens.headingStyle(isDark, size: 14),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _cashRow('Total Anggaran Dikelola', budget, accent),
          const SizedBox(height: 8),
          _cashRow('Dana Escrow Tertahan', escrow, WoDesignTokens.statusWarning),
          const SizedBox(height: 8),
          _cashRow('Dana Cair ke Vendor', disbursed, WoDesignTokens.statusSuccess),
        ],
      ),
    );
  }

  Widget _cashRow(String label, String value, Color valueColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: WoDesignTokens.innerBg(isDark),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: WoDesignTokens.bodyStyle(isDark, size: 11.5),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionsCard() {
    final accent = WoDesignTokens.accentFor(isDark);
    const actions = [
      (icon: Icons.favorite_outline_rounded, label: 'Paket Pernikahan'),
      (icon: Icons.calendar_month_outlined, label: 'Jadwal Akad & Resepsi'),
      (icon: Icons.handshake_outlined, label: 'Vendor Partner'),
      (icon: Icons.timeline_outlined, label: 'Timeline WO'),
    ];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: WoDesignTokens.cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Aksi Cepat Wedding',
            style: WoDesignTokens.headingStyle(isDark, size: 14),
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
                    color: WoDesignTokens.innerBg(isDark),
                    borderRadius: BorderRadius.circular(10),
                    border:
                        Border.all(color: WoDesignTokens.cardBorder(isDark)),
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
                          style: WoDesignTokens.headingStyle(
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
            WoDesignTokens.primaryDeep,
            WoDesignTokens.primaryAccent,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(WoDesignTokens.radiusCard),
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
                'Upgrade Wedding Atelier Pro',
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
            'Tingkatkan prioritas pencarian pasangan calon pengantin & kelola dokumen kontrak vendor hingga 20 GB.',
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
                foregroundColor: WoDesignTokens.primaryDeep,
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
    List<String> currentStyles,
    String currentGuestScale,
    List<String> currentServiceTypes,
    List<String> currentAreas,
  ) async {
    final areaCtrl = TextEditingController(text: currentAreas.join(', '));
    final selectedStyles = {...currentStyles};
    final selectedServiceTypes = {...currentServiceTypes};
    var selectedScale = currentGuestScale;

    const styleOptions = [
      'Intimate Wedding',
      'Modern Ballroom',
      'Adat Jawa / Sunda',
      'Adat Minang / Nusantara',
      'Outdoor Garden',
      'Syari / Islami',
      'Destination Wedding',
    ];
    const scaleOptions = [
      '< 100 pax (Intimate)',
      '100 - 300 pax',
      '300 - 800 pax',
      '800+ pax (Grand Ballroom)',
    ];
    const serviceTypeOptions = [
      'Full Planning & Konsep',
      'Half Planning',
      'On-The-Day Crew',
      'Akad / Pemberkatan Only',
      'Lamaran & Sangjit',
    ];

    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text(
            'Edit Spesialisasi Wedding Atelier',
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
                    'Konsep & Adat Pernikahan',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: styleOptions.map((s) {
                      final active = selectedStyles.contains(s);
                      return FilterChip(
                        label: Text(s, style: const TextStyle(fontSize: 11.5)),
                        selected: active,
                        onSelected: (v) {
                          setModalState(() {
                            if (v) {
                              selectedStyles.add(s);
                            } else {
                              selectedStyles.remove(s);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Skala Tamu Undangan',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: scaleOptions.map((sc) {
                      final active = selectedScale == sc;
                      return ChoiceChip(
                        label: Text(sc, style: const TextStyle(fontSize: 11.5)),
                        selected: active,
                        onSelected: (v) {
                          setModalState(() {
                            selectedScale = v ? sc : '';
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Tipe Layanan WO',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: serviceTypeOptions.map((t) {
                      final active = selectedServiceTypes.contains(t);
                      return FilterChip(
                        label: Text(t, style: const TextStyle(fontSize: 11.5)),
                        selected: active,
                        onSelected: (v) {
                          setModalState(() {
                            if (v) {
                              selectedServiceTypes.add(t);
                            } else {
                              selectedServiceTypes.remove(t);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Cakupan Area Layanan (pisahkan dengan koma)',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: areaCtrl,
                    decoration: const InputDecoration(
                      hintText: 'Jabodetabek, Bandung, Yogyakarta, Bali',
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
                      final areasList = areaCtrl.text
                          .split(',')
                          .map((e) => e.trim())
                          .where((e) => e.isNotEmpty)
                          .toList();

                      final res = await WoAtelierService.updateAtelierProfile(
                        styles: selectedStyles.toList(),
                        guestScale: selectedScale,
                        serviceTypes: selectedServiceTypes.toList(),
                        serviceAreas: areasList,
                      );

                      if (!dialogCtx.mounted) return;
                      Navigator.pop(dialogCtx);

                      if (res['status'] == true) {
                        onProfileUpdated();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Profil Wedding Atelier berhasil disimpan ke database.',
                              ),
                            ),
                          );
                        }
                      } else if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              (res['message'] ??
                                      'Gagal menyimpan profil Wedding Atelier.')
                                  .toString(),
                            ),
                          ),
                        );
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: WoDesignTokens.primaryAccent,
                foregroundColor: Colors.white,
              ),
              child: Text(saving ? 'Menyimpan...' : 'Simpan'),
            ),
          ],
        ),
      ),
    );
    areaCtrl.dispose();
  }
}
