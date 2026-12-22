import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mgt_life_spark/core/game/scryfall_service.dart';
import 'package:mgt_life_spark/core/one_view/one_view_partners.dart';
import 'package:mgt_life_spark/core/one_view/one_view_state.dart';
import 'package:mgt_life_spark/core/persistence/providers.dart';
import 'package:mgt_life_spark/features/one_view/one_view_identity_sheet.dart';
import 'package:mgt_life_spark/ui/theme/app_theme.dart';

import 'support/test_l10n.dart';
import 'support/test_settings_repository.dart';

class _Search extends ScryfallService {
  final calls = <String>[];
  final slow = Completer<List<ScryfallCard>>();
  final primary = ScryfallCard(
    name: 'Thrasios, Triton Hero',
    colorIdentity: const ['U', 'G'],
    isPartner: true,
    imageUrl: File('assets/images/app_icon.png').absolute.path,
  );
  final partner = ScryfallCard(
    name: 'Tymna the Weaver',
    colorIdentity: const ['W', 'B'],
    isPartner: true,
    imageUrl: File('assets/images/splash_blank.png').absolute.path,
  );

  @override
  Future<List<ScryfallCard>> searchCommanders(String query) async {
    calls.add(query);
    switch (query) {
      case 'slow':
        return slow.future;
      case 'fail':
        throw StateError('offline');
      case 'Thra':
        return [primary];
      case 'bad':
        return [primary, const ScryfallCard(name: 'Atraxa')];
      case 'Tym':
        return [primary, partner, const ScryfallCard(name: 'Atraxa')];
      default:
        return [];
    }
  }

  @override
  Future<ScryfallCard?> fetchCardByName(String name) async {
    calls.add('verify:$name');
    return name == primary.name ? primary : null;
  }
}

void main() {
  test(
    'partner families are distinct and named partners must match both ways',
    () {
      const a = ScryfallCard(
        name: 'A',
        oracleText: 'Partner with B (reminder)',
      );
      const b = ScryfallCard(name: 'B', oracleText: 'Partner with A');
      const other = ScryfallCard(name: 'B', oracleText: 'Partner with C');
      const friend = ScryfallCard(
        name: 'F',
        isPartner: true,
        oracleText: 'Friends forever',
      );
      const partner = ScryfallCard(name: 'P', isPartner: true);
      expect(oneViewCompatiblePartners(a, b), isTrue);
      expect(oneViewCompatiblePartners(a, other), isFalse);
      expect(oneViewCompatiblePartners(friend, partner), isFalse);
      expect(oneViewCompatiblePartners(partner, partner), isFalse);
      expect(
        oneViewCompatiblePartners(
          friend,
          const ScryfallCard(name: 'G', oracleText: 'Friends forever'),
        ),
        isTrue,
      );
      expect(
        oneViewCompatiblePartners(
          const ScryfallCard(name: 'H', oracleText: 'Choose a Background'),
          const ScryfallCard(
            name: 'J',
            typeLine: 'Legendary Enchantment — Background',
          ),
        ),
        isTrue,
      );
      expect(
        oneViewCompatiblePartners(
          const ScryfallCard(
            name: 'D',
            typeLine: 'Legendary Creature — Time Lord Doctor',
          ),
          const ScryfallCard(name: 'K', oracleText: "Doctor's companion"),
        ),
        isTrue,
      );
    },
  );

  late _Search service;
  late ProviderContainer c;
  late OneViewNotifier notifier;
  OneViewSeat seat() => c.read(oneViewProvider).seats[1];
  final field = find.byKey(const ValueKey('one-view-commander-search'));
  final save = find.widgetWithText(FilledButton, 'Save commanders');

  Future<void> open(WidgetTester tester, {bool saved = false}) async {
    service = _Search();
    c = ProviderContainer(
      overrides: [
        settingsRepositoryProvider.overrideWithValue(TestSettingsRepository()),
        scryfallServiceProvider.overrideWithValue(service),
      ],
    );
    addTearDown(c.dispose);
    notifier =
        c.read(oneViewProvider.notifier)
          ..persistEnabled = false
          ..prepareSetup(playerCount: 2)
          ..startTable(fillGuests: true);
    if (saved) {
      notifier.setCommanderIdentity(
        seatIndex: 1,
        commanderName: service.primary.name,
        commanderImageUrl: service.primary.imageUrl,
        colorIdentity: service.primary.colorIdentity,
      );
    }
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          theme: AppTheme.dark(),
          localizationsDelegates: testLocalizationDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            body: Consumer(
              builder:
                  (context, ref, _) => TextButton(
                    onPressed: () => showOneViewIdentitySheet(context, ref, 1),
                    child: const Text('Open'),
                  ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  Future<void> search(WidgetTester tester, String text) async {
    await tester.enterText(field, text);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
  }

  Future<void> choose(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'only selected results save; incompatible and duplicate partners are filtered',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 568);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await open(tester);
      await search(tester, 'Thra');
      expect(tester.widget<FilledButton>(save).onPressed, isNull);
      await choose(tester, find.text(service.primary.name));
      expect(seat().commanderName, isNull);
      await search(tester, 'bad');
      expect(find.textContaining('can’t be paired'), findsOneWidget);
      expect(tester.widget<FilledButton>(save).onPressed, isNull);
      await search(tester, 'Tym');
      expect(find.text('Atraxa'), findsNothing);
      expect(find.text(service.primary.name), findsOneWidget);
      await choose(tester, find.text(service.partner.name));
      await choose(tester, save);
      expect(seat().commanderName, service.primary.name);
      expect(seat().partnerCommanderName, service.partner.name);
      expect(seat().commanderImageUrl, service.primary.imageUrl);
      expect(seat().partnerCommanderImageUrl, service.partner.imageUrl);
      expect(seat().commanderColorIdentity, ['W', 'U', 'B', 'G']);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('offline and stale requests never replace saved choices', (
    tester,
  ) async {
    await open(tester, saved: true);
    expect(service.calls, isEmpty);
    expect(find.text(service.primary.name), findsOneWidget);
    await search(tester, 'slow');
    await tester.enterText(field, 'fail');
    service.slow.complete([service.partner]);
    await tester.pump();
    expect(find.text(service.partner.name), findsNothing);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.textContaining('Unable to search'), findsOneWidget);
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await search(tester, 'nothing');
    expect(find.textContaining('No commanders found'), findsOneWidget);
    await tester.enterText(field, '');
    await choose(tester, save);
    expect(seat().commanderName, service.primary.name);
    expect(seat().commanderImageUrl, service.primary.imageUrl);
    expect(seat().partnerCommanderName, isNull);
    expect(service.calls, ['slow', 'fail', 'nothing']);
  });

  testWidgets(
    'adding a partner to a restored seat verifies the saved primary',
    (tester) async {
      await open(tester, saved: true);
      await choose(tester, find.text('Partner commander (optional)'));
      await search(tester, 'Tym');
      expect(service.calls, ['verify:${service.primary.name}', 'Tym']);
      await choose(tester, find.text(service.partner.name));
      await choose(tester, save);
      expect(seat().partnerCommanderName, service.partner.name);
    },
  );
}
