import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../models/job_contract.dart';
import '../../../models/user_model.dart';
import '../../../services/api_service.dart';
import '../../../services/eo_agency_service.dart';
import '../../../services/profile_completeness_service.dart';
import 'eo_design_tokens.dart';

/// Minimalist Professional SaaS Hero Banner for Event Organizer (EO).
class EoHeroBanner extends StatelessWidget {
  final UserModel user;
  final bool isDark;
  final List<String> backgroundImages;
  final VoidCallback onCreateEvent;
  final VoidCallback onFindVendor;

  const EoHeroBanner({
    super.key,
    required this.user,
    required this.isDark,
    required this.backgroundImages,
    required this.onCreateEvent,
    required this.onFindVendor,
  });

  @override
  Widget build(BuildContext context) {
    final name = user.name.trim().isNotEmpty ? user.name.trim() : 'Event Organizer';
    final bgUrl = backgroundImages.isNotEmpty
        ? backgroundImages.first
        : 'https://images.unsplash.com/photo-1511578314322-379afb476865?auto=format&fit=crop&w=1600&q=80';

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: EoDesignTokens.secondaryNavy,
        borderRadius: BorderRadius.circular(EoDesignTokens.radiusCard),
        border: Border.all(
          color: EoDesignTokens.primaryBlue.withValues(alpha: 0.28),
          width: 1,
        ),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: EoDesignTokens.secondaryNavy.withValues(alpha: 0.10),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: CachedNetworkImage(
              imageUrl: bgUrl,
              fit: BoxFit.cover,
              errorWidget: (_, _, _) => Container(color: EoDesignTokens.secondaryNavy),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    EoDesignTokens.secondaryNavy.withValues(alpha: 0.92),
                    const Color(0xFF1E3A8A).withValues(alpha: 0.82),
                    EoDesignTokens.textPrimary.withValues(alpha: 0.72),
                  ],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Role badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(EoDesignTokens.radiusPill),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.28),
                      width: 1,
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.festival_outlined, size: 13, color: Colors.white),
                      SizedBox(width: 6),
                      Text(
                        'MODE EVENT ORGANIZER',
                        style: TextStyle(
                          fontFamily: EoDesignTokens.primaryFontFamily,
                          fontFamilyFallback: EoDesignTokens.fontFallback,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Halo, $name!',
                  style: const TextStyle(
                    fontFamily: EoDesignTokens.primaryFontFamily,
                    fontFamilyFallback: EoDesignTokens.fontFallback,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    height: 1.2,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: Text(
                    'Pantau progres acara, koordinasikan vendor, dan kelola anggaran event Anda dalam satu dashboard.',
                    style: TextStyle(
                      fontFamily: EoDesignTokens.primaryFontFamily,
                      fontFamilyFallback: EoDesignTokens.fontFallback,
                      fontSize: 13.5,
                      height: 1.5,
                      color: Colors.white.withValues(alpha: 0.88),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    ElevatedButton.icon(
                      onPressed: onCreateEvent,
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: const Text('Buat Event Baru'),
                      style: EoDesignTokens.primaryButtonStyle(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: onFindVendor,
                      icon: const Icon(Icons.search_rounded, size: 17),
                      label: const Text('Cari Vendor Mitra'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        backgroundColor: Colors.white.withValues(alpha: 0.10),
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.45),
                          width: 1,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(EoDesignTokens.radiusControl),
                        ),
                        textStyle: const TextStyle(
                          fontFamily: EoDesignTokens.primaryFontFamily,
                          fontFamilyFallback: EoDesignTokens.fontFallback,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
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
}

/// Four database-backed KPI stat cards for the EO dashboard.
class EoMetricCardsRow extends StatelessWidget {
  final bool isDark;
  final List<Map<String, dynamic>> metrics;
  final ValueChanged<Map<String, dynamic>> onTapMetric;

  const EoMetricCardsRow({
    super.key,
    required this.isDark,
    required this.metrics,
    required this.onTapMetric,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 680;
        if (isCompact) {
          return Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _EoStatCard(
                      metric: metrics[0],
                      isDark: isDark,
                      onTap: () => onTapMetric(metrics[0]),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _EoStatCard(
                      metric: metrics[1],
                      isDark: isDark,
                      onTap: () => onTapMetric(metrics[1]),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _EoStatCard(
                      metric: metrics[2],
                      isDark: isDark,
                      onTap: () => onTapMetric(metrics[2]),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _EoStatCard(
                      metric: metrics[3],
                      isDark: isDark,
                      onTap: () => onTapMetric(metrics[3]),
                    ),
                  ),
                ],
              ),
            ],
          );
        }

        return Row(
          children: List.generate(metrics.length, (index) {
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  left: index == 0 ? 0 : 6,
                  right: index == metrics.length - 1 ? 0 : 6,
                ),
                child: _EoStatCard(
                  metric: metrics[index],
                  isDark: isDark,
                  onTap: () => onTapMetric(metrics[index]),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

class _EoStatCard extends StatefulWidget {
  final Map<String, dynamic> metric;
  final bool isDark;
  final VoidCallback onTap;

  const _EoStatCard({
    required this.metric,
    required this.isDark,
    required this.onTap,
  });

  @override
  State<_EoStatCard> createState() => _EoStatCardState();
}

class _EoStatCardState extends State<_EoStatCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final label = (widget.metric['label'] ?? '').toString();
    final value = (widget.metric['value'] ?? '0').toString();
    final trend = (widget.metric['trend'] ?? '').toString();
    final icon = (widget.metric['icon'] as IconData?) ?? Icons.analytics_outlined;
    final statusColor = widget.metric['statusColor'] as Color?;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.all(16),
          decoration: EoDesignTokens.cardDecoration(widget.isDark, hovered: _hovered),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: EoDesignTokens.bodyStyle(
                        widget.isDark,
                        size: 12.5,
                        weight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: widget.isDark
                          ? EoDesignTokens.primaryBlue.withValues(alpha: 0.18)
                          : EoDesignTokens.primaryBlueSoft,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(
                      icon,
                      size: 18,
                      color: EoDesignTokens.primaryBlue,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EoDesignTokens.headingStyle(
                  widget.isDark,
                  size: 20,
                  weight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  if (statusColor != null) ...[
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Expanded(
                    child: Text(
                      trend,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: EoDesignTokens.bodyStyle(
                        widget.isDark,
                        size: 11,
                        weight: FontWeight.w500,
                        color: statusColor ?? EoDesignTokens.mutedColor(widget.isDark),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// EO Event Command Center: Tab 1 (Countdown H-X & Crew Readiness), Tab 2 (Proposals & Running Contracts).
class EoCommandCenterSection extends StatefulWidget {
  final bool isDark;
  final List<Map<String, dynamic>> eventCommandList;
  final List<Map<String, dynamic>> pendingProposals;
  final List<Map<String, dynamic>> runningContracts;
  final List<Map<String, dynamic>> fallbackProjectNeeds;
  final List<JobContract> userContracts;
  final ValueChanged<Map<String, dynamic>> onTapNeed;
  final ValueChanged<Map<String, dynamic>> onTapProposal;
  final VoidCallback onViewAllProjects;
  final VoidCallback onCreateEvent;
  final VoidCallback onFindVendor;

  const EoCommandCenterSection({
    super.key,
    required this.isDark,
    required this.eventCommandList,
    required this.pendingProposals,
    required this.runningContracts,
    required this.fallbackProjectNeeds,
    required this.userContracts,
    required this.onTapNeed,
    required this.onTapProposal,
    required this.onViewAllProjects,
    required this.onCreateEvent,
    required this.onFindVendor,
  });

  @override
  State<EoCommandCenterSection> createState() => _EoCommandCenterSectionState();
}

class _EoCommandCenterSectionState extends State<EoCommandCenterSection> {
  int _activeTab = 0; // 0 = Countdown & Kru, 1 = Proposal & Kontrak

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final events = widget.eventCommandList.isNotEmpty
        ? widget.eventCommandList
        : widget.fallbackProjectNeeds;
    final combinedContracts = <Map<String, dynamic>>[
      ...widget.runningContracts,
      for (final c in widget.userContracts)
        if (!widget.runningContracts.any((rc) => rc['id']?.toString() == c.id))
          {
            'id': c.id,
            'title': c.title,
            'partner_name':
                (c.creator?['name'] ?? c.client?['name'] ?? 'Partner Vendor')
                    .toString(),
            'agreed_price': 'Rp ${c.agreedPrice.toStringAsFixed(0)}',
            'work_status': c.workStatus,
            'payment_status': c.paymentStatus,
          },
    ];

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: EoDesignTokens.cardDecoration(isDark),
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
                    label: 'Countdown & Kesiapan Kru (${events.length})',
                    icon: Icons.event_available_rounded,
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
                style: TextButton.styleFrom(
                  foregroundColor: EoDesignTokens.primaryBlue,
                ),
                icon: const Icon(Icons.open_in_new_rounded, size: 15),
                label: const Text(
                  'Kelola Semua Event',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_activeTab == 0)
            _buildCommandEventsTab(events, isDark)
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
    return InkWell(
      onTap: () => setState(() => _activeTab = index),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? EoDesignTokens.primaryBlue
              : (isDark ? EoDesignTokens.bgDark : EoDesignTokens.bgOffWhite),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected
                ? EoDesignTokens.primaryBlue
                : EoDesignTokens.cardBorder(isDark),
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
                  : EoDesignTokens.mutedColor(isDark),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected
                    ? Colors.white
                    : EoDesignTokens.headingColor(isDark),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCommandEventsTab(
    List<Map<String, dynamic>> events,
    bool isDark,
  ) {
    if (events.isEmpty) {
      return _emptyState(
        icon: Icons.festival_outlined,
        title: 'Belum Ada Event Aktif Terdaftar',
        subtitle:
            'Buat brief event baru untuk memantau countdown H-X, slot kru/vendor, dan anggaran escrow dalam satu Command Center.',
        ctaLabel: 'Buat Event Baru',
        onTap: widget.onCreateEvent,
        isDark: isDark,
      );
    }

    return Column(
      children: events.take(5).map((ev) {
        final title = (ev['title'] ?? 'Event Tanpa Judul').toString();
        final location = (ev['location'] ?? 'Indonesia').toString();
        final countdownLabel =
            (ev['countdown_label'] ?? 'Jadwal Fleksibel').toString();
        final daysRemaining = ev['days_remaining'] is num
            ? (ev['days_remaining'] as num).toInt()
            : null;
        final crewFilled = (ev['crew_filled'] as num?)?.toInt() ?? 0;
        final crewTotal = ((ev['crew_total'] as num?)?.toInt() ?? 1).clamp(1, 999);
        final pendingApplicants =
            (ev['pending_applicants'] as num?)?.toInt() ?? 0;
        final crewPct = (crewFilled / crewTotal).clamp(0.0, 1.0);
        final isUrgent = daysRemaining != null && daysRemaining >= 0 && daysRemaining <= 7;
        final countdownColor = isUrgent
            ? EoDesignTokens.statusWarning
            : EoDesignTokens.primaryBlue;

        return InkWell(
          onTap: () => widget.onTapNeed(ev),
          borderRadius: BorderRadius.circular(EoDesignTokens.radiusControl),
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? EoDesignTokens.bgDark : EoDesignTokens.bgOffWhite,
              borderRadius: BorderRadius.circular(EoDesignTokens.radiusControl),
              border: Border.all(color: EoDesignTokens.cardBorder(isDark)),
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
                        color: countdownColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        countdownLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: countdownColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: EoDesignTokens.headingStyle(
                          isDark,
                          size: 13.5,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (pendingApplicants > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: EoDesignTokens.statusWarning.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '$pendingApplicants pelamar baru',
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: EoDesignTokens.statusWarning,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '$location${(ev['budget_range']?.toString().isNotEmpty ?? false) ? ' • ${ev['budget_range']}' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EoDesignTokens.bodyStyle(isDark, size: 11.5),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Kesiapan Slot Kru / Vendor: $crewFilled / $crewTotal terisi',
                      style: EoDesignTokens.bodyStyle(
                        isDark,
                        size: 11,
                        weight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'Kelola Pelamar →',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: EoDesignTokens.primaryBlue,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: crewPct,
                    minHeight: 6,
                    backgroundColor: EoDesignTokens.cardBorder(isDark),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      crewPct >= 1.0
                          ? EoDesignTokens.statusSuccess
                          : EoDesignTokens.primaryBlue,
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
    if (widget.pendingProposals.isEmpty && contracts.isEmpty) {
      return _emptyState(
        icon: Icons.assignment_turned_in_outlined,
        title: 'Belum Ada Proposal atau Kontrak Berjalan',
        subtitle:
            'Rekrut vendor terverifikasi untuk memulai kontrak dan pengawalan milestone escrow.',
        ctaLabel: 'Cari Vendor Mitra',
        onTap: widget.onFindVendor,
        isDark: isDark,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.pendingProposals.isNotEmpty) ...[
          Text(
            'Aksi Mendesak — Proposal Vendor Menunggu Review',
            style: EoDesignTokens.headingStyle(isDark, size: 13),
          ),
          const SizedBox(height: 8),
          ...widget.pendingProposals.take(4).map((prop) {
            final oppTitle =
                (prop['opportunity_title'] ?? 'Proposal Vendor').toString();
            final vendorName =
                (prop['creator_name'] ?? 'Vendor Pelamar').toString();
            final roleSlug =
                (prop['sub_role_slug'] ?? 'vendor').toString().replaceAll('_', ' ');
            final bid = (prop['bid_price'] ?? 'Negosiasi').toString();
            return InkWell(
              onTap: () => widget.onTapProposal(prop),
              borderRadius: BorderRadius.circular(EoDesignTokens.radiusControl),
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? EoDesignTokens.bgDark : EoDesignTokens.bgOffWhite,
                  borderRadius:
                      BorderRadius.circular(EoDesignTokens.radiusControl),
                  border: Border.all(
                    color: EoDesignTokens.statusWarning.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: EoDesignTokens.statusWarning.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.mark_email_unread_outlined,
                        size: 17,
                        color: EoDesignTokens.statusWarning,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$vendorName ($roleSlug)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: EoDesignTokens.headingStyle(isDark, size: 13),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$oppTitle • $bid',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: EoDesignTokens.bodyStyle(isDark, size: 11.5),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: EoDesignTokens.primaryBlue,
                    ),
                  ],
                ),
              ),
            );
          }),
          if (contracts.isNotEmpty) const SizedBox(height: 14),
        ],
        if (contracts.isNotEmpty) ...[
          Text(
            'Kontrak Vendor Berjalan',
            style: EoDesignTokens.headingStyle(isDark, size: 13),
          ),
          const SizedBox(height: 8),
          ...contracts.take(4).map((c) {
            final title = (c['title'] ?? 'Kontrak Event').toString();
            final partner =
                (c['partner_name'] ?? c['creator_name'] ?? 'Mitra Vendor')
                    .toString();
            final price = (c['agreed_price'] ?? 'Rp 0').toString();
            final workStatus =
                (c['work_status'] ?? 'in_progress').toString().toLowerCase();
            final statusInfo = switch (workStatus) {
              'completed' => ('Selesai', EoDesignTokens.statusSuccess),
              'submitted' || 'review' => ('Review', EoDesignTokens.statusWarning),
              'revision' => ('Revisi', EoDesignTokens.statusDanger),
              _ => ('Berjalan', EoDesignTokens.primaryBlue),
            };
            return InkWell(
              onTap: widget.onViewAllProjects,
              borderRadius: BorderRadius.circular(EoDesignTokens.radiusControl),
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? EoDesignTokens.bgDark : EoDesignTokens.bgOffWhite,
                  borderRadius:
                      BorderRadius.circular(EoDesignTokens.radiusControl),
                  border: Border.all(color: EoDesignTokens.cardBorder(isDark)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: EoDesignTokens.primaryBlue.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.work_outline_rounded,
                        size: 17,
                        color: EoDesignTokens.primaryBlue,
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
                            style: EoDesignTokens.headingStyle(isDark, size: 13),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$partner • $price',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: EoDesignTokens.bodyStyle(isDark, size: 11.5),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: statusInfo.$2.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        statusInfo.$1,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: statusInfo.$2,
                        ),
                      ),
                    ),
                  ],
                ),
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
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
      decoration: BoxDecoration(
        color: isDark ? EoDesignTokens.bgDark : EoDesignTokens.bgOffWhite,
        borderRadius: BorderRadius.circular(EoDesignTokens.radiusControl),
        border: Border.all(color: EoDesignTokens.cardBorder(isDark)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 28, color: EoDesignTokens.mutedColor(isDark)),
          const SizedBox(height: 8),
          Text(
            title,
            style: EoDesignTokens.headingStyle(isDark, size: 13),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: EoDesignTokens.bodyStyle(isDark, size: 11.5, height: 1.4),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: onTap,
            style: EoDesignTokens.secondaryButtonStyle(isDark),
            child: Text(ctaLabel),
          ),
        ],
      ),
    );
  }
}

/// Database-backed Active Events, Proposals & Running Contracts cards for EO.
class EoEventsAndContractsSection extends StatelessWidget {
  final bool isDark;
  final List<Map<String, dynamic>> projectNeeds;
  final List<Map<String, dynamic>> incomingProposals;
  final List<Map<String, dynamic>> runningContracts;
  final List<JobContract> userContracts;
  final ValueChanged<Map<String, dynamic>> onTapNeed;
  final ValueChanged<Map<String, dynamic>> onTapProposal;
  final VoidCallback onViewAllProjects;
  final VoidCallback onCreateEvent;
  final VoidCallback onFindVendor;

  const EoEventsAndContractsSection({
    super.key,
    required this.isDark,
    required this.projectNeeds,
    required this.incomingProposals,
    required this.runningContracts,
    required this.userContracts,
    required this.onTapNeed,
    required this.onTapProposal,
    required this.onViewAllProjects,
    required this.onCreateEvent,
    required this.onFindVendor,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final twoCol = screenWidth > 820;

    final combinedContracts = <Map<String, dynamic>>[
      ...runningContracts,
      for (final c in userContracts)
        if (!runningContracts.any((rc) => rc['id']?.toString() == c.id))
          {
            'id': c.id,
            'title': c.title,
            'creator_name':
                (c.creator?['name'] ?? c.client?['name'] ?? 'Partner Vendor')
                    .toString(),
            'agreed_price': 'Rp ${c.agreedPrice.toStringAsFixed(0)}',
            'deadline': c.deadline ?? '-',
            'work_status': c.workStatus,
          },
    ];

    final eventsCard = _buildEventsCard();
    final contractsCard = _buildContractsAndProposalsCard(combinedContracts);

    if (twoCol) {
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: eventsCard),
            const SizedBox(width: 16),
            Expanded(child: contractsCard),
          ],
        ),
      );
    }

    return Column(
      children: [
        eventsCard,
        const SizedBox(height: 16),
        contractsCard,
      ],
    );
  }

  Widget _buildEventsCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: EoDesignTokens.cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.event_note_outlined, size: 18, color: EoDesignTokens.primaryBlue),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Event & Kebutuhan Aktif',
                  style: EoDesignTokens.headingStyle(isDark, size: 15),
                ),
              ),
              TextButton(
                onPressed: onViewAllProjects,
                style: TextButton.styleFrom(foregroundColor: EoDesignTokens.primaryBlue),
                child: const Text('Lihat Semua', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (projectNeeds.isEmpty)
            _buildEmptyPanel(
              icon: Icons.festival_outlined,
              title: 'Belum Ada Event Terdaftar',
              subtitle: 'Buat brief event baru untuk merekrut vendor dan mengelola anggaran acara.',
              ctaLabel: 'Buat Event Baru',
              onTap: onCreateEvent,
            )
          else
            Column(
              children: projectNeeds.take(4).map((need) {
                final title = (need['title'] ?? 'Event Tanpa Judul').toString();
                final location = (need['location'] ?? 'Indonesia').toString();
                final status = (need['status'] ?? 'open').toString().toLowerCase();
                final budget = (need['budget_range'] ?? need['budget'] ?? '').toString();
                final rawThumb = (need['poster_url'] ?? need['banner_url'] ?? need['image_url'] ?? '').toString();

                final isOpen = status == 'open' || status == 'in_progress';
                final badgeColor = isOpen ? EoDesignTokens.statusSuccess : EoDesignTokens.textSecondary;
                final badgeText = isOpen ? 'Aktif' : 'Selesai';

                return InkWell(
                  onTap: () => onTapNeed(need),
                  borderRadius: BorderRadius.circular(EoDesignTokens.radiusControl),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark ? EoDesignTokens.bgDark : EoDesignTokens.bgOffWhite,
                      borderRadius: BorderRadius.circular(EoDesignTokens.radiusControl),
                      border: Border.all(color: EoDesignTokens.cardBorder(isDark)),
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: SizedBox(
                            width: 48,
                            height: 48,
                            child: rawThumb.isNotEmpty
                                ? CachedNetworkImage(
                                    imageUrl: ApiService.resolveAssetUrl(rawThumb),
                                    fit: BoxFit.cover,
                                    errorWidget: (_, _, _) => _defaultEventThumb(),
                                  )
                                : _defaultEventThumb(),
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
                                style: EoDesignTokens.headingStyle(isDark, size: 13, weight: FontWeight.w600),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                location,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: EoDesignTokens.bodyStyle(isDark, size: 11.5),
                              ),
                              if (budget.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(
                                  budget,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: EoDesignTokens.primaryBlue,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: badgeColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(EoDesignTokens.radiusPill),
                          ),
                          child: Text(
                            badgeText,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: badgeColor,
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

  Widget _defaultEventThumb() => Container(
        color: isDark ? EoDesignTokens.surfaceDark : EoDesignTokens.primaryBlueSoft,
        child: const Icon(Icons.festival_outlined, size: 22, color: EoDesignTokens.primaryBlue),
      );

  Widget _buildContractsAndProposalsCard(List<Map<String, dynamic>> contracts) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: EoDesignTokens.cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.handshake_outlined, size: 18, color: EoDesignTokens.primaryBlue),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Vendor Partner & Kontrak Berjalan',
                  style: EoDesignTokens.headingStyle(isDark, size: 15),
                ),
              ),
              TextButton(
                onPressed: onViewAllProjects,
                style: TextButton.styleFrom(foregroundColor: EoDesignTokens.primaryBlue),
                child: const Text('Lihat Semua', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (contracts.isEmpty && incomingProposals.isEmpty)
            _buildEmptyPanel(
              icon: Icons.assignment_turned_in_outlined,
              title: 'Belum Ada Kontrak atau Proposal',
              subtitle: 'Hubungi vendor terverifikasi untuk memulai kontrak dan pengawalan milestone escrow.',
              ctaLabel: 'Cari Vendor Mitra',
              onTap: onFindVendor,
            )
          else
            Column(
              children: [
                ...contracts.take(3).map((c) {
                  final title = (c['title'] ?? 'Kontrak Event').toString();
                  final partner = (c['creator_name'] ?? 'Mitra Vendor').toString();
                  final price = (c['agreed_price'] ?? 'Rp 0').toString();
                  final workStatus = (c['work_status'] ?? 'in_progress').toString().toLowerCase();

                  final statusInfo = switch (workStatus) {
                    'completed' => ('Selesai', EoDesignTokens.statusSuccess),
                    'submitted' || 'review' => ('Review', EoDesignTokens.statusWarning),
                    'revision' => ('Revisi', EoDesignTokens.statusDanger),
                    _ => ('Berjalan', EoDesignTokens.primaryBlue),
                  };

                  return InkWell(
                    onTap: onViewAllProjects,
                    borderRadius: BorderRadius.circular(EoDesignTokens.radiusControl),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isDark ? EoDesignTokens.bgDark : EoDesignTokens.bgOffWhite,
                        borderRadius: BorderRadius.circular(EoDesignTokens.radiusControl),
                        border: Border.all(color: EoDesignTokens.cardBorder(isDark)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? EoDesignTokens.primaryBlue.withValues(alpha: 0.2)
                                  : EoDesignTokens.primaryBlueSoft,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.work_outline_rounded,
                              size: 18,
                              color: EoDesignTokens.primaryBlue,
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
                                  style: EoDesignTokens.headingStyle(isDark, size: 13, weight: FontWeight.w600),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '$partner • $price',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: EoDesignTokens.bodyStyle(isDark, size: 11.5),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: statusInfo.$2.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(EoDesignTokens.radiusPill),
                            ),
                            child: Text(
                              statusInfo.$1,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: statusInfo.$2,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                ...incomingProposals.take(2).map((prop) {
                  final oppTitle = (prop['opportunity_title'] ?? 'Proposal Vendor').toString();
                  final vendorName = (prop['creator_name'] ?? 'Vendor').toString();
                  final bid = (prop['bid_price'] ?? '').toString();
                  return InkWell(
                    onTap: () => onTapProposal(prop),
                    borderRadius: BorderRadius.circular(EoDesignTokens.radiusControl),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isDark ? EoDesignTokens.bgDark : EoDesignTokens.bgOffWhite,
                        borderRadius: BorderRadius.circular(EoDesignTokens.radiusControl),
                        border: Border.all(color: EoDesignTokens.cardBorder(isDark)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: EoDesignTokens.statusWarningBg,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.mark_email_unread_outlined,
                              size: 18,
                              color: EoDesignTokens.statusWarning,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  oppTitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: EoDesignTokens.headingStyle(isDark, size: 13, weight: FontWeight.w600),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Proposal $vendorName${bid.isNotEmpty ? ' • $bid' : ''}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: EoDesignTokens.bodyStyle(isDark, size: 11.5),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right_rounded, size: 18, color: EoDesignTokens.textSecondary),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildEmptyPanel({
    required IconData icon,
    required String title,
    required String subtitle,
    required String ctaLabel,
    required VoidCallback onTap,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
      decoration: BoxDecoration(
        color: isDark ? EoDesignTokens.bgDark : EoDesignTokens.bgOffWhite,
        borderRadius: BorderRadius.circular(EoDesignTokens.radiusControl),
        border: Border.all(color: EoDesignTokens.cardBorder(isDark)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 28, color: EoDesignTokens.mutedColor(isDark)),
          const SizedBox(height: 8),
          Text(
            title,
            style: EoDesignTokens.headingStyle(isDark, size: 13),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: EoDesignTokens.bodyStyle(isDark, size: 11.5, height: 1.4),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: onTap,
            style: EoDesignTokens.secondaryButtonStyle(isDark),
            child: Text(ctaLabel),
          ),
        ],
      ),
    );
  }
}

/// Complete Right Sidebar Panel strictly structured for Event Organizer dashboard.
class EoRightSidebarPanel extends StatelessWidget {
  final UserModel user;
  final bool isDark;
  final Map<String, dynamic> summary;
  final Map<String, dynamic> agencyProfile;
  final VoidCallback onCompleteProfile;
  final VoidCallback onViewProfile;
  final VoidCallback? onAgencyProfileUpdated;
  final ValueChanged<String> onTapQuickAction;

  const EoRightSidebarPanel({
    super.key,
    required this.user,
    required this.isDark,
    this.summary = const {},
    this.agencyProfile = const {},
    required this.onCompleteProfile,
    required this.onViewProfile,
    this.onAgencyProfileUpdated,
    required this.onTapQuickAction,
  });

  static const List<Map<String, dynamic>> _quickActions = [
    {'icon': Icons.inventory_2_outlined, 'label': 'Paket Event'},
    {'icon': Icons.calendar_month_outlined, 'label': 'Jadwal & Rundown'},
    {'icon': Icons.handshake_outlined, 'label': 'Vendor Partner'},
    {'icon': Icons.timeline_outlined, 'label': 'Timeline EO'},
    {'icon': Icons.account_balance_wallet_outlined, 'label': 'Tarik Saldo'},
    {'icon': Icons.insights_outlined, 'label': 'Grafik Performa'},
  ];

  @override
  Widget build(BuildContext context) {
    final completeness = ProfileCompleteness.calculate(user);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Akun Saya
        Container(
          padding: const EdgeInsets.all(18),
          decoration: EoDesignTokens.cardDecoration(isDark),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: EoDesignTokens.primaryBlueSoft,
                    backgroundImage: user.avatarUrl?.isNotEmpty == true
                        ? CachedNetworkImageProvider(
                            ApiService.resolveAssetUrl(user.avatarUrl!),
                          )
                        : null,
                    child: user.avatarUrl?.isNotEmpty != true
                        ? const Icon(Icons.person_rounded, color: EoDesignTokens.primaryBlue, size: 24)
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
                          style: EoDesignTokens.headingStyle(isDark, size: 14),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Event Organizer',
                          style: EoDesignTokens.bodyStyle(isDark, size: 11.5),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: onViewProfile,
                    style: TextButton.styleFrom(
                      foregroundColor: EoDesignTokens.primaryBlue,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text('Profil', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Kelengkapan profil',
                    style: EoDesignTokens.bodyStyle(isDark, size: 11.5),
                  ),
                  Text(
                    '${completeness.percentage}%',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: EoDesignTokens.primaryBlue,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: completeness.percentage / 100.0,
                  minHeight: 6,
                  backgroundColor: isDark ? EoDesignTokens.bgDark : EoDesignTokens.borderLight,
                  valueColor: const AlwaysStoppedAnimation<Color>(EoDesignTokens.primaryBlue),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: onCompleteProfile,
                  style: EoDesignTokens.secondaryButtonStyle(isDark),
                  child: const Text('Lengkapi Profil'),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // 2. Aksi Cepat (3x2 grid)
        Container(
          padding: const EdgeInsets.all(18),
          decoration: EoDesignTokens.cardDecoration(isDark),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Aksi Cepat', style: EoDesignTokens.headingStyle(isDark, size: 14)),
              const SizedBox(height: 12),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: 0.92,
                ),
                itemCount: _quickActions.length,
                itemBuilder: (context, index) {
                  final item = _quickActions[index];
                  final label = item['label'] as String;
                  final icon = item['icon'] as IconData;
                  return Tooltip(
                    message: label,
                    child: InkWell(
                      onTap: () => onTapQuickAction(label),
                      borderRadius: BorderRadius.circular(EoDesignTokens.radiusControl),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: isDark ? EoDesignTokens.bgDark : EoDesignTokens.bgOffWhite,
                          borderRadius: BorderRadius.circular(EoDesignTokens.radiusControl),
                          border: Border.all(color: EoDesignTokens.cardBorder(isDark)),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? EoDesignTokens.primaryBlue.withValues(alpha: 0.2)
                                    : EoDesignTokens.primaryBlueSoft,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(icon, size: 17, color: EoDesignTokens.primaryBlue),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              label,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: EoDesignTokens.headingStyle(
                                isDark,
                                size: 10.5,
                                weight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // 3. Spesialisasi & Skala Agensi EO (100% DB — menggantikan Tips AI statis)
        _buildEoAgencyProfileCard(context),

        const SizedBox(height: 14),

        // 4. Ringkasan Arus Kas & Escrow Event (100% DB)
        _buildEoCashflowEscrowCard(),

        const SizedBox(height: 14),

        // 5. Paket Pro Card
        EoRightPaketProCard(user: user),
      ],
    );
  }

  Widget _buildEoAgencyProfileCard(BuildContext context) {
    final eventTypes = ((agencyProfile['eo_event_types'] as List?) ?? const [])
        .map((e) => e.toString())
        .toList();
    final audienceScale =
        (agencyProfile['eo_audience_scale'] ?? '').toString().trim();
    final serviceAreas =
        ((agencyProfile['eo_service_areas'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: EoDesignTokens.cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: isDark
                          ? EoDesignTokens.primaryBlue.withValues(alpha: 0.2)
                          : EoDesignTokens.primaryBlueSoft,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.festival_outlined,
                      size: 16,
                      color: EoDesignTokens.primaryBlue,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Profil Skala Agensi EO',
                    style: EoDesignTokens.headingStyle(isDark, size: 14),
                  ),
                ],
              ),
              TextButton(
                onPressed: () => _showEditAgencyDialog(
                  context,
                  eventTypes,
                  audienceScale,
                  serviceAreas,
                ),
                style: TextButton.styleFrom(
                  foregroundColor: EoDesignTokens.primaryBlue,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Edit',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _agencyChipBlock(
            title: 'Jenis Event Utama',
            items: eventTypes,
            emptyText: 'Belum diatur (Konser, Corporate, Seminar, Expo)',
          ),
          const SizedBox(height: 10),
          Text(
            'Skala Kapasitas Audiens',
            style: EoDesignTokens.bodyStyle(
              isDark,
              size: 11,
              weight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            audienceScale.isNotEmpty
                ? audienceScale
                : 'Belum diatur (misal: 100 – 1.000 pax)',
            style: EoDesignTokens.headingStyle(
              isDark,
              size: 12.5,
              weight: audienceScale.isNotEmpty ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
          const SizedBox(height: 10),
          _agencyChipBlock(
            title: 'Wilayah Operasional',
            items: serviceAreas,
            emptyText: 'Belum diatur (Jabodetabek, Bandung, Nasional)',
          ),
        ],
      ),
    );
  }

  Widget _agencyChipBlock({
    required String title,
    required List<String> items,
    required String emptyText,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: EoDesignTokens.bodyStyle(
            isDark,
            size: 11,
            weight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 5),
        if (items.isEmpty)
          Text(
            emptyText,
            style: EoDesignTokens.bodyStyle(isDark, size: 11.5),
          )
        else
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: items.map((label) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isDark
                      ? EoDesignTokens.primaryBlue.withValues(alpha: 0.18)
                      : EoDesignTokens.primaryBlueSoft,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: EoDesignTokens.primaryBlue.withValues(alpha: 0.28),
                  ),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white : EoDesignTokens.primaryBlue,
                  ),
                ),
              );
            }).toList(),
          ),
      ],
    );
  }

  Widget _buildEoCashflowEscrowCard() {
    final managedBudget = summary['managed_budget']?.toString() ?? 'Rp 0';
    final escrowHeld = summary['escrow_held_formatted']?.toString() ?? 'Rp 0';
    final disbursed = summary['disbursed_formatted']?.toString() ?? 'Rp 0';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: EoDesignTokens.cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: EoDesignTokens.statusSuccess.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.verified_user_outlined,
                  size: 16,
                  color: EoDesignTokens.statusSuccess,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Arus Kas & Escrow Event',
                  style: EoDesignTokens.headingStyle(isDark, size: 13.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _cashflowRow('Total Kontrak Event', managedBudget, EoDesignTokens.headingColor(isDark)),
          const SizedBox(height: 6),
          _cashflowRow('Dana Tertahan Escrow', escrowHeld, EoDesignTokens.primaryBlue),
          const SizedBox(height: 6),
          _cashflowRow('Tersalurkan / Selesai', disbursed, EoDesignTokens.statusSuccess),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isDark
                  ? EoDesignTokens.statusSuccess.withValues(alpha: 0.14)
                  : EoDesignTokens.statusSuccessBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: EoDesignTokens.statusSuccess.withValues(alpha: 0.3),
              ),
            ),
            child: const Row(
              children: [
                Icon(Icons.shield_rounded, size: 15, color: EoDesignTokens.statusSuccess),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Dana vendor hanya cair setelah hasil kerja disetujui EO.',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: EoDesignTokens.statusSuccess,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _cashflowRow(String label, String value, Color valueColor) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: EoDesignTokens.bodyStyle(isDark, size: 11.5)),
        Text(
          value,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: valueColor,
          ),
        ),
      ],
    );
  }

  Future<void> _showEditAgencyDialog(
    BuildContext context,
    List<String> initialTypes,
    String initialScale,
    List<String> initialAreas,
  ) async {
    const presetTypes = [
      'Konser & Festival',
      'Corporate Gathering',
      'Seminar & Konferensi',
      'Pameran & Expo',
      'Wedding & Gala',
      'Pentas Sekolah & Kampus',
      'Brand Activation',
      'Olahraga & Komunitas',
    ];
    const scaleOptions = [
      'Skala Kecil (< 100 pax)',
      'Skala Menengah (100 – 500 pax)',
      'Skala Besar (500 – 2.000 pax)',
      'Skala Festival (> 2.000 pax)',
    ];

    final selectedTypes = Set<String>.from(initialTypes);
    String selectedScale = scaleOptions.contains(initialScale)
        ? initialScale
        : scaleOptions[1];
    final areaCtrl = TextEditingController(text: initialAreas.join(', '));
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Atur Profil Skala Agensi EO'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Jenis Event Utama:',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: presetTypes.map((type) {
                    final selected = selectedTypes.contains(type);
                    return FilterChip(
                      label: Text(type, style: const TextStyle(fontSize: 11.5)),
                      selected: selected,
                      onSelected: (v) {
                        setDialogState(() {
                          if (v) {
                            selectedTypes.add(type);
                          } else {
                            selectedTypes.remove(type);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: selectedScale,
                  decoration: const InputDecoration(
                    labelText: 'Skala Kapasitas Audiens',
                    border: OutlineInputBorder(),
                  ),
                  items: scaleOptions
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selectedScale = v);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: areaCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Wilayah Operasional (pisahkan koma)',
                    hintText: 'Jabodetabek, Bandung, Surabaya',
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
                      final areas = areaCtrl.text
                          .split(',')
                          .map((e) => e.trim())
                          .where((e) => e.isNotEmpty)
                          .toList();
                      final res = await EoAgencyService.updateAgencyProfile(
                        eventTypes: selectedTypes.toList(),
                        audienceScale: selectedScale,
                        serviceAreas: areas,
                      );
                      if (!dialogCtx.mounted) return;
                      Navigator.pop(dialogCtx);
                      if (res['status'] == true) {
                        onAgencyProfileUpdated?.call();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Profil skala agensi EO berhasil disimpan.',
                              ),
                            ),
                          );
                        }
                      } else if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              res['message']?.toString() ??
                                  'Gagal menyimpan profil EO.',
                            ),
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
    areaCtrl.dispose();
  }
}
