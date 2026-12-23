import 'package:flutter/material.dart';
import 'package:mgt_life_spark/features/profile/profile_setup_screen.dart';
import 'package:mgt_life_spark/shared/widgets/deck_shuffle_overlay.dart';
import 'package:mgt_life_spark/features/profile/card_viewer.dart';
import 'package:mgt_life_spark/features/game/widgets/stack_card_picker_dialog.dart';
import 'package:mgt_life_spark/features/game/widgets/table_tools_sheet.dart';
import 'package:mgt_life_spark/ui/components/frosted_icon_button.dart';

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

Future<void> shortDialog(
  WidgetTester tester,
  void Function(BuildContext) open,
) async {
  await phone(
    tester,
    Scaffold(
      body: Builder(
        builder:
            (context) => TextButton(
              onPressed: () => open(context),
              child: const Text('Open'),
            ),
      ),
    ),
  );
  tester.view.physicalSize = const Size(640, 320);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

void main() {
  testWidgets('setup can scroll to Continue on a short keyboard viewport', (
    tester,
  ) async {
    await phone(tester, const ProfileSetupScreen());
    tester.view.physicalSize = const Size(640, 320);
    tester.view.viewInsets = const FakeViewPadding(bottom: 160);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Continue').hitTestable(), findsOneWidget);
  });
  testWidgets('reduced motion removes the shuffle transition', (tester) async {
    await phone(
      tester,
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: Stack(children: [DeckShuffleOverlay(visible: false)]),
      ),
    );
    final opacity = find.descendant(
      of: find.byType(DeckShuffleOverlay),
      matching: find.byType(AnimatedOpacity),
    );
    expect(tester.widget<AnimatedOpacity>(opacity).duration, Duration.zero);
  });

  testWidgets('landscape table tools keep their final action reachable', (
    tester,
  ) async {
    await shortDialog(tester, showTableToolsSheet);
    await tester.ensureVisible(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(find.byType(FilledButton).hitTestable(), findsOneWidget);
  });
  testWidgets('stack picker keeps focus in a short keyboard viewport', (
    tester,
  ) async {
    await shortDialog(
      tester,
      (context) => showStackCardPickerDialog(context, title: 'Pick a card'),
    );
    tester.view.viewInsets = const FakeViewPadding(bottom: 145);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(TextField).hitTestable(), findsOneWidget);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isTrue,
    );
  });
  testWidgets('landscape card viewer can reach action below a long note', (
    tester,
  ) async {
    bool used = false;
    await shortDialog(
      tester,
      (context) => showAlbumCardViewer(
        context,
        name: 'Sample',
        note: 'A long card description. ' * 18,
        actionLabel: 'Use card',
        onAction: () => used = true,
      ),
    );
    await tester.ensureVisible(find.text('Use card'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use card'));
    await tester.pumpAndSettle();
    expect(used, isTrue);
  });
  testWidgets('deck toolbar preserves the 40 dp circle within a 48 dp target', (
    tester,
  ) async {
    await phone(
      tester,
      Scaffold(
        body: Center(
          child: FrostedIconButton(icon: Icons.more_horiz, onPressed: () {}),
        ),
      ),
    );
    expect(
      tester.getSize(find.byType(FrostedIconButton)),
      const Size.square(48),
    );
    expect(tester.getSize(find.byType(ClipOval)), const Size.square(40));
  });
  testWidgets('deck toolbar and tabs remain separate after scrolling', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await phone(
      tester,
      Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(title: const Text('Deck')),
        body: Builder(
          builder: (context) {
            final toolbar = MediaQuery.paddingOf(context).top;
            return CustomScrollView(
              controller: scroll,
              slivers: [
                PinnedHeaderSliver(child: SizedBox(height: toolbar)),
                const SliverToBoxAdapter(child: SizedBox(height: 240)),
                DeckPageHeader(
                  toolbarInset: toolbar,
                  showStats: false,
                  onChanged: (_) {},
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 1800)),
              ],
            );
          },
        ),
      ),
    );
    scroll.jumpTo(700);
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Stats')).dy,
      greaterThanOrEqualTo(kToolbarHeight),
    );
    await tester.tap(find.text('Stats'));
    await tester.pumpAndSettle();
    expect(scroll.offset, 240);
  });

  testWidgets(
    'feedback keeps the draft, focus and send action above keyboard',
    (tester) async {
      await phone(tester, const FeedbackScreen());
      await tester.enterText(find.byType(TextField), 'Draft');
      tester.view.viewInsets = const FakeViewPadding(bottom: 340);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(find.text('Draft'), findsOneWidget);
      expect(find.byKey(const ValueKey('feedback-rate-play')), findsNothing);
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
  testWidgets('player stats carousel shows the scroll indicator', (
    tester,
  ) async {
    await phone(
      tester,
      const Scaffold(
        body: ProfileFocusCarousel(
          height: 180,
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
      findsOneWidget,
    );
  });
}
