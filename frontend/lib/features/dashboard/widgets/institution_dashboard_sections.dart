import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../models/user_model.dart';
import '../../../services/institution_academic_service.dart';
import '../../../services/profile_completeness_service.dart';
import 'institution_design_tokens.dart';

/// 1. Portal Institusi Pendidikan Hero Banner (1-Tone Academic Indigo)
class InstitutionHeroBanner extends StatelessWidget {
  final UserModel user;
  final bool isDark;
  final VoidCallback onOpenPrograms;
  final VoidCallback onOpenShowcases;

  const InstitutionHeroBanner({
    super.key,
    required this.user,
    required this.isDark,
    required this.onOpenPrograms,
    required this.onOpenShowcases,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isCompact = screenWidth < 600;
    final name = user.name.trim().isNotEmpty
        ? user.name.trim()
        : 'Institusi Pendidikan';
    final canPrograms = user.hasInstitutionPermission('program_magang');
    final canShowcases = user.hasInstitutionPermission('karya_siswa');

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isCompact ? 18 : 24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            InstitutionDesignTokens.portalDark,
            InstitutionDesignTokens.portalSlate,
            InstitutionDesignTokens.primaryDeep,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: InstitutionDesignTokens.primaryBright.withValues(alpha: 0.35),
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
                    Icon(Icons.school_rounded,
                        size: 12, color: Color(0xFFC7D2FE)),
                    SizedBox(width: 6),
                    Text(
                      'PORTAL INSTITUSI PENDIDIKAN',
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
                    color: InstitutionDesignTokens.statusSuccess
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
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  user.isInstitutionAdmin ? 'Admin Institusi' : 'Staf / Pembimbing',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Halo, $name!',
            style: TextStyle(
              fontFamily: InstitutionDesignTokens.primaryFontFamily,
              fontSize: isCompact ? 20 : 24,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Kelola program magang & Teaching Factory, kurasi karya peserta didik, pantau kemitraan industri/antar-institusi, dan tata kelola MoU dalam satu portal.',
            style: TextStyle(
              fontSize: isCompact ? 12.5 : 13.5,
              color: Colors.white.withValues(alpha: 0.85),
              height: 1.45,
            ),
          ),
          if ((user.institutionCode != null && user.institutionCode!.isNotEmpty) ||
              (user.referralCode != null && user.referralCode!.isNotEmpty)) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                if (user.institutionCode != null &&
                    user.institutionCode!.isNotEmpty)
                  _buildHeroCodeChip(
                    context,
                    label: 'Kode Institusi',
                    code: user.institutionCode!,
                    icon: Icons.account_balance_rounded,
                  ),
                if (user.referralCode != null && user.referralCode!.isNotEmpty)
                  _buildHeroCodeChip(
                    context,
                    label: 'Kode Referral',
                    code: user.referralCode!,
                    icon: Icons.card_giftcard_rounded,
                  ),
              ],
            ),
          ],
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (canPrograms)
                ElevatedButton.icon(
                  onPressed: onOpenPrograms,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: InstitutionDesignTokens.primaryBright,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.work_outline_rounded, size: 17),
                  label: const Text(
                    'Program & Magang',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
              if (canShowcases)
                OutlinedButton.icon(
                  onPressed: onOpenShowcases,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.collections_bookmark_outlined, size: 17),
                  label: const Text(
                    'Kurasi Karya Peserta',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
  Widget _buildHeroCodeChip(
    BuildContext context, {
    required String label,
    required String code,
    required IconData icon,
  }) {
    return InkWell(
      onTap: () {
        Clipboard.setData(ClipboardData(text: code));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$label ($code) disalin ke clipboard.'),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ),
        );
      },
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white.withValues(alpha: 0.24)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: const Color(0xFFC7D2FE)),
            const SizedBox(width: 7),
            Text(
              '$label: ',
              style: TextStyle(
                fontSize: 12,
                color: Colors.white.withValues(alpha: 0.82),
              ),
            ),
            Text(
              code,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              Icons.copy_rounded,
              size: 14,
              color: Colors.white.withValues(alpha: 0.85),
            ),
          ],
        ),
      ),
    );
  }
}

