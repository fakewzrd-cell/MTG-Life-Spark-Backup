import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mgt_life_spark/core/game/game_format.dart';
import 'package:mgt_life_spark/core/models/app_settings.dart';
import 'package:mgt_life_spark/core/models/player_profile.dart';
import 'package:mgt_life_spark/core/one_view/one_view_layout.dart';
import 'package:mgt_life_spark/core/one_view/one_view_state.dart';
import 'package:mgt_life_spark/core/persistence/providers.dart';
import 'package:mgt_life_spark/features/one_view/one_view_attack.dart';
import 'package:mgt_life_spark/features/one_view/one_view_table_screen.dart';
import 'package:mgt_life_spark/ui/theme/app_theme.dart';
import 'package:mgt_life_spark/ui/tokens/app_color_palettes.dart';
import 'package:mgt_life_spark/ui/tokens/color_tokens.dart';

import 'support/test_deck_repository.dart';
import 'support/test_l10n.dart';
import 'support/test_profile_repository.dart';
import 'support/test_settings_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    ColorTokens.applyScheme(AppColorSchemeId.violet);
    _mockWakelock();
  });

  for (final reduced in [false, true]) {
    testWidgets(
      'life change is readable immediately and expires (reduced motion $reduced)',
      (tester) async {
        tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
            FakeAccessibilityFeatures(disableAnimations: reduced);
        addTearDown(
          tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        final c = await _openTable(tester, const Size(390, 844));
        final n = c.read(oneViewProvider.notifier);
        n.adjustLife(0, -3);
        await tester.pump();
        final delta = find.text('-3');
        final fade = tester.widget<FadeTransition>(
          find.ancestor(of: delta, matching: find.byType(FadeTransition)).first,
        );
        expect(fade.opacity.value, 1);
        await tester.pump(const Duration(milliseconds: 1200));
        expect(
          fade.opacity.value,
          reduced ? equals(1) : inExclusiveRange(0, 1),
        );
        await tester.pump(const Duration(milliseconds: 500));
        expect(delta, findsNothing);
      },
    );
  }

  testWidgets('narrow seat menu puts controls below the label', (tester) async {
    await _openTable(tester, const Size(320, 640), textScale: 1.3);
    await tester.tap(find.text('Nissa'));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    final poison = find.text('Poison');
    expect(
      tester.getBottomLeft(poison).dy,
      lessThan(tester.getCenter(find.text('0').first).dy),
    );
    final tabCenter = tester.getCenter(find.text('Player'));
    await tester.tap(find.text('Player'));
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.text('Player')), tabCenter);
    expect(
      tester.getCenter(find.text('Rename')).dy - tabCenter.dy,
      lessThan(100),
    );
    expect(find.text('Rename'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('48dp circles tap, repeat by five, vibrate and stop on release', (
    tester,
  ) async {
    final c = await _openTable(
      tester,
      const Size(320, 640),
      players: 6,
      haptics: true,
    );
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var impacts = 0;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate' &&
          call.arguments == 'HapticFeedbackType.lightImpact') {
        impacts++;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    for (final icon in [Icons.remove_rounded, Icons.add_rounded]) {
      final circles = find.ancestor(
        of: find.byIcon(icon),
        matching: find.byWidgetPredicate(
          (w) =>
              w is Container &&
              w.decoration is BoxDecoration &&
              (w.decoration! as BoxDecoration).shape == BoxShape.circle,
        ),
      );
      expect(circles, findsNWidgets(6));
      for (final e in circles.evaluate()) {
        expect(e.size, const Size.square(48));
      }
    }
    expect(find.byIcon(Icons.expand_more_rounded), findsNWidgets(6));
    await tester.tap(find.byIcon(Icons.remove_rounded).first);
    await tester.pump();
    expect(c.read(oneViewProvider).seats.first.life, 39);
    final gesture = await tester.startGesture(
      tester.getCenter(find.byIcon(Icons.add_rounded).first),
    );
    await tester.pump(const Duration(milliseconds: 1050));
    expect(c.read(oneViewProvider).seats.first.life, 49);
    expect(impacts, 3);
    await gesture.up();
    await tester.pump(const Duration(seconds: 2));
    expect(c.read(oneViewProvider).seats.first.life, 49);
    expect(find.byKey(const ValueKey('attack-arrow')), findsNothing);
  });

  for (var count = 1; count <= 6; count++) {
    testWidgets(
      '$count players: safe edges and centered totals in every split',
      (tester) async {
        final c = await _openTable(
          tester,
          const Size(360, 698),
          players: count,
          textScale: 1.3,
        );
        final n = c.read(oneViewProvider.notifier);
        for (var i = 0; i < count; i++) {
          n.setCommanderIdentity(
            seatIndex: i,
            commanderName: 'Thrasios, Triton Hero $i',
          );
        }
        for (var i = 0; i < count; i++) {
          n.adjustPoison(i, 7);
        }
        for (final layout in OneViewSeatLayout.optionsFor(count)) {
          n.setLayout(layout);
          for (final size in [
            const Size(360, 698),
            const Size(320, 640),
            const Size(640, 320),
            const Size(320, 568),
            const Size(568, 320),
          ]) {
            tester.view.physicalSize = size;
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: '$layout $size');
            final hub = _paintedRect(
              tester,
              find
                  .ancestor(
                    of: find.byIcon(Icons.tune_rounded),
                    matching: find.byType(InkWell),
                  )
                  .first,
            );
            for (var i = 0; i < count; i++) {
              final tile = find.byKey(ValueKey('one-view-attack-scale-$i'));
              Finder within(Finder finder) =>
                  find.descendant(of: tile, matching: finder).first;
              final card = _paintedRect(tester, within(find.byType(Material)));
              final reason = '$layout $size seat $i';
              final safe = card
                  .deflate(
                    card.shortestSide < 150 || card.longestSide < 260 ? 8 : 12,
                  )
                  .inflate(0.01);
              void check(Rect rect) {
                expect(
                  safe.contains(rect.topLeft) &&
                      safe.contains(rect.bottomRight),
                  isTrue,
                  reason: '$reason: $rect outside $safe',
                );
                expect(
                  rect.overlaps(hub),
                  isFalse,
                  reason: '$reason: $rect under $hub',
                );
              }

              final life = _paintedRect(tester, within(find.text('40')));
              check(life);
              check(_paintedRect(tester, within(find.textContaining('7'))));
              expect(
                (life.center - card.center).distance,
                lessThan(0.1),
                reason: reason,
              );
              final name = _paintedRect(
                tester,
                within(find.text(c.read(oneViewProvider).seats[i].displayName)),
              );
              expect(
                name.center.dx,
                closeTo(card.center.dx, 0.1),
                reason: reason,
              );
              check(name);
              check(
                _paintedRect(
                  tester,
                  within(find.text('Thrasios, Triton Hero $i')),
                ),
              );
              check(
                _paintedRect(
                  tester,
                  within(find.byIcon(Icons.expand_more_rounded)),
                ),
              );
              for (final icon in [Icons.remove_rounded, Icons.add_rounded]) {
                final button = within(find.byIcon(icon));
                expect(tester.widget<Icon>(button).size, 26);
                final circle = _paintedRect(
                  tester,
                  find
                      .ancestor(
                        of: button,
                        matching: find.byType(AnimatedScale),
                      )
                      .first,
                );
                expect(circle.width, closeTo(48, 0.01));
                expect(circle.height, closeTo(48, 0.01));
                check(circle);
              }
            }
          }
          // Exercise both controls after reflow and player-facing rotation.
          n.rotateSeat(0);
          await tester.pumpAndSettle();
          await tester.tap(find.byIcon(Icons.add_rounded).first);
          await tester.pump();
          expect(c.read(oneViewProvider).seats.first.life, 41);
          await tester.tap(find.byIcon(Icons.remove_rounded).first);
          await tester.pumpAndSettle();
          expect(c.read(oneViewProvider).seats.first.life, 40);
        }
      },
    );
  }

  testWidgets('three players: one wrapped commander keeps both names level', (
    tester,
  ) async {
    final c = await _openTable(tester, const Size(360, 698), players: 3);
    final n = c.read(oneViewProvider.notifier);
    n.setCommanderIdentity(seatIndex: 1, commanderName: 'Ada');
    n.setCommanderIdentity(
      seatIndex: 2,
      commanderName: 'Captain Jonathan Archer',
    );
    await tester.pumpAndSettle();
    final left = _paintedRect(tester, find.text('Nissa'));
    final right = _paintedRect(tester, find.text('Jace'));
    expect(left.center.dy, closeTo(right.center.dy, 0.1));
    await tester.tap(find.text('Jace'));
    // The parent also listens for double taps to open the life keypad.
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.text('Appearance'), findsOneWidget);
  });

  testWidgets(
    'rotated narrow seat keeps timer, counters and changes separate from life',
    (tester) async {
      final c = await _openTable(tester, const Size(320, 640), players: 6);
      final n = c.read(oneViewProvider.notifier);
      n.setCommanderIdentity(
        seatIndex: 0,
        commanderName: 'Thrasios, Triton Hero',
        partnerCommanderName: 'Tymna the Weaver',
      );
      n.rotateSeat(0);
      n.updateConfig(
        c.read(oneViewProvider).config.copyWith(trackTurnDuration: true),
      );
      n.setTurnTracking(true);
      n.adjustPoison(0, 7);
      n.adjustCommanderDamage(targetSeatIndex: 0, fromSeatIndex: 1, delta: 12);
      await tester.pumpAndSettle();
      final title = tester.widget<Text>(find.textContaining('Thrasios'));
      expect(title.maxLines, 2);
      final initial = c.read(oneViewProvider).seats.first.life;
      final before = _paintedRect(tester, find.text('$initial').first);
      n.adjustLife(0, 123);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 72));
      final life = _paintedRect(tester, find.text('${initial + 123}'));
      expect((life.center - before.center).distance, lessThan(0.1));
      final positions = [
        life,
        _paintedRect(tester, find.text('+123')),
        _paintedRect(tester, find.textContaining(RegExp(r'^\d+:\d\d$'))),
        _paintedRect(tester, find.text('7')),
        _paintedRect(tester, find.text('12')),
      ];
      for (var i = 0; i < positions.length; i++) {
        for (final other in positions.skip(i + 1)) {
          expect(positions[i].deflate(0.01).overlaps(other), isFalse);
        }
      }
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('+123'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('appearance previews before release and commits one seat only', (
    tester,
  ) async {
    final c = await _openTable(tester, const Size(320, 640), textScale: 1.3);
    await tester.tap(find.text('Nissa'));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.text('Poison'), findsOneWidget);
    expect(find.text('Rename'), findsNothing);
    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();
    expect(find.text('Poison'), findsNothing);
    expect(find.text('Change deck'), findsNothing);
    expect(find.text('Art visibility · 24%'), findsOneWidget);
    final colors = [
      for (var i = 1; i <= 6; i++) tester.getCenter(find.byTooltip('Color $i')),
    ];
    expect(colors[0].dy, colors[2].dy);
    expect(colors[3].dy, colors[5].dy);
    expect(colors[0].dx, colors[3].dx);
    expect(colors[3].dy - colors[0].dy, greaterThanOrEqualTo(48));
    final swatch = find.byTooltip('Color 4');
    await tester.ensureVisible(swatch);
    await tester.pumpAndSettle();
    await tester.tap(swatch);
    await tester.pumpAndSettle();
    expect(
      c.read(oneViewProvider).seats[1].seatColor,
      ColorTokens.playerPalette[3],
    );
    final slider = find.byType(Slider);
    await tester.ensureVisible(slider);
    await tester.pumpAndSettle();
    final drag = await tester.startGesture(tester.getCenter(slider));
    await drag.moveTo(tester.getRect(slider).centerRight);
    await tester.pump();
    expect(find.text('Art visibility · 45%'), findsOneWidget);
    expect(c.read(oneViewProvider).seats[1].artVisibility, 0.24);
    await drag.up();
    await tester.pumpAndSettle();
    expect(c.read(oneViewProvider).seats[1].artVisibility, 0.45);
    expect(c.read(oneViewProvider).seats[0].artVisibility, 0.24);
    c.read(oneViewProvider.notifier).undo();
    await tester.pumpAndSettle();
    expect(c.read(oneViewProvider).seats[1].artVisibility, 0.24);
    expect(
      c.read(oneViewProvider).seats[1].seatColor,
      ColorTokens.playerPalette[3],
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('only the local seat can open the deck picker before play', (
    tester,
  ) async {
    final c = await _openTable(tester, const Size(390, 844));
    final notifier = c.read(oneViewProvider.notifier);
    notifier.clearSeat(1);
    expect(notifier.claimAsMe(1), isTrue);
    await tester.pumpAndSettle();
    Future<void> appearance() async {
      await tester.longPress(find.text('Host'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Appearance'));
      await tester.pumpAndSettle();
    }

    await appearance();
    await tester.tap(find.text('Change deck'));
    await tester.pumpAndSettle();
    expect(find.text('Deck for this match'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    notifier.adjustLife(0, -1);
    await tester.pumpAndSettle();
    await appearance();
    expect(find.text('Change deck'), findsNothing);
    await tester.tap(find.text('Card art'));
    await tester.pumpAndSettle();
    expect(find.text('Use a deck'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'paired crops fade side by side; override and zero visibility replace only art',
    (tester) async {
      final c = await _openTable(tester, const Size(390, 844));
      final n = c.read(oneViewProvider.notifier);
      final left = File('assets/images/app_icon.png').absolute.path;
      final right = File('assets/images/splash_blank.png').absolute.path;
      n.setCommanderIdentity(
        seatIndex: 1,
        commanderName: 'A',
        commanderImageUrl: left,
        partnerCommanderName: 'B',
        partnerCommanderImageUrl: right,
      );
      await tester.pump();
      final art = find.byType(OneViewArtImage);
      expect(art, findsNWidgets(2));
      expect(
        tester.getCenter(art.first).dx,
        lessThan(tester.getCenter(art.last).dx),
      );
      expect(
        find.ancestor(of: art.last, matching: find.byType(ShaderMask)),
        findsOneWidget,
      );
      expect(
        find.ancestor(
          of: art.first,
          matching: find.byWidgetPredicate(
            (w) => w is Opacity && w.opacity == 0.24,
          ),
        ),
        findsOneWidget,
      );
      n.setCommanderVisual(seatIndex: 1, name: 'Art', imageUrl: right);
      await tester.pump();
      expect(tester.widget<OneViewArtImage>(art).url, right);
      n.clearCommanderVisual(1);
      n.setSeatAppearance(1, visibility: 0);
      await tester.pump();
      expect(art, findsNothing);
      expect(c.read(oneViewProvider).seats[1].commanderIdentity, 'A // B');
      n.setSeatAppearance(1, visibility: 0.31);
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('40').first),
      );
      await tester.pump(const Duration(milliseconds: 310));
      await gesture.moveTo(tester.getCenter(find.text('40').last));
      await gesture.up();
      await tester.pumpAndSettle();
      final target = find.descendant(
        of: find.byType(OneViewAttackOverlay),
        matching: find.byType(OneViewSeatArtwork),
      );
      expect(
        tester.widget<OneViewSeatArtwork>(target).seat.artVisibility,
        0.31,
      );
      expect(find.descendant(of: target, matching: art), findsNWidgets(2));
      await _letGesturesFinish(tester);
    },
  );

  testWidgets('a slide onto another player does not change life', (
    tester,
  ) async {
    await _openTable(tester, const Size(390, 844));
    final lives = find.text('40');
    expect(lives, findsNWidgets(2));

    final from = tester.getCenter(lives.first);
    final to = tester.getCenter(lives.at(1));
    final gesture = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.byKey(const ValueKey('attack-arrow')), findsOneWidget);
    await gesture.moveTo(to);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(_cardScale(tester, 1), closeTo(1.04, 0.02));
    expect(_cardBorder(tester, 1).width, 3);
    expect(_cardScale(tester, 0), closeTo(1, 0.02));
    expect(_cardBorder(tester, 0).width, 1);
    await gesture.up();
    await tester.pump();

    expect(find.text('39'), findsNothing);
    expect(find.text('41'), findsNothing);
    expect(find.text('Damage'), findsOneWidget);
    expect(find.text('Commander damage'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _letGesturesFinish(tester);
  });

  testWidgets('returning home cancels the attack without changing life', (
    tester,
  ) async {
    await _openTable(tester, const Size(390, 844));
    final lives = find.text('40');
    final from = tester.getCenter(lives.at(1));
    final other = tester.getCenter(lives.first);

    final gesture = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.byKey(const ValueKey('attack-arrow')), findsOneWidget);
    await gesture.moveTo(other);
    await gesture.moveTo(from);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(_cardBorder(tester, 0).width, 2);
    expect(_cardScale(tester, 0), closeTo(1, 0.02));
    expect(_cardScale(tester, 1), closeTo(1, 0.02));
    await gesture.up();
    await tester.pump();

    expect(find.text('39'), findsNothing);
    expect(find.text('41'), findsNothing);
    expect(find.text('Damage'), findsNothing);
    expect(tester.takeException(), isNull);
    await _letGesturesFinish(tester);
  });

  testWidgets('a slide that starts on + does not attack or change life', (
    tester,
  ) async {
    await _openTable(tester, const Size(390, 844));
    final adds = find.byIcon(Icons.add_rounded);
    expect(adds, findsNWidgets(2));
    final first = tester.getCenter(adds.at(0));
    final second = tester.getCenter(adds.at(1));
    final plus = first.dy > second.dy ? first : second;
    final other = tester.getCenter(find.text('40').first);

    final gesture = await tester.startGesture(plus);
    await gesture.moveTo(other);
    await gesture.up();
    await tester.pump();

    expect(find.text('40'), findsNWidgets(2));
    expect(find.text('41'), findsNothing);
    expect(find.text('39'), findsNothing);
    expect(find.text('Damage'), findsNothing);
    expect(tester.takeException(), isNull);
    await _letGesturesFinish(tester);
  });

  testWidgets('+ still changes life, and a swipe that stays does too', (
    tester,
  ) async {
    await _openTable(tester, const Size(390, 844));
    final adds = find.byIcon(Icons.add_rounded);
    final first = tester.getCenter(adds.at(0));
    final second = tester.getCenter(adds.at(1));
    final plus = first.dy > second.dy ? first : second;

    await tester.tapAt(plus);
    await tester.pump();
    expect(find.text('41'), findsOneWidget);

    final mine = tester.getCenter(find.text('41'));
    // These seats are wider than they are tall, so life follows a sideways swipe.
    // The drag recognizer spends the first move crossing the touch slop, so a
    // real finger's later moves are what change life.
    final gesture = await tester.startGesture(mine);
    for (var step = 0; step < 8; step++) {
      await gesture.moveBy(const Offset(10, 0));
    }
    await gesture.up();
    await tester.pump();

    expect(find.text('41'), findsNothing);
    expect(find.text('Damage'), findsNothing);
    expect(tester.takeException(), isNull);
    await _letGesturesFinish(tester);
  });

  testWidgets('a slide can mark two opponents', (tester) async {
    await _openTable(tester, const Size(390, 844), players: 4);
    final nissa = tester.getCenter(find.text('40').at(1));
    final jace = tester.getCenter(find.text('Jace'));
    final liliana = tester.getCenter(find.text('Liliana'));

    final gesture = await tester.startGesture(nissa);
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.byKey(const ValueKey('attack-arrow')), findsOneWidget);
    await gesture.moveTo(jace);
    await gesture.moveTo(liliana);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(_cardScale(tester, 3), closeTo(1.04, 0.02));
    expect(_cardBorder(tester, 2).width, 2);
    expect(_cardScale(tester, 2), closeTo(1, 0.02));
    expect(_cardBorder(tester, 1).width, 1);
    await gesture.up();
    await tester.pump();

    expect(find.text('Damage'), findsOneWidget);
    expect(find.text('Jace'), findsNWidgets(2));
    expect(find.text('Liliana'), findsNWidgets(2));
    expect(find.text('Nissa'), findsOneWidget);
    expect(find.text('39'), findsNothing);
    expect(tester.takeException(), isNull);
    await _letGesturesFinish(tester);
  });

  for (final size in [const Size(390, 844), const Size(844, 390)]) {
    testWidgets('up/down life swipes work on $size without attacking', (
      tester,
    ) async {
      final container = await _openTable(tester, size, players: 4);
      final from = tester.getCenter(find.text('40').at(2));
      final initial = container.read(oneViewProvider).seats[2].life;
      final gesture = await tester.startGesture(from);
      for (var step = 1; step <= 4; step++) {
        await gesture.moveTo(from + Offset(0, -step * 10));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pump();
      expect(container.read(oneViewProvider).seats[2].life, initial + 1);
      expect(find.text('Damage'), findsNothing);
      final down = await tester.startGesture(
        tester.getCenter(find.text('${initial + 1}')),
      );
      for (var step = 1; step <= 4; step++) {
        await down.moveBy(const Offset(0, 10));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await down.up();
      await tester.pump();
      expect(container.read(oneViewProvider).seats[2].life, initial);
      expect(find.text('Damage'), findsNothing);
      expect(tester.takeException(), isNull);
      await _letGesturesFinish(tester);
    });
  }

  testWidgets('landscape life keypad scrolls without overflowing', (
    tester,
  ) async {
    await _openTable(tester, const Size(780, 360), players: 4);
    await tester.tap(find.text('40').at(2));
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(find.text('40').at(2));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
  });

  testWidgets('landscape keeps life large and slides between seated players', (
    tester,
  ) async {
    await _openTable(tester, const Size(780, 360), players: 4);
    final life = tester.widget<Text>(find.text('40').first);
    expect(life.style!.fontSize, greaterThanOrEqualTo(64));
    final lives = find.text('40');
    final from = tester.getCenter(lives.at(2));
    final to = tester.getCenter(lives.at(3));
    final gesture = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.byKey(const ValueKey('attack-arrow')), findsOneWidget);
    for (var step = 1; step <= 12; step++) {
      await gesture.moveTo(Offset.lerp(from, to, step / 12)!);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('Damage'), findsOneWidget);
    expect(find.text('Commander damage'), findsOneWidget);
    expect(find.text('39'), findsNothing);
    expect(find.text('41'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('commander correction survives closing the seat menu', (
    tester,
  ) async {
    await _openTable(tester, const Size(390, 844));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(OneViewTableScreen)),
      listen: false,
    );
    container.read(oneViewProvider.notifier).adjustLife(0, -1);
    await tester.pumpAndSettle();
    await tester.longPress(find.text('Nissa'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Commanders'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Commanders'));
    await tester.pumpAndSettle();
    final cancel = find.widgetWithText(OutlinedButton, 'Cancel');
    final confirm = find.widgetWithText(FilledButton, 'Correct commanders');
    expect(tester.getSize(cancel), tester.getSize(confirm));
    expect(tester.getSize(cancel).height, greaterThanOrEqualTo(48));
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(find.text('Save commanders'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('seat menu shows more until the last action is visible', (
    tester,
  ) async {
    await _openTable(tester, const Size(844, 390));
    await tester.longPress(find.text('Nissa'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();
    final tabCenter = tester.getCenter(find.text('Appearance'));
    final hint = find.byIcon(Icons.keyboard_arrow_down_rounded);
    expect(hint, findsOneWidget);
    final bar = tester.widget<RawScrollbar>(find.byType(RawScrollbar));
    expect(bar.thumbVisibility, isTrue);
    final position = bar.controller!.position;
    await tester.tap(hint);
    await tester.pumpAndSettle();
    expect(position.pixels, greaterThan(0));
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(hint, findsNothing);
    expect(tester.getCenter(find.text('Appearance')), tabCenter);
    position.jumpTo(0);
    await tester.pumpAndSettle();
    expect(hint, findsOneWidget);
  });

  testWidgets('held drag within own seat does not adjust life', (tester) async {
    await _openTable(tester, const Size(390, 844));
    final start = tester.getCenter(find.text('40').first);
    final gesture = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 310));
    await gesture.moveBy(const Offset(0, 90));
    await tester.pump();
    expect(find.byKey(const ValueKey('attack-arrow')), findsOneWidget);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('attack-arrow')), findsNothing);
    expect(find.text('40'), findsNWidgets(2));
    expect(find.text('Damage'), findsNothing);
  });

  testWidgets('offline table hides turn controls even with a saved timer', (
    tester,
  ) async {
    final container = await _openTable(tester, const Size(390, 844));
    final table = container.read(oneViewProvider);
    expect(table.activePlayerId, isNotNull);
    container
        .read(oneViewProvider.notifier)
        .updateConfig(table.config.copyWith(trackTurnDuration: true));
    await tester.pumpAndSettle();
    expect(find.textContaining('ACTIVE TURN'), findsNothing);
    await tester.tap(find.byIcon(Icons.tune_rounded));
    await tester.pumpAndSettle();
    expect(find.text('End turn'), findsNothing);
    expect(find.text('Undo'), findsNothing);
    expect(find.text('Leave without saving'), findsNothing);
    expect(find.text('End table'), findsOneWidget);
    await tester.tap(find.text('Table settings'));
    await tester.pumpAndSettle();
    expect(find.text('Drag to deal damage'), findsOneWidget);
    expect(find.text('Turn timer'), findsNothing);
    final toggle = find.text('Track turns');
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.text('Turn timer'), findsOneWidget);
    final saved = container.read(oneViewProvider).toJson();
    expect(OneViewState.fromJson(saved).trackTurns, isTrue);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ACTIVE TURN'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.tune_rounded));
    await tester.pumpAndSettle();
    expect(find.text('End turn'), findsOneWidget);
    expect(find.text('Roll for First Player'), findsOneWidget);
    container.read(oneViewProvider.notifier).setTurnTracking(false);
    expect(container.read(oneViewProvider).trackTurns, isFalse);
  });

  testWidgets('player and table menus open without overflow', (tester) async {
    await _openTable(tester, const Size(390, 844));
    await tester.longPress(find.text('Nissa'));
    await tester.pumpAndSettle();
    expect(find.text('Poison'), findsOneWidget);
    expect(find.text('Commander damage'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();

    tester.view.physicalSize = const Size(844, 390);
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(find.byType(OneViewTableScreen)));
    await tester.pumpAndSettle();
    expect(find.text('Table menu'), findsOneWidget);
    expect(find.text('End table'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('landscape table menu stays inside the safe area', (
    tester,
  ) async {
    await _openTable(tester, const Size(844, 390));
    const safe = FakeViewPadding(left: 48, right: 32, bottom: 24);
    tester.view.viewPadding = safe;
    tester.view.padding = safe;
    addTearDown(tester.view.resetViewPadding);
    addTearDown(tester.view.resetPadding);
    await tester.pump();

    await tester.tap(find.byIcon(Icons.tune_rounded));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final menu = tester.getRect(
      find
          .descendant(of: find.byType(Dialog), matching: find.byType(Material))
          .first,
    );
    expect(menu.left, greaterThanOrEqualTo(48));
    expect(menu.right, lessThanOrEqualTo(844 - 32));
    expect(menu.top, greaterThanOrEqualTo(16));
    expect(menu.bottom, lessThanOrEqualTo(390 - 24 + 0.5));
    expect(menu.width, closeTo(600, 1));

    expect(find.text('End turn'), findsNothing);
    expect(find.text('Roll for First Player'), findsNothing);
    expect(find.text('Undo'), findsNothing);
    expect(find.text('Leave without saving'), findsNothing);
    final layout = _inkRect(tester, 'Sitting layout');
    final tools = _inkRect(tester, 'Tools');
    final settings = _inkRect(tester, 'Table settings');
    final players = _inkRect(tester, 'Player count');
    final end = _inkRect(tester, 'End table');
    final divider = tester.getRect(find.byType(Divider));
    expect(settings.top, closeTo(tools.top, 1));
    expect(layout.top, closeTo(players.top, 1));
    expect(tools.height, closeTo(settings.height, 1));
    expect(settings.left - tools.right, closeTo(16, 1));
    expect(end.left, closeTo(tools.left, 1));
    expect(end.right, closeTo(settings.right, 1));
    expect(end.width, greaterThan(tools.width * 1.5));
    expect(divider.left, closeTo(end.left, 1));
    expect(divider.right, closeTo(end.right, 1));
    expect(end.left, greaterThanOrEqualTo(menu.left));
    expect(end.right, lessThanOrEqualTo(menu.right));
  });

  testWidgets('landscape typing stays above the keyboard', (tester) async {
    await _openTable(tester, const Size(844, 390));
    addTearDown(tester.view.resetViewInsets);

    await tester.longPress(find.text('Nissa'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Player'));
    await tester.pumpAndSettle();
    expect(find.text('Rename'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('Rename'));
    await tester.tap(find.text('Rename'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    tester.view.viewInsets = const FakeViewPadding(bottom: 240);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);
    final nameDialog = tester.getRect(
      find
          .descendant(of: find.byType(Dialog), matching: find.byType(Material))
          .first,
    );
    expect(nameDialog.bottom, lessThanOrEqualTo(390 - 240 + 0.5));

    await tester.enterText(find.byType(TextField), 'Chandra');
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Chandra'), findsOneWidget);
    expect(find.text('Nissa'), findsNothing);
    expect(tester.takeException(), isNull);

    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    await tester.longPress(find.text('Chandra'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Card art'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Card art'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    tester.view.viewInsets = const FakeViewPadding(bottom: 240);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);
    final field = find.byKey(const ValueKey('one-view-art-search'));
    expect(tester.getRect(field).bottom, lessThanOrEqualTo(390 - 240 + 0.5));

    Navigator.of(tester.element(field), rootNavigator: true).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
  });
  for (final size in [
    const Size(320, 640),
    const Size(640, 320),
    const Size(390, 844),
  ]) {
    for (final count in [2, 3, 4, 5, 6]) {
      testWidgets('$count seats fit $size with larger text', (tester) async {
        await _openTable(tester, size, players: count, textScale: 1.3);
        expect(tester.takeException(), isNull);
        expect(find.text('40'), findsNWidgets(count));
      });
    }
  }

  testWidgets('non-commander tables hide commander damage tools', (
    tester,
  ) async {
    await _openTable(
      tester,
      const Size(390, 844),
      format: GameFormat.modern,
      startingLife: 20,
    );
    await tester.longPress(find.text('Nissa'));
    await tester.pumpAndSettle();
    expect(find.text('Poison'), findsOneWidget);
    expect(find.text('Commander damage'), findsNothing);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();

    final lives = find.text('20');
    final from = tester.getCenter(lives.first);
    final to = tester.getCenter(lives.at(1));
    final gesture = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.byKey(const ValueKey('attack-arrow')), findsOneWidget);
    await gesture.moveTo(to);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await gesture.up();
    await tester.pump();
    expect(find.text('Damage'), findsOneWidget);
    expect(find.text('Commander damage'), findsNothing);
    await _letGesturesFinish(tester);
  });

  testWidgets('reset requires confirmation and preserves the table on cancel', (
    tester,
  ) async {
    final container = await _openTable(tester, const Size(390, 844));
    container.read(oneViewProvider.notifier).adjustLife(0, -7);
    await tester.pump();
    await tester.tap(find.byIcon(Icons.tune_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset life'));
    await tester.pumpAndSettle();
    expect(container.read(oneViewProvider).seats.first.life, 33);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(container.read(oneViewProvider).seats.first.life, 33);
    await tester.tap(find.byIcon(Icons.tune_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset life'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Reset life'));
    await tester.pumpAndSettle();
    expect(container.read(oneViewProvider).seats.first.life, 40);
    expect(tester.takeException(), isNull);
  });
}

// Include the actual rotation and FittedBox scale, even on far-side seats.
Rect _paintedRect(WidgetTester tester, Finder finder) {
  final box = tester.renderObject<RenderBox>(finder);
  return MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );
}

Rect _inkRect(WidgetTester tester, String label) {
  return tester.getRect(
    find.ancestor(of: find.text(label), matching: find.byType(InkWell)).first,
  );
}

double _cardScale(WidgetTester tester, int index) {
  final transform = tester.widget<Transform>(
    find.byKey(ValueKey('one-view-attack-scale-$index')),
  );
  return transform.transform.getMaxScaleOnAxis();
}

BorderSide _cardBorder(WidgetTester tester, int index) {
  final materials = tester.widgetList<Material>(
    find.descendant(
      of: find.byKey(ValueKey('one-view-attack-scale-$index')),
      matching: find.byType(Material),
    ),
  );
  final card = materials.firstWhere(
    (material) => material.shape is RoundedRectangleBorder,
  );
  return (card.shape! as RoundedRectangleBorder).side;
}

/// The attack popup closes itself after a few seconds, and a tap leaves a
/// short double-tap timer. Advance past both so the test ends cleanly.
Future<void> _letGesturesFinish(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
}

Future<ProviderContainer> _openTable(
  WidgetTester tester,
  Size size, {
  int players = 2,
  bool haptics = false,
  double textScale = 1,
  GameFormat format = GameFormat.commander,
  int startingLife = 40,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final container = ProviderContainer(
    overrides: [
      deckRepositoryProvider.overrideWithValue(TestDeckRepository()),
      profileRepositoryProvider.overrideWithValue(
        TestProfileRepository(
          profile: PlayerProfile(username: 'Host', playerId: 'local-1'),
        ),
      ),
      settingsRepositoryProvider.overrideWithValue(
        TestSettingsRepository(AppSettings(hapticEnabled: haptics)),
      ),
    ],
  );
  addTearDown(container.dispose);
  final notifier = container.read(oneViewProvider.notifier);
  notifier.prepareSetup(playerCount: players);
  notifier.updateConfig(
    container
        .read(oneViewProvider)
        .config
        .copyWith(format: format, startingLife: startingLife),
  );
  notifier.setStartingLife(startingLife);
  notifier.startTable();
  const names = ['Ada', 'Nissa', 'Jace', 'Liliana', 'Chandra', 'Gideon'];
  for (var i = 0; i < players; i++) {
    notifier.claimAsGuest(i, name: names[i]);
  }

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.dark(),
        localizationsDelegates: testLocalizationDelegates,
        supportedLocales: testSupportedLocales,
        builder:
            (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
        home: const OneViewTableScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

void _mockWakelock() {
  final binding = TestDefaultBinaryMessengerBinding.instance;
  for (final name in [
    'dev.flutter.pigeon.wakelock_plus_platform_interface.WakelockPlusApi.toggle',
    'dev.flutter.pigeon.wakelock_plus_platform_interface.WakelockPlusApi.isEnabled',
  ]) {
    binding.defaultBinaryMessenger.setMockMessageHandler(name, (
      ByteData? message,
    ) async {
      return const StandardMessageCodec().encodeMessage(<Object?>[null]);
    });
  }
}
