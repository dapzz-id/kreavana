import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kreavana/models/user_model.dart';
import 'package:kreavana/services/app_router.dart';
import 'package:kreavana/services/auth_session_state.dart';
import 'package:kreavana/services/multi_account_service.dart';
import 'package:kreavana/services/user_store.dart';
import 'package:kreavana/widgets/sidebar_profile_menu.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_secure_storage.dart';

UserModel _makeUser({
  required String id,
  required String name,
  required String username,
  required String role,
  String? subRole,
  String tier = 'pro',
}) {
  return UserModel(
    id: id,
    name: name,
    username: username,
    email: '$username@kreavana.id',
    role: role,
    subRole: subRole,
    subscriptionTier: tier,
  );
}

void main() {
  late FakeSecureStorage fakeStorage;
  late List<({String access, String? refresh})> revokedTokens;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    fakeStorage = FakeSecureStorage();
    revokedTokens = [];
    currentUserNotifier.value = null;
    authSignedOutNotifier.value = false;

    MultiAccountService.instance.configureForTesting(
      secureStorage: fakeStorage,
      remoteLogout: (access, refresh) async {
        revokedTokens.add((access: access, refresh: refresh));
      },
      remoteProfileVerify: () async {
        final activeToken = await fakeStorage.getToken();
        if (activeToken == 'token_u1') {
          return (
            valid: true,
            isAuthFailure: false,
            userData: _makeUser(
              id: 'u1',
              name: 'Kreavana Demo Event Organizer',
              username: 'event_organizer_demo',
              role: 'creator',
              subRole: 'event_organizer',
            ).toJson(),
            message: null,
          );
        }
        if (activeToken == 'token_u2') {
          return (
            valid: true,
            isAuthFailure: false,
            userData: _makeUser(
              id: 'u2',
              name: 'SMK Kreatif Nusantara',
              username: 'smk_kreatif',
              role: 'user',
              subRole: 'institution',
              tier: 'super',
            ).toJson(),
            message: null,
          );
        }
        return (
          valid: false,
          isAuthFailure: true,
          userData: null,
          message: 'Sesi telah berakhir.',
        );
      },
      skipBackgroundServices: true,
    );
  });

  group('MultiAccountService (max 2 accounts)', () {
    test('enforces max 2 accounts and rejects a 3rd distinct account', () async {
      final u1 = _makeUser(
        id: 'u1',
        name: 'Akun Satu',
        username: 'akun_satu',
        role: 'creator',
        subRole: 'event_organizer',
      );
      final u2 = _makeUser(
        id: 'u2',
        name: 'Akun Dua',
        username: 'akun_dua',
        role: 'user',
        subRole: 'institution',
      );
      final u3 = _makeUser(
        id: 'u3',
        name: 'Akun Tiga',
        username: 'akun_tiga',
        role: 'user',
      );

      final r1 = await MultiAccountService.instance.saveAuthenticatedAccount(
        user: u1,
        rawUserData: u1.toJson(),
        accessToken: 'token_u1',
        refreshToken: 'refresh_u1',
      );
      expect(r1.success, true);
      expect(MultiAccountService.instance.accountCount, 1);
      expect(MultiAccountService.instance.canAddAccount, true);

      final r2 = await MultiAccountService.instance.saveAuthenticatedAccount(
        user: u2,
        rawUserData: u2.toJson(),
        accessToken: 'token_u2',
        refreshToken: 'refresh_u2',
      );
      expect(r2.success, true);
      expect(MultiAccountService.instance.accountCount, 2);
      expect(MultiAccountService.instance.isFull, true);
      expect(MultiAccountService.instance.canAddAccount, false);

      // 3rd distinct account MUST be rejected
      final r3 = await MultiAccountService.instance.saveAuthenticatedAccount(
        user: u3,
        rawUserData: u3.toJson(),
        accessToken: 'token_u3',
        refreshToken: 'refresh_u3',
      );
      expect(r3.success, false);
      expect(r3.message, contains('Maksimal 2 akun'));
      expect(MultiAccountService.instance.accountCount, 2);
      expect(MultiAccountService.instance.activeUserId, 'u2');
      expect(await fakeStorage.getToken(), 'token_u2');
    });

    test('switches between 2 accounts and isolates active tokens', () async {
      final u1 = _makeUser(
        id: 'u1',
        name: 'Kreavana Demo Event Organizer',
        username: 'event_organizer_demo',
        role: 'creator',
        subRole: 'event_organizer',
      );
      final u2 = _makeUser(
        id: 'u2',
        name: 'SMK Kreatif Nusantara',
        username: 'smk_kreatif',
        role: 'user',
        subRole: 'institution',
      );

      await MultiAccountService.instance.saveAuthenticatedAccount(
        user: u1,
        rawUserData: u1.toJson(),
        accessToken: 'token_u1',
        refreshToken: 'refresh_u1',
      );
      await MultiAccountService.instance.saveAuthenticatedAccount(
        user: u2,
        rawUserData: u2.toJson(),
        accessToken: 'token_u2',
        refreshToken: 'refresh_u2',
      );
      currentUserNotifier.value = u2;

      final switchRes = await MultiAccountService.instance.switchAccount('u1');
      expect(switchRes.success, true);
      expect(switchRes.user?.id, 'u1');
      expect(MultiAccountService.instance.activeUserId, 'u1');
      expect(currentUserNotifier.value?.id, 'u1');
      expect(await fakeStorage.getToken(), 'token_u1');
      expect(await fakeStorage.getRefreshToken(), 'refresh_u1');
    });

    test('logging out active account auto-switches to remaining account and frees slot', () async {
      final u1 = _makeUser(
        id: 'u1',
        name: 'Kreavana Demo Event Organizer',
        username: 'event_organizer_demo',
        role: 'creator',
        subRole: 'event_organizer',
      );
      final u2 = _makeUser(
        id: 'u2',
        name: 'SMK Kreatif Nusantara',
        username: 'smk_kreatif',
        role: 'user',
        subRole: 'institution',
      );

      await MultiAccountService.instance.saveAuthenticatedAccount(
        user: u1,
        rawUserData: u1.toJson(),
        accessToken: 'token_u1',
        refreshToken: 'refresh_u1',
      );
      await MultiAccountService.instance.saveAuthenticatedAccount(
        user: u2,
        rawUserData: u2.toJson(),
        accessToken: 'token_u2',
        refreshToken: 'refresh_u2',
      );
      currentUserNotifier.value = u2;

      final logoutRes = await MultiAccountService.instance.logoutAccount('u2');
      expect(logoutRes.switchedToAnotherAccount, true);
      expect(logoutRes.loggedOutCompletely, false);
      expect(logoutRes.activeUser?.id, 'u1');
      expect(MultiAccountService.instance.accountCount, 1);
      expect(MultiAccountService.instance.canAddAccount, true);
      expect(revokedTokens.length, 1);
      expect(revokedTokens.first.access, 'token_u2');
      expect(await fakeStorage.getToken(), 'token_u1');

      // Logging out the last remaining account clears everything
      final finalLogout = await MultiAccountService.instance.logoutAccount('u1');
      expect(finalLogout.loggedOutCompletely, true);
      expect(finalLogout.activeUser, isNull);
      expect(MultiAccountService.instance.accountCount, 0);
      expect(currentUserNotifier.value, isNull);
      expect(authSignedOutNotifier.value, true);
      expect(await fakeStorage.getToken(), isNull);
    });

    test('switching to an expired account removes dead slot and rolls back to active account', () async {
      final u1 = _makeUser(
        id: 'u1',
        name: 'Akun Valid',
        username: 'akun_valid',
        role: 'creator',
        subRole: 'event_organizer',
      );
      final expiredUser = _makeUser(
        id: 'u_expired',
        name: 'Akun Expired',
        username: 'akun_expired',
        role: 'user',
      );

      await MultiAccountService.instance.saveAuthenticatedAccount(
        user: expiredUser,
        rawUserData: expiredUser.toJson(),
        accessToken: 'token_expired',
        refreshToken: 'refresh_expired',
      );
      await MultiAccountService.instance.saveAuthenticatedAccount(
        user: u1,
        rawUserData: u1.toJson(),
        accessToken: 'token_u1',
        refreshToken: 'refresh_u1',
      );
      currentUserNotifier.value = u1;

      final res = await MultiAccountService.instance.switchAccount('u_expired');
      expect(res.success, false);
      expect(res.removedInvalidAccount, true);
      expect(MultiAccountService.instance.accountCount, 1);
      expect(MultiAccountService.instance.activeUserId, 'u1');
      expect(currentUserNotifier.value?.id, 'u1');
      expect(await fakeStorage.getToken(), 'token_u1');
    });

    test('isolated token rotation during switch updates only target account vault and translates Unauthorized', () async {
      final u1 = _makeUser(
        id: 'u1',
        name: 'Akun EO',
        username: 'eo_demo',
        role: 'creator',
        subRole: 'event_organizer',
      );
      final u2 = _makeUser(
        id: 'u2',
        name: 'Akun Fotografer',
        username: 'foto_demo',
        role: 'creator',
        subRole: 'photographer',
      );
      final uDead = _makeUser(
        id: 'u_dead',
        name: 'Akun Mati',
        username: 'dead_demo',
        role: 'user',
      );

      MultiAccountService.instance.configureForTesting(
        secureStorage: fakeStorage,
        isolatedSessionVerify: (accessToken, refreshToken) async {
          if (accessToken == 'expired_access_u1' && refreshToken == 'refresh_u1') {
            return (
              valid: true,
              isAuthFailure: false,
              userData: u1.toJson(),
              accessToken: 'rotated_access_u1',
              refreshToken: 'rotated_refresh_u1',
              message: null,
            );
          }
          if (accessToken == 'token_u2') {
            return (
              valid: true,
              isAuthFailure: false,
              userData: u2.toJson(),
              accessToken: 'token_u2',
              refreshToken: 'refresh_u2',
              message: null,
            );
          }
          return (
            valid: false,
            isAuthFailure: true,
            userData: null,
            accessToken: null,
            refreshToken: null,
            message: 'Unauthorized',
          );
        },
        skipBackgroundServices: true,
      );

      await MultiAccountService.instance.saveAuthenticatedAccount(
        user: u1,
        rawUserData: u1.toJson(),
        accessToken: 'expired_access_u1',
        refreshToken: 'refresh_u1',
      );
      await MultiAccountService.instance.saveAuthenticatedAccount(
        user: u2,
        rawUserData: u2.toJson(),
        accessToken: 'token_u2',
        refreshToken: 'refresh_u2',
      );
      currentUserNotifier.value = u2;

      // Switch u2 -> u1 (triggers isolated refresh rotation)
      final toU1 = await MultiAccountService.instance.switchAccount('u1');
      expect(toU1.success, true);
      expect(MultiAccountService.instance.activeUserId, 'u1');
      expect(await fakeStorage.getToken(), 'rotated_access_u1');
      expect(await fakeStorage.getRefreshToken(), 'rotated_refresh_u1');

      // Switch back u1 -> u2: u2's vault MUST remain completely intact!
      final backToU2 = await MultiAccountService.instance.switchAccount('u2');
      expect(backToU2.success, true);
      expect(MultiAccountService.instance.activeUserId, 'u2');
      expect(await fakeStorage.getToken(), 'token_u2');
      expect(await fakeStorage.getRefreshToken(), 'refresh_u2');

      // Verify raw "Unauthorized" is translated into friendly Indonesian message
      await MultiAccountService.instance.logoutAccount('u1', revokeOnServer: false);
      await MultiAccountService.instance.saveAuthenticatedAccount(
        user: uDead,
        rawUserData: uDead.toJson(),
        accessToken: 'dead_token',
        refreshToken: 'dead_refresh',
        activate: false,
      );
      final deadSwitch = await MultiAccountService.instance.switchAccount('u_dead');
      expect(deadSwitch.success, false);
      expect(deadSwitch.message, contains('Sesi akun ini telah berakhir'));
      expect(await fakeStorage.getToken(), 'token_u2');
    });
  });

  group('SidebarProfileMenu upward popup & max-2 UX', () {
    testWidgets('opens upward above trigger and navigates Profil Saya / Pengaturan', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final eoUser = _makeUser(
        id: 'u1',
        name: 'Kreavana Demo Event Organizer',
        username: 'event_organizer_demo',
        role: 'creator',
        subRole: 'event_organizer',
        tier: 'pro',
      );
      await MultiAccountService.instance.saveAuthenticatedAccount(
        user: eoUser,
        rawUserData: eoUser.toJson(),
        accessToken: 'token_u1',
      );
      currentUserNotifier.value = eoUser;

      String? navigatedRoute;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomLeft,
              child: SizedBox(
                width: 260,
                child: SidebarProfileMenu(
                  user: eoUser,
                  isDark: false,
                  onNavigateRoute: (route) => navigatedRoute = route,
                ),
              ),
            ),
          ),
        ),
      );

      final triggerRect = tester.getRect(find.byType(SidebarProfileMenu));
      await tester.tap(find.text('Kreavana Demo Event Organizer'));
      await tester.pumpAndSettle();

      expect(find.text('AKUN TERHUBUNG'), findsOneWidget);
      expect(find.text('1/2'), findsOneWidget);
      expect(find.text('Tambah Akun'), findsOneWidget);
      expect(find.text('Profil Saya'), findsOneWidget);
      expect(find.text('Kelola Paket Pro'), findsOneWidget);
      expect(find.text('Pengaturan'), findsOneWidget);
      expect(find.text('Keluar Akun'), findsOneWidget);

      // Verify popup menu renders ABOVE the sidebar footer trigger
      final profileItemRect = tester.getRect(find.text('Profil Saya'));
      expect(profileItemRect.bottom, lessThanOrEqualTo(triggerRect.top));

      await tester.tap(find.text('Profil Saya'));
      await tester.pumpAndSettle();
      expect(navigatedRoute, AppRoutes.profil);
    });

    testWidgets('shows max-2 limit modal when 2 accounts logged in and user taps Tambah Akun', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final u1 = _makeUser(
        id: 'u1',
        name: 'Kreavana Demo Event Organizer',
        username: 'event_organizer_demo',
        role: 'creator',
        subRole: 'event_organizer',
      );
      final u2 = _makeUser(
        id: 'u2',
        name: 'SMK Kreatif Nusantara',
        username: 'smk_kreatif',
        role: 'user',
        subRole: 'institution',
        tier: 'super',
      );

      await MultiAccountService.instance.saveAuthenticatedAccount(
        user: u1,
        rawUserData: u1.toJson(),
        accessToken: 'token_u1',
      );
      await MultiAccountService.instance.saveAuthenticatedAccount(
        user: u2,
        rawUserData: u2.toJson(),
        accessToken: 'token_u2',
      );
      currentUserNotifier.value = u2;

      String? navigatedRoute;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomLeft,
              child: SizedBox(
                width: 260,
                child: SidebarProfileMenu(
                  user: u2,
                  isDark: false,
                  onNavigateRoute: (route) => navigatedRoute = route,
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('SMK Kreatif Nusantara'));
      await tester.pumpAndSettle();

      expect(find.text('2/2'), findsOneWidget);
      expect(find.text('Maks. 2'), findsOneWidget);
      expect(find.text('Kelola Paket Super'), findsOneWidget);

      await tester.tap(find.text('Tambah Akun'));
      await tester.pumpAndSettle();

      // Must prompt user to log out one account first (ChatGPT-style)
      expect(find.text('Batas Maksimal 2 Akun'), findsOneWidget);
      expect(find.text('Keluar'), findsNWidgets(2));
      expect(navigatedRoute, isNull);

      // Clicking Keluar on first account logs it out and navigates to addAccount
      await tester.tap(find.text('Keluar').first);
      await tester.pumpAndSettle();

      expect(MultiAccountService.instance.accountCount, 1);
      expect(navigatedRoute, AppRoutes.addAccount);
    });
  });
}
