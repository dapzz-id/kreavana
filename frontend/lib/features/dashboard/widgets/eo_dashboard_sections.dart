import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../models/job_contract.dart';
import '../../../models/user_model.dart';
import '../../../services/api_service.dart';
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
  final VoidCallback onCompleteProfile;
  final VoidCallback onViewProfile;
  final ValueChanged<String> onTapQuickAction;

  const EoRightSidebarPanel({
    super.key,
    required this.user,
    required this.isDark,
    required this.onCompleteProfile,
    required this.onViewProfile,
    required this.onTapQuickAction,
  });

  static const List<Map<String, dynamic>> _quickActions = [
    {'icon': Icons.inventory_2_outlined, 'label': 'Paket Event'},
    {'icon': Icons.calendar_month_outlined, 'label': 'Jadwal Event'},
    {'icon': Icons.handshake_outlined, 'label': 'Vendor Partner'},
    {'icon': Icons.timeline_outlined, 'label': 'Timeline EO'},
    {'icon': Icons.account_balance_wallet_outlined, 'label': 'Tarik Saldo'},
    {'icon': Icons.insights_outlined, 'label': 'Grafik Performa'},
  ];

  static const List<String> _aiTips = [
    'Siapkan rundown teknis dan checklist perlengkapan H-7 sebelum hari-H acara.',
    'Gunakan pembayaran milestone escrow untuk mengurangi risiko antar vendor.',
    'Sinkronisasi jadwal gladi resik dan koordinasi vendor secara real-time.',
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

        // 3. Tips dari AI
        Container(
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
                      color: isDark
                          ? EoDesignTokens.primaryBlue.withValues(alpha: 0.2)
                          : EoDesignTokens.primaryBlueSoft,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      size: 16,
                      color: EoDesignTokens.primaryBlue,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text('Tips dari AI', style: EoDesignTokens.headingStyle(isDark, size: 14)),
                ],
              ),
              const SizedBox(height: 12),
              ..._aiTips.map(
                (tip) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        margin: const EdgeInsets.only(top: 5),
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: EoDesignTokens.primaryBlue,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          tip,
                          style: EoDesignTokens.bodyStyle(isDark, size: 12, height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // 4. Proteksi Transaksi & Escrow
        Container(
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
                      'Proteksi Transaksi & Escrow',
                      style: EoDesignTokens.headingStyle(isDark, size: 13.5),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isDark
                      ? EoDesignTokens.statusSuccess.withValues(alpha: 0.15)
                      : EoDesignTokens.statusSuccessBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: EoDesignTokens.statusSuccess.withValues(alpha: 0.3),
                  ),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.shield_rounded, size: 16, color: EoDesignTokens.statusSuccess),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Dana Anda 100% aman dalam rekening escrow Kreavana.',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: EoDesignTokens.statusSuccess,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _TrustRow(
                icon: Icons.check_circle_outline,
                text: 'Pembayaran dicairkan hanya setelah hasil kerja vendor disetujui.',
                isDark: isDark,
              ),
              const SizedBox(height: 8),
              _TrustRow(
                icon: Icons.refresh_rounded,
                text: 'Garansi revisi terjamin sesuai kesepakatan brief acara.',
                isDark: isDark,
              ),
              const SizedBox(height: 8),
              _TrustRow(
                icon: Icons.copyright_outlined,
                text: 'Hak cipta & kepemilikan hasil karya sesuai kesepakatan kontrak.',
                isDark: isDark,
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // 5. Paket Pro Card
        EoRightPaketProCard(user: user),
      ],
    );
  }
}

class _TrustRow extends StatelessWidget {
  final IconData icon;
  final String text;
  final bool isDark;

  const _TrustRow({
    required this.icon,
    required this.text,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 14, color: EoDesignTokens.primaryBlue),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: EoDesignTokens.bodyStyle(isDark, size: 11.5, height: 1.4),
          ),
        ),
      ],
    );
  }
}