/// 2. 4 Real DB KPI Cards (1-Tone Academic Indigo)
class InstitutionKpiRow extends StatelessWidget {
  final bool isDark;
  final Map<String, dynamic> summary;
  final VoidCallback onTapPrograms;
  final VoidCallback onTapEvents;
  final VoidCallback onTapPartners;
  final VoidCallback onTapShowcases;

  const InstitutionKpiRow({
    super.key,
    required this.isDark,
    required this.summary,
    required this.onTapPrograms,
    required this.onTapEvents,
    required this.onTapPartners,
    required this.onTapShowcases,
  });

  @override
  Widget build(BuildContext context) {
    final activePrograms =
        (summary['active_programs_count'] as num?)?.toInt() ?? 0;
    final pendingApps =
        (summary['pending_applications_count'] as num?)?.toInt() ?? 0;
    final activeEvents = (summary['active_events_count'] as num?)?.toInt() ??
        (summary['events_count'] as num?)?.toInt() ??
        0;
    final nextEventDays = summary['next_event_countdown_days'];
    final partners = (summary['partners_count'] as num?)?.toInt() ?? 0;
    final docs = (summary['documents_count'] as num?)?.toInt() ?? 0;
    final published =
        (summary['showcases_published_count'] as num?)?.toInt() ?? 0;
    final pending = (summary['showcases_pending_count'] as num?)?.toInt() ?? 0;

    final accent = InstitutionDesignTokens.accentFor(isDark);
    final eventSub = nextEventDays is num
        ? (nextEventDays == 0
            ? 'Agenda terdekat: Hari Ini'
            : 'Agenda terdekat: H-${nextEventDays.toInt()}')
        : (activeEvents > 0
            ? 'Kegiatan akademik aktif'
            : 'Belum ada agenda aktif');

    final items = [
      (
        label: 'Program & Magang',
        value: '$activePrograms',
        sub: pendingApps > 0
            ? '$pendingApps pengajuan menunggu'
            : 'PKL, TEFA & kolaborasi',
        icon: Icons.work_outline_rounded,
        onTap: onTapPrograms,
      ),
      (
        label: 'Kegiatan & Event',
        value: '$activeEvents',
        sub: eventSub,
        icon: Icons.event_outlined,
        onTap: onTapEvents,
      ),
      (
        label: 'Mitra Industri & MoU',
        value: '$partners',
        sub: '$docs dokumen & MoU tersimpan',
        icon: Icons.diversity_3_outlined,
        onTap: onTapPartners,
      ),
      (
        label: 'Karya Peserta',
        value: '${published + pending}',
        sub: '$published tayang · $pending menunggu kurasi',
        icon: Icons.palette_outlined,
        onTap: onTapShowcases,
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
                    BorderRadius.circular(InstitutionDesignTokens.radiusCard),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: InstitutionDesignTokens.cardDecoration(isDark),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.label,
                              style: InstitutionDesignTokens.bodyStyle(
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
                        style: InstitutionDesignTokens.headingStyle(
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
                        style: InstitutionDesignTokens.bodyStyle(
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

/// 3. Academic & Partnership Hub: 3 Tabs (Program & Magang, Kurasi Karya, Agenda Kegiatan)
class InstitutionAcademicHubCard extends StatefulWidget {
  final bool isDark;
  final List<Map<String, dynamic>> programsList;
  final List<Map<String, dynamic>> showcasesQueue;
  final List<Map<String, dynamic>> eventsAgenda;
  final VoidCallback onOpenPrograms;
  final VoidCallback onOpenShowcases;
  final VoidCallback onOpenEvents;

  const InstitutionAcademicHubCard({
    super.key,
    required this.isDark,
    required this.programsList,
    required this.showcasesQueue,
    required this.eventsAgenda,
    required this.onOpenPrograms,
    required this.onOpenShowcases,
    required this.onOpenEvents,
  });

  @override
  State<InstitutionAcademicHubCard> createState() =>
      _InstitutionAcademicHubCardState();
}

class _InstitutionAcademicHubCardState extends State<InstitutionAcademicHubCard> {
  int _activeTab = 0;

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final accent = InstitutionDesignTokens.accentFor(isDark);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: InstitutionDesignTokens.cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _tabChip(
                    index: 0,
                    label: 'Program & Magang (${widget.programsList.length})',
                    icon: Icons.work_outline_rounded,
                  ),
                  _tabChip(
                    index: 1,
                    label: 'Kurasi Karya (${widget.showcasesQueue.length})',
                    icon: Icons.palette_outlined,
                  ),
                  _tabChip(
                    index: 2,
                    label: 'Agenda Kegiatan (${widget.eventsAgenda.length})',
                    icon: Icons.event_outlined,
                  ),
                ],
              ),
              TextButton.icon(
                onPressed: _activeTab == 0
                    ? widget.onOpenPrograms
                    : (_activeTab == 1
                        ? widget.onOpenShowcases
                        : widget.onOpenEvents),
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
            _buildProgramsTab(isDark)
          else if (_activeTab == 1)
            _buildShowcasesTab(isDark)
          else
            _buildEventsTab(isDark),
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
    final accent = InstitutionDesignTokens.accentFor(isDark);
    return InkWell(
      onTap: () => setState(() => _activeTab = index),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? accent : InstitutionDesignTokens.innerBg(isDark),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color:
                selected ? accent : InstitutionDesignTokens.cardBorder(isDark),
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
                  : InstitutionDesignTokens.mutedColor(isDark),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected
                    ? Colors.white
                    : InstitutionDesignTokens.headingColor(isDark),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProgramsTab(bool isDark) {
    final accent = InstitutionDesignTokens.accentFor(isDark);
    if (widget.programsList.isEmpty) {
      return _emptyState(
        icon: Icons.work_outline_rounded,
        title: 'Belum Ada Program Magang atau Kolaborasi Aktif',
        subtitle:
            'Buka program magang PKL, Teaching Factory (TEFA), atau kolaborasi antar-institusi agar mitra & peserta bisa bergabung.',
        ctaLabel: 'Buka Program & Magang',
        onTap: widget.onOpenPrograms,
        isDark: isDark,
      );
    }

    return Column(
      children: widget.programsList.map((prog) {
        final title = (prog['title'] ?? 'Program Institusi').toString();
        final unit = (prog['partner_or_unit'] ?? 'Program Institusi').toString();
        final status = (prog['status'] ?? 'open').toString();
        final pendingApps = (prog['pending_applicants'] as num?)?.toInt() ?? 0;

        return InkWell(
          onTap: widget.onOpenPrograms,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: InstitutionDesignTokens.innerBg(isDark),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: InstitutionDesignTokens.cardBorder(isDark),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(Icons.work_outline_rounded, size: 17, color: accent),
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
                        style: InstitutionDesignTokens.headingStyle(
                          isDark,
                          size: 13.5,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '$unit • Status: ${status.toUpperCase()}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: InstitutionDesignTokens.bodyStyle(
                          isDark,
                          size: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                if (pendingApps > 0)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: InstitutionDesignTokens.statusWarning
                          .withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '$pendingApps pelamar',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: InstitutionDesignTokens.statusWarning,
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

  Widget _buildShowcasesTab(bool isDark) {
    if (widget.showcasesQueue.isEmpty) {
      return _emptyState(
        icon: Icons.collections_bookmark_outlined,
        title: 'Belum Ada Karya Peserta Terdaftar',
        subtitle:
            'Unggah dan kurasi portofolio terbaik siswa/mahasiswa Anda agar tampil di etalase publik dan dilihat mitra industri.',
        ctaLabel: 'Kelola Karya Peserta',
        onTap: widget.onOpenShowcases,
        isDark: isDark,
      );
    }

    return Column(
      children: widget.showcasesQueue.map((item) {
        final title = (item['title'] ?? 'Karya Peserta').toString();
        final student = (item['student_name'] ?? 'Peserta Didik').toString();
        final major = (item['major'] ?? 'Karya Kreatif').toString();
        final isPublished = item['is_published'] == true;
        final statusLabel =
            (item['status_label'] ?? (isPublished ? 'Tayang Publik' : 'Menunggu Kurasi'))
                .toString();
        final badgeColor = isPublished
            ? InstitutionDesignTokens.statusSuccess
            : InstitutionDesignTokens.statusWarning;

        return InkWell(
          onTap: widget.onOpenShowcases,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: InstitutionDesignTokens.innerBg(isDark),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: InstitutionDesignTokens.cardBorder(isDark),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: InstitutionDesignTokens.headingStyle(
                          isDark,
                          size: 13.5,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '$student • $major',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: InstitutionDesignTokens.bodyStyle(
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
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    statusLabel,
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
    );
  }

  Widget _buildEventsTab(bool isDark) {
    final accent = InstitutionDesignTokens.accentFor(isDark);
    if (widget.eventsAgenda.isEmpty) {
      return _emptyState(
        icon: Icons.event_outlined,
        title: 'Belum Ada Agenda Kegiatan Akademik',
        subtitle:
            'Tambahkan jadwal pameran karya, uji kompetensi, workshop industri, atau seminar kampus agar terpantau di sini.',
        ctaLabel: 'Kelola Kegiatan & Event',
        onTap: widget.onOpenEvents,
        isDark: isDark,
      );
    }

    return Column(
      children: widget.eventsAgenda.map((ev) {
        final title = (ev['title'] ?? 'Kegiatan Institusi').toString();
        final loc = (ev['location'] ?? 'Lingkungan Institusi').toString();
        final countdown = (ev['countdown_label'] ?? 'Terjadwal').toString();
        final days = ev['days_remaining'] is num
            ? (ev['days_remaining'] as num).toInt()
            : null;
        final isUrgent = days != null && days >= 0 && days <= 7;
        final badgeColor = isUrgent
            ? InstitutionDesignTokens.statusWarning
            : accent;

        return InkWell(
          onTap: widget.onOpenEvents,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: InstitutionDesignTokens.innerBg(isDark),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: InstitutionDesignTokens.cardBorder(isDark),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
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
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: InstitutionDesignTokens.headingStyle(
                          isDark,
                          size: 13.5,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        loc,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: InstitutionDesignTokens.bodyStyle(
                          isDark,
                          size: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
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
    final accent = InstitutionDesignTokens.accentFor(isDark);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      decoration: BoxDecoration(
        color: InstitutionDesignTokens.innerBg(isDark),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: InstitutionDesignTokens.cardBorder(isDark)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 28, color: InstitutionDesignTokens.mutedColor(isDark)),
          const SizedBox(height: 8),
          Text(
            title,
            style: InstitutionDesignTokens.headingStyle(isDark, size: 13.5),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: InstitutionDesignTokens.bodyStyle(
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

/// 4. Right Panel: Separate Profile Completeness + Academic Profile + MoU & Team RBAC + Permission-Aware Quick Actions + Pro
class InstitutionRightPanel extends StatelessWidget {
  final UserModel user;
  final bool isDark;
  final Map<String, dynamic> summary;
  final Map<String, dynamic> academicProfile;
  final VoidCallback onProfileUpdated;
  final VoidCallback onCompleteProfile;
  final VoidCallback onViewProfile;
  final ValueChanged<String> onTapAction;

  const InstitutionRightPanel({
    super.key,
    required this.user,
    required this.isDark,
    required this.summary,
    required this.academicProfile,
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
        _buildAcademicProfileCard(context),
        const SizedBox(height: 16),
        _buildGovernanceCard(),
        const SizedBox(height: 16),
        _buildQuickActionsCard(),
        const SizedBox(height: 16),
        _buildProCard(),
      ],
    );
  }

  /// Dedicated top card for Institution profile & completeness progress bar.
  Widget _buildProfileCompletenessCard() {
    final pct = ProfileCompleteness.calculate(user).percentage;
    final accent = InstitutionDesignTokens.accentFor(isDark);
    final isComplete = pct >= 100;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: InstitutionDesignTokens.cardDecoration(isDark),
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
                    ? Icon(Icons.school_rounded, size: 20, color: accent)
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
                      style:
                          InstitutionDesignTokens.headingStyle(isDark, size: 14),
                    ),
                    Text(
                      'Institusi Pendidikan',
                      style: InstitutionDesignTokens.bodyStyle(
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
                style: InstitutionDesignTokens.bodyStyle(
                  isDark,
                  size: 12,
                  weight: FontWeight.w600,
                ),
              ),
              Text(
                '$pct%',
                style: InstitutionDesignTokens.headingStyle(
                  isDark,
                  size: 12.5,
                  weight: FontWeight.w800,
                ).copyWith(
                  color: isComplete
                      ? InstitutionDesignTokens.statusSuccess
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
              backgroundColor: InstitutionDesignTokens.cardBorder(isDark),
              valueColor: AlwaysStoppedAnimation<Color>(
                isComplete ? InstitutionDesignTokens.statusSuccess : accent,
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

  Widget _buildAcademicProfileCard(BuildContext context) {
    final accent = InstitutionDesignTokens.accentFor(isDark);
    final level = (academicProfile['institution_level'] ?? '').toString();
    final majors = ((academicProfile['institution_majors'] as List?) ?? const [])
        .map((e) => e.toString())
        .where((e) => e.isNotEmpty)
        .toList();
    final focus =
        ((academicProfile['institution_partnership_focus'] as List?) ?? const [])
            .map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toList();
    final region = (academicProfile['institution_region'] ?? '').toString();
    final canEdit =
        academicProfile['can_edit'] == true || user.isInstitutionAdmin;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: InstitutionDesignTokens.cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.account_balance_outlined, size: 17, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Profil Akademik & Jurusan',
                  style: InstitutionDesignTokens.headingStyle(isDark, size: 14),
                ),
              ),
              if (canEdit)
                TextButton(
                  onPressed: () => _openEditDialog(
                    context,
                    level,
                    majors,
                    focus,
                    region,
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
            'Jenjang Institusi',
            level.isNotEmpty ? [level] : const [],
            'Belum diatur (misal: SMK / Vokasi, Universitas / Politeknik)',
          ),
          const SizedBox(height: 10),
          _chipGroup(
            'Jurusan / Program Keahlian',
            majors,
            'Belum diatur (misal: DKV, Broadcasting, Multimedia, RPL)',
          ),
          const SizedBox(height: 10),
          _chipGroup(
            'Fokus Kemitraan',
            focus,
            'Belum diatur (misal: Magang PKL, Teaching Factory, Kolaborasi)',
          ),
          const SizedBox(height: 10),
          _chipGroup(
            'Wilayah / Kota',
            region.isNotEmpty ? [region] : const [],
            'Belum diisi (misal: Kota Bekasi, Jawa Barat)',
          ),
        ],
      ),
    );
  }

  Widget _chipGroup(String label, List<String> values, String emptyHint) {
    final accent = InstitutionDesignTokens.accentFor(isDark);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: InstitutionDesignTokens.bodyStyle(
            isDark,
            size: 11.5,
            weight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        if (values.isEmpty)
          Text(
            emptyHint,
            style: InstitutionDesignTokens.bodyStyle(isDark, size: 11.5),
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

  Widget _buildGovernanceCard() {
    final accent = InstitutionDesignTokens.accentFor(isDark);
    final docsCount = (summary['documents_count'] as num?)?.toInt() ?? 0;
    final teamCount = (summary['team_members_count'] as num?)?.toInt() ?? 0;
    final canDocs = user.hasInstitutionPermission('dokumen_institusi');
    final isAdmin = user.isInstitutionAdmin;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: InstitutionDesignTokens.cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.verified_user_outlined, size: 17, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Dokumen MoU & Tim Pengelola',
                  style: InstitutionDesignTokens.headingStyle(isDark, size: 14),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: canDocs ? () => onTapAction('Dokumen & MoU') : null,
            borderRadius: BorderRadius.circular(9),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: InstitutionDesignTokens.innerBg(isDark),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Row(
                children: [
                  Icon(Icons.folder_outlined, size: 16, color: accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Dokumen & MoU Aktif',
                      style: InstitutionDesignTokens.bodyStyle(
                        isDark,
                        size: 12,
                      ),
                    ),
                  ),
                  Text(
                    '$docsCount berkas',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: accent,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: isAdmin ? () => onTapAction('Tim & Hak Akses') : null,
            borderRadius: BorderRadius.circular(9),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: InstitutionDesignTokens.innerBg(isDark),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Row(
                children: [
                  Icon(Icons.admin_panel_settings_outlined,
                      size: 16, color: accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Anggota Tim & Pembimbing',
                      style: InstitutionDesignTokens.bodyStyle(
                        isDark,
                        size: 12,
                      ),
                    ),
                  ),
                  Text(
                    '$teamCount staf',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: accent,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionsCard() {
    final accent = InstitutionDesignTokens.accentFor(isDark);
    final actions = <({IconData icon, String label})>[
      if (user.hasInstitutionPermission('program_magang'))
        (icon: Icons.work_outline_rounded, label: 'Program & Magang'),
      if (user.hasInstitutionPermission('karya_siswa'))
        (icon: Icons.palette_outlined, label: 'Karya Peserta'),
      if (user.hasInstitutionPermission('mitra_industri'))
        (icon: Icons.diversity_3_outlined, label: 'Mitra & Kolaborasi'),
      (icon: Icons.account_balance_wallet_outlined, label: 'Dompet & Pembayaran'),
    ];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: InstitutionDesignTokens.cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Aksi Cepat Institusi',
            style: InstitutionDesignTokens.headingStyle(isDark, size: 14),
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
                    color: InstitutionDesignTokens.innerBg(isDark),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: InstitutionDesignTokens.cardBorder(isDark),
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
                          style: InstitutionDesignTokens.headingStyle(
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
            InstitutionDesignTokens.primaryDeep,
            InstitutionDesignTokens.primaryAccent,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius:
            BorderRadius.circular(InstitutionDesignTokens.radiusCard),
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
                'Upgrade Portal Institusi Pro',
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
            'Perluas kuota penyimpanan portofolio peserta hingga 20 GB & akses rekomendasi mitra industri prioritas.',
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
                foregroundColor: InstitutionDesignTokens.primaryDeep,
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
    String currentLevel,
    List<String> currentMajors,
    List<String> currentFocus,
    String currentRegion,
  ) async {
    final majorsCtrl = TextEditingController(text: currentMajors.join(', '));
    final regionCtrl = TextEditingController(text: currentRegion);
    var selectedLevel = currentLevel;
    final selectedFocus = {...currentFocus};

    const levelOptions = [
      'SMK / Vokasi',
      'SMA / MA',
      'Universitas / Politeknik',
      'Lembaga Kursus / Sanggar',
      'Sekolah Menengah & Umum',
    ];
    const focusOptions = [
      'Magang / PKL Industri',
      'Teaching Factory (TEFA)',
      'Kolaborasi Antar-Institusi',
      'Pameran & Kurasi Karya',
      'Uji Kompetensi & Sertifikasi',
      'Workshop & Guru Tamu',
    ];

    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text(
            'Edit Profil Akademik & Program Keahlian',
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
                    'Jenjang Institusi',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: levelOptions.map((lvl) {
                      final active = selectedLevel == lvl;
                      return ChoiceChip(
                        label: Text(lvl, style: const TextStyle(fontSize: 11.5)),
                        selected: active,
                        onSelected: (v) {
                          setModalState(() {
                            selectedLevel = v ? lvl : '';
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Jurusan / Program Keahlian Unggulan (pisahkan dengan koma)',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: majorsCtrl,
                    decoration: const InputDecoration(
                      hintText: 'DKV, Broadcasting & Film, Multimedia, RPL',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Fokus Kemitraan',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: focusOptions.map((f) {
                      final active = selectedFocus.contains(f);
                      return FilterChip(
                        label: Text(f, style: const TextStyle(fontSize: 11.5)),
                        selected: active,
                        onSelected: (v) {
                          setModalState(() {
                            if (v) {
                              selectedFocus.add(f);
                            } else {
                              selectedFocus.remove(f);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Wilayah / Kota Institusi',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: regionCtrl,
                    decoration: const InputDecoration(
                      hintText: 'Kota Bekasi, Jawa Barat',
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
                      final majorsList = majorsCtrl.text
                          .split(',')
                          .map((e) => e.trim())
                          .where((e) => e.isNotEmpty)
                          .toList();

                      final res =
                          await InstitutionAcademicService.updateAcademicProfile(
                        level: selectedLevel.isNotEmpty ? selectedLevel : null,
                        majors: majorsList,
                        partnershipFocus: selectedFocus.toList(),
                        region: regionCtrl.text.trim(),
                      );

                      if (!dialogCtx.mounted) return;
                      Navigator.pop(dialogCtx);

                      if (res['status'] == true) {
                        onProfileUpdated();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Profil akademik institusi tersimpan ke database.',
                              ),
                            ),
                          );
                        }
                      } else if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              (res['message'] ??
                                      'Gagal menyimpan profil akademik institusi.')
                                  .toString(),
                            ),
                          ),
                        );
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: InstitutionDesignTokens.primaryAccent,
                foregroundColor: Colors.white,
              ),
              child: Text(saving ? 'Menyimpan...' : 'Simpan'),
            ),
          ],
        ),
      ),
    );
    majorsCtrl.dispose();
    regionCtrl.dispose();
  }
}
