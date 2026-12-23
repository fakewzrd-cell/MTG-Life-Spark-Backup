import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mgt_life_spark/core/models/match_record.dart';
import 'package:mgt_life_spark/core/persistence/providers.dart';
import 'package:mgt_life_spark/features/feedback/feedback_screen.dart';
import 'package:mgt_life_spark/features/profile/deck_stats_view.dart';
import 'package:mgt_life_spark/features/profile/profile_carousel_sections.dart';
import 'package:mgt_life_spark/features/profile/ranks_info_sheet.dart';
import 'package:mgt_life_spark/ui/theme/app_color_tokens.dart';
import 'package:mgt_life_spark/ui/theme/app_theme.dart';
import 'support/test_l10n.dart';
import 'support/test_profile_repository.dart';
import 'support/test_deck_repository.dart';

Future<void> phone(WidgetTester tester, Widget home) async {
  tester.view.physicalSize = const Size(360, 780);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        profileRepositoryProvider.overrideWithValue(TestProfileRepository()),
        deckRepositoryProvider.overrideWithValue(TestDeckRepository()),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: testLocalizationDelegates,
        supportedLocales: testSupportedLocales,
        home: home,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'feedback keeps the draft, focus and send action above keyboard',
    (tester) async {
      await phone(tester, const FeedbackScreen());
      await tester.enterText(find.byType(TextField), 'Draft');
      tester.view.viewInsets = const FakeViewPadding(bottom: 340);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(find.text('Draft'), findsOneWidget);
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasFocus,
        isTrue,
      );
      expect(
        tester.getBottomLeft(find.text('Send Feedback')).dy,
        lessThan(440),
      );
    },
  );
  testWidgets('switching a pinned deck starts the new page below the tabs', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    var stats = false;
    await phone(
      tester,
      Scaffold(
        body: StatefulBuilder(
          builder:
              (context, refresh) => CustomScrollView(
                controller: scroll,
                slivers: [
                  const SliverToBoxAdapter(child: SizedBox(height: 240)),
                  DeckPageHeader(
                    showStats: stats,
                    onChanged: (v) => refresh(() => stats = v),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 1800)),
                ],
              ),
        ),
      ),
    );
    scroll.jumpTo(700);
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.text('Stats')).dy, lessThan(60));
    await tester.tap(find.text('Stats'));
    await tester.pumpAndSettle();
    expect(stats, isTrue);
    expect(scroll.offset, 240);
  });
  testWidgets('multiple hosted games fit with date and scroll indicator', (
    tester,
  ) async {
    await phone(
      tester,
      Scaffold(
        body: ListView(
          children: [
            Builder(
              builder:
                  (context) => ProfileRecentGamesModule(
                    colors: AppColorTokens.of(context),
                    matches: [
                      for (var i = 0; i < 3; i++)
                        MatchRecord(
                          matchId: 'game$i',
                          date: DateTime(2026, 12, 22, 15, 45),
                          commanderName: '',
                          opponentNames: const [],
                          result: 'hosted',
                          eliminationReason: '',
                          format: 'Commander',
                          durationMinutes: 20,
                          startingLifeTotal: 40,
                          playerCount: 4,
                        ),
                    ],
                  ),
            ),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.textContaining('15:45'), findsWidgets);
    expect(find.text('Hosted'), findsWidgets);
    await tester.tap(find.text('Show more').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(
      find.ancestor(
        of: find.byType(ProfileCarouselCard).first,
        matching: find.byType(Transform),
      ),
      findsWidgets,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
  testWidgets('ranks fit a short screen and scroll through the last tier', (
    tester,
  ) async {
    await phone(
      tester,
      Scaffold(
        body: Builder(
          builder:
              (context) => TextButton(
                onPressed: () => showRanksInfoSheet(context, currentLevel: 100),
                child: const Text('Ranks'),
              ),
        ),
      ),
    );
    tester.view.physicalSize = const Size(640, 320);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ranks'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.textContaining('· you'));
    await tester.pumpAndSettle();
    expect(find.textContaining('· you').hitTestable(), findsOneWidget);
  });
  testWidgets('player stats carousel can hide the scroll indicator', (
    tester,
  ) async {
    await phone(
      tester,
      const Scaffold(
        body: ProfileFocusCarousel(
          height: 180,
          showIndicator: false,
          children: [
            SizedBox(width: 220, child: Text('One')),
            SizedBox(width: 220, child: Text('Two')),
          ],
        ),
      ),
    );
    expect(find.text('One'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is SizedBox && widget.width == 64 && widget.height == 4,
      ),
      findsNothing,
    );
  });
}
