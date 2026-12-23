import 'package:go_router/go_router.dart';
import 'package:mgt_life_spark/features/lobby/own_view_lobby_screen.dart';
import 'package:mgt_life_spark/shared/utils/app_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mgt_life_spark/features/game_lobby/game_lobby_screen.dart';
import 'package:mgt_life_spark/shared/theme/app_theme.dart';

import '../support/test_l10n.dart';
import '../support/test_profile_repository.dart';
import '../support/test_settings_repository.dart';
import 'package:mgt_life_spark/core/models/player_profile.dart';
import 'package:mgt_life_spark/core/persistence/providers.dart';

void main() {
  testWidgets('game lobby hub shows One View and Own View', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          profileRepositoryProvider.overrideWithValue(
            TestProfileRepository(
              profile: PlayerProfile(username: 'Host', playerId: 'p1'),
            ),
          ),
          settingsRepositoryProvider.overrideWithValue(
            TestSettingsRepository(),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          localizationsDelegates: testLocalizationDelegates,
          supportedLocales: testSupportedLocales,
          home: const GameLobbyScreen(),
        ),
      ),
    );

    expect(find.text('One View'), findsOneWidget);
    expect(find.text('Own View'), findsOneWidget);
    expect(find.text('Everyone shares this phone'), findsOneWidget);
    expect(find.text('Each player uses their own phone'), findsOneWidget);
  });

  for (final dark in [false, true]) {
    testWidgets('illustrated lobby fits portrait and landscape, dark=$dark', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final size in [
        const Size(360, 780),
        const Size(780, 360),
        const Size(320, 568),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: dark ? AppTheme.dark() : AppTheme.light(),
              localizationsDelegates: testLocalizationDelegates,
              supportedLocales: testSupportedLocales,
              builder:
                  (context, child) => MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      textScaler: TextScaler.linear(
                        size.width == 320 ? 1.6 : 1,
                      ),
                    ),
                    child: child!,
                  ),
              home: const GameLobbyScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (final label in ['Offline', 'Watch compatible', 'Host', 'Join']) {
          final badge = find.text(label);
          expect(badge, findsOneWidget);
          if (size.width == 360) expect(badge.hitTestable(), findsOneWidget);
          await tester.ensureVisible(badge);
          await tester.pumpAndSettle();
          expect(badge.hitTestable(), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets('Own View cards open their existing host and join routes', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 780);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, __) => const OwnViewLobbyScreen()),
        for (final path in [AppRoutes.lobbyHost, AppRoutes.lobbyJoin])
          GoRoute(path: path, builder: (_, __) => Scaffold(body: Text(path))),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        theme: AppTheme.light(),
        localizationsDelegates: testLocalizationDelegates,
        supportedLocales: testSupportedLocales,
      ),
    );
    await tester.pumpAndSettle();
    for (final item in [
      ('Host Game', AppRoutes.lobbyHost),
      ('Join Game', AppRoutes.lobbyJoin),
    ]) {
      expect(find.text('Offline'), findsNothing);
      await tester.tap(find.text(item.$1));
      await tester.pumpAndSettle();
      expect(find.text(item.$2), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
    }
  });
}
