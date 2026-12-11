import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kreavana/features/dashboard/widgets/eo_dashboard_sections.dart';
import 'package:kreavana/features/dashboard/widgets/eo_design_tokens.dart';
import 'package:kreavana/features/dashboard/widgets/eo_vendor_partner_section.dart';
import 'package:kreavana/models/recommendation_creator_model.dart';
import 'package:kreavana/models/user_model.dart';
import 'package:kreavana/services/dio_client.dart';
import 'package:kreavana/services/recommendation_service.dart';
import 'package:kreavana/services/system_settings_service.dart';
import 'package:kreavana/widgets/creator_sidebar_menus.dart';
import 'package:kreavana/widgets/role_navigation_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_secure_storage.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    DioClient.instance.setStorageForTesting(FakeSecureStorage());
  });

  setUp(() {
    SystemSettingsService.moduleStatuses.value = {
      'direct_message_enabled': true,
      'ai_features_enabled': true,
      'marketplace_enabled': true,
      'collaboration_enabled': true,
      'opportunities_enabled': true,
      'wallet_enabled': true,
    };
  });

  UserModel makeEoUser({String tier = 'pro'}) {
    return UserModel(
      id: 'eo-1',
      name: 'Nusantara Event Production',
      username: 'eo_demo',
      email: 'eo@kreavana.id',
      role: 'creator',
      subRole: 'event_organizer',
      isCreatorApproved: true,
      subscriptionTier: tier,
    );
  }

  test('EO sidebar navigation keeps all required labels and sections', () {
    final eoUser = makeEoUser();

    expect(
      CreatorSidebarMenus.layananSectionTitle(eoUser.subRole),
      'LAYANAN EVENT ORGANIZER',
    );

    final layananLabels = CreatorSidebarMenus.layananItems(eoUser.subRole)
        .map((e) => e.label)
        .toList();
    expect(layananLabels, [
      'Paket Event',
      'Jadwal Event',
      'Vendor Partner',
      'Timeline EO',
    ]);

    final sections = RoleNavigationHelper.getRoleMenuSections(eoUser);
    expect(sections.first.title, 'MENU UTAMA');
    expect(sections[1].title, 'LAYANAN EVENT ORGANIZER');
    expect(sections.last.title, 'MENU LAINNYA');

    final mainLabels = sections.first.items.map((e) => e.label).toList();
    expect(mainLabels, containsAll([
      'Beranda',
      'Kreavana AI',
      'Rekomendasi Peluang',
      'Proyek Saya',
      'Direct Message',
    ]));

    final otherLabels = sections.last.items.map((e) => e.label).toList();
    expect(otherLabels, containsAll([
      'Kolaborasi',
      'Kapasitas & Jadwal',
      'Reputasi',
      'Pembayaran',
      'Pengaturan',
    ]));
  });

  testWidgets('EoSidebarPaketProCard shows Kelola Paket when Pro and Upgrade ke Pro when Basic', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              EoSidebarPaketProCard(user: makeEoUser(tier: 'pro'), isDark: false),
              EoSidebarPaketProCard(user: makeEoUser(tier: 'basic'), isDark: false),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Paket Pro Aktif'), findsOneWidget);
    expect(find.text('Kelola Paket'), findsOneWidget);
    expect(find.text('Upgrade ke Paket Pro'), findsOneWidget);
    expect(find.text('Upgrade ke Pro'), findsOneWidget);
  });

  testWidgets('EoHeroBanner, EoMetricCardsRow, and EoRightSidebarPanel render cleanly at 1440px and 1366px', (
    tester,
  ) async {
    for (final size in const [Size(1440, 900), Size(1366, 768)]) {
      await tester.binding.setSurfaceSize(size);

      final eoUser = makeEoUser(tier: 'pro');
      final metrics = [
        {
          'label': 'Total Event',
          'value': '0',
          'icon': Icons.festival_outlined,
          'trend': '0 proyek terdaftar',
        },
        {
          'label': 'Event Berjalan',
          'value': '0',
          'icon': Icons.play_circle_outline_rounded,
          'statusColor': EoDesignTokens.statusSuccess,
          'trend': 'Persiapan & on-going',
        },
        {
          'label': 'Vendor Partner',
          'value': '0',
          'icon': Icons.handshake_outlined,
          'trend': '0 mitra terhubung',
        },
        {
          'label': 'Anggaran Dikelola',
          'value': 'Rp 0',
          'icon': Icons.account_balance_wallet_outlined,
          'trend': 'Realisasi anggaran aktif',
        },
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            backgroundColor: EoDesignTokens.bgOffWhite,
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        EoHeroBanner(
                          user: eoUser,
                          isDark: false,
                          backgroundImages: const [],
                          onCreateEvent: () {},
                          onFindVendor: () {},
                        ),
                        const SizedBox(height: 16),
                        EoMetricCardsRow(
                          isDark: false,
                          metrics: metrics,
                          onTapMetric: (_) {},
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 20),
                  SizedBox(
                    width: 310,
                    child: EoRightSidebarPanel(
                      user: eoUser,
                      isDark: false,
                      onCompleteProfile: () {},
                      onViewProfile: () {},
                      onTapQuickAction: (_) {},
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('MODE EVENT ORGANIZER'), findsOneWidget);
      expect(find.text('Halo, Nusantara Event Production!'), findsOneWidget);
      expect(find.text('Buat Event Baru'), findsOneWidget);
      expect(find.text('Cari Vendor Mitra'), findsOneWidget);
      expect(find.text('Total Event'), findsOneWidget);
      expect(find.text('Event Berjalan'), findsOneWidget);
      expect(find.text('Vendor Partner'), findsNWidgets(2)); // KPI + Aksi Cepat
      expect(find.text('Anggaran Dikelola'), findsOneWidget);
      expect(find.text('Rp 0'), findsOneWidget);
      expect(find.text('Lengkapi Profil'), findsOneWidget);
      expect(find.text('Tips dari AI'), findsOneWidget);
      expect(find.text('Proteksi Transaksi & Escrow'), findsOneWidget);
      expect(find.text('Paket Event'), findsOneWidget);
      expect(find.text('Jadwal Event'), findsOneWidget);
      expect(find.text('Timeline EO'), findsOneWidget);
      expect(find.text('Tarik Saldo'), findsOneWidget);
      expect(find.text('Grafik Performa'), findsOneWidget);
      expect(find.text('Kelola Paket'), findsOneWidget);
    }
    addTearDown(() => tester.binding.setSurfaceSize(null));
  });

  testWidgets('EoVendorPartnerSection renders 12 categories, AI CTA, PRO badge, and filters DB vendors', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    String? requestedSubRole;
    final eoBasicUser = makeEoUser(tier: 'basic');

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: EoVendorPartnerSection(
              user: eoBasicUser,
              isDark: false,
              initialVendors: const [
                {
                  'id': 'v-1',
                  'name': 'Studio Lensa Nusantara',
                  'category': 'Photographer',
                  'location': 'Jakarta Selatan',
                  'rating': '4.9',
                  'review_count': 24,
                  'starting_price': 'Rp 3.500.000',
                  'is_verified': true,
                },
              ],
              onViewAll: () {},
              onFetchVendors: ({
                String? subRole,
                String? region,
                int page = 1,
                int perPage = 20,
              }) async {
                requestedSubRole = subRole;
                return RecommendationResponse(
                  data: [
                    RecommendationCreatorModel(
                      id: 'v-2',
                      name: 'Grand Stage Corporate EO',
                      username: 'grandstage',
                      subRole: 'event_organizer',
                      category: 'Event Organizer',
                      location: 'Bandung',
                      startingPrice: 'Rp 15.000.000',
                      isVerified: true,
                      reviewCount: 12,
                      rating: 4.8,
                    ),
                  ],
                  hasMore: false,
                  currentPage: 1,
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Vendor Mitra Rekomendasi'), findsOneWidget);
    expect(find.text('Dapatkan Rekomendasi AI'), findsOneWidget);
    expect(find.text('PRO'), findsOneWidget);
    expect(find.text('Studio Lensa Nusantara'), findsOneWidget);
    expect(find.text('Terverifikasi'), findsOneWidget);
    expect(find.text('Lihat Profil'), findsOneWidget);

    for (final cat in const [
      'Semua',
      'Corporate',
      'Photographer',
      'Event Organizer',
      'School / Institusi',
      'Videographer',
      'Wedding Organizer',
      'Editor',
      'MC',
      'Makeup Artist',
      'Singer / Musisi',
      'Komunitas',
    ]) {
      expect(find.text(cat), findsAtLeastNWidgets(1));
    }

    await tester.tap(find.text('Corporate'));
    await tester.pumpAndSettle();

    expect(requestedSubRole, 'corporate');
    expect(find.text('Grand Stage Corporate EO'), findsOneWidget);
  });

  testWidgets('EoEventsAndContractsSection renders truthful empty states when DB lists empty', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: EoEventsAndContractsSection(
              isDark: false,
              projectNeeds: const [],
              incomingProposals: const [],
              runningContracts: const [],
              userContracts: const [],
              onTapNeed: (_) {},
              onTapProposal: (_) {},
              onViewAllProjects: () {},
              onCreateEvent: () {},
              onFindVendor: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Belum Ada Event Terdaftar'), findsOneWidget);
    expect(find.text('Belum Ada Kontrak atau Proposal'), findsOneWidget);
  });
}
