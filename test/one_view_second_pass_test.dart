import 'package:mgt_life_spark/ui/theme/app_theme.dart';
import 'package:mgt_life_spark/core/persistence/profile_repository.dart';
import 'package:mgt_life_spark/core/persistence/deck_repository.dart';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:mgt_life_spark/core/game/game_format.dart';
import 'package:mgt_life_spark/core/game/lobby_state.dart';
import 'package:mgt_life_spark/core/models/player_profile.dart';
import 'package:mgt_life_spark/core/one_view/one_view_finalization.dart';
import 'package:mgt_life_spark/core/one_view/one_view_issuer.dart';
import 'package:mgt_life_spark/core/one_view/one_view_state.dart';
import 'package:mgt_life_spark/core/persistence/providers.dart';

import 'package:mgt_life_spark/core/one_view/one_view_match_recording.dart';
import 'package:mgt_life_spark/core/models/player_deck.dart';
import 'package:mgt_life_spark/core/models/commander_stats.dart';
import 'package:mgt_life_spark/features/one_view/one_view_identity_sheet.dart';
import 'package:mgt_life_spark/l10n/app_localizations.dart';
import 'support/test_deck_repository.dart';
import 'support/test_match_repository.dart';
import 'support/test_profile_repository.dart';
import 'support/test_settings_repository.dart';

ProviderContainer _container({String playerId = 'local-1'}) {
  return ProviderContainer(
    overrides: [
      profileRepositoryProvider.overrideWithValue(
        TestProfileRepository(
          profile: PlayerProfile(username: 'Host', playerId: playerId),
        ),
      ),
      deckRepositoryProvider.overrideWithValue(TestDeckRepository()),
      settingsRepositoryProvider.overrideWithValue(TestSettingsRepository()),
    ],
  );
}

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('life_spark_one_view_');
    Hive.init(tempDir.path);
    OneViewLocalStorage.hiveReady = true;
    await Hive.openBox<String>('oneViewSession');
    await Hive.openBox<String>('oneViewFinalization');
    await Hive.openBox<String>('oneViewIssuer');
    await Hive.openBox<String>('oneViewOutgoingXp');
  });

  tearDownAll(() async {
    for (final name in [
      'oneViewSession',
      'oneViewFinalization',
      'oneViewIssuer',
      'oneViewOutgoingXp',
    ]) {
      if (Hive.isBoxOpen(name)) await Hive.box<String>(name).close();
    }
    OneViewLocalStorage.hiveReady = false;
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  test(
    'every claimed seat can assign and clear commander identity offline',
    () {
      final container = _container();
      addTearDown(container.dispose);
      final notifier = container.read(oneViewProvider.notifier);
      notifier.prepareSetup(playerCount: 3);
      notifier.startTable();
      notifier.claimAsGuest(0, name: 'Guest');
      notifier.claimFromSitCode(
        seatIndex: 1,
        playerId: 'friend-2',
        username: 'Nissa',
      );
      notifier.claimAsMe(2);

      expect(
        notifier.setCommanderIdentity(
          seatIndex: 0,
          commanderName: 'Krenko',
          partnerCommanderName: 'Tana',
        ),
        isTrue,
      );
      expect(
        notifier.setCommanderIdentity(seatIndex: 1, commanderName: 'Atraxa'),
        isTrue,
      );
      var table = container.read(oneViewProvider);
      expect(table.seats[0].commanderIdentity, 'Krenko // Tana');
      expect(table.seats[1].commanderName, 'Atraxa');
      expect(table.seats[1].selectedDeckId, isNull);

      notifier.adjustLife(0, -1);
      expect(
        notifier.setCommanderIdentity(seatIndex: 0, commanderName: 'Hidden'),
        isFalse,
      );
      expect(
        notifier.setCommanderIdentity(
          seatIndex: 0,
          commanderName: 'Krenko',
          partnerCommanderName: 'Tana',
          correction: true,
        ),
        isTrue,
      );
      expect(notifier.clearCommanderIdentity(1, correction: true), isTrue);
      table = container.read(oneViewProvider);
      expect(table.seats[1].commanderName, isNull);

      final restored = OneViewState.fromJson(table.toJson());
      expect(restored.seats[0].partnerCommanderName, 'Tana');
    },
  );

  test('non-commander formats reject commander damage mutations', () {
    final container = _container();
    addTearDown(container.dispose);
    final notifier = container.read(oneViewProvider.notifier);
    notifier.prepareSetup(playerCount: 2);
    notifier.updateConfig(
      const LobbyConfig(format: GameFormat.modern, startingLife: 20),
    );
    notifier.startTable();
    notifier.claimAsGuest(0, name: 'A');
    notifier.claimAsGuest(1, name: 'B');
    notifier.adjustCommanderDamage(
      targetSeatIndex: 1,
      fromSeatIndex: 0,
      delta: 21,
    );
    final table = container.read(oneViewProvider);
    expect(table.seats[1].commanderDamageFrom, isEmpty);
    expect(table.seats[1].life, 20);
    expect(table.commanderDamageEnabled, isFalse);
  });

  test('eliminating the active seat advances to the next seat, wrapping', () {
    final container = _container();
    addTearDown(container.dispose);
    final notifier = container.read(oneViewProvider.notifier);
    notifier.prepareSetup(playerCount: 3);
    notifier.startTable();
    notifier.claimAsGuest(0, name: 'A');
    notifier.claimAsGuest(1, name: 'B');
    notifier.claimAsGuest(2, name: 'C');
    final ids = [
      for (final seat in container.read(oneViewProvider).seats) seat.playerId,
    ];
    while (container.read(oneViewProvider).activePlayerId != ids[1]) {
      notifier.nextTurn();
    }
    notifier.adjustLife(1, -40);
    expect(container.read(oneViewProvider).activePlayerId, ids[2]);
    notifier.adjustLife(2, -40);
    expect(container.read(oneViewProvider).activePlayerId, ids[0]);
    notifier.adjustLife(0, -40);
    expect(container.read(oneViewProvider).activePlayerId, isNull);
    notifier.adjustLife(1, 40);
    expect(container.read(oneViewProvider).activePlayerId, ids[1]);
    notifier.undo();
    expect(container.read(oneViewProvider).activePlayerId, isNull);
  });

  test('removing a seat keeps wraparound turn order', () {
    final container = _container();
    addTearDown(container.dispose);
    final notifier = container.read(oneViewProvider.notifier);
    notifier.prepareSetup(playerCount: 3);
    notifier.startTable();
    notifier.claimAsGuest(0, name: 'A');
    notifier.claimAsGuest(1, name: 'B');
    notifier.claimAsGuest(2, name: 'C');
    while (container.read(oneViewProvider).activePlayerId !=
        container.read(oneViewProvider).seats[1].playerId) {
      notifier.nextTurn();
    }
    expect(notifier.removeSeat(1), isTrue);
    final table = container.read(oneViewProvider);
    expect(table.seats, hasLength(2));
    expect(table.seats[1].username, 'C');
    expect(table.activePlayerId, table.seats[1].playerId);
  });

  test(
    'winner suggestion, rematch identity, and four-player commander flow',
    () {
      final container = _container();
      addTearDown(container.dispose);
      final notifier = container.read(oneViewProvider.notifier);
      notifier.prepareSetup(playerCount: 4);
      notifier.startTable();
      notifier.claimAsMe(0);
      notifier.claimAsGuest(1, name: 'Nissa');
      notifier.claimAsGuest(2, name: 'Jace');
      notifier.claimFromSitCode(
        seatIndex: 3,
        playerId: 'friend-3',
        username: 'Liliana',
      );
      notifier.setCommanderIdentity(
        seatIndex: 1,
        commanderName: 'Thrasios',
        partnerCommanderName: 'Tymna',
      );
      notifier.updateConfig(
        container
            .read(oneViewProvider)
            .config
            .copyWith(commanderDamageReducesLife: false),
      );
      notifier.randomStartingPlayer();
      notifier.adjustCommanderDamage(
        targetSeatIndex: 2,
        fromSeatIndex: 1,
        delta: 11,
      );
      notifier.adjustCommanderDamage(
        targetSeatIndex: 2,
        fromSeatIndex: 1,
        delta: 10,
        fromPartner: true,
      );
      notifier.adjustPoison(3, 10);
      notifier.nextTurn();
      notifier.adjustLife(2, -40);
      var table = container.read(oneViewProvider);
      expect(table.seats[1].hasPartner, isTrue);
      expect(table.seats[2].partnerDamageFrom[1], 10);
      expect(table.seats[3].eliminationReason(table.config), 'poison');
      notifier.adjustLife(1, -40);
      table = container.read(oneViewProvider);
      expect(table.suggestedWinner?.playerId, table.seats[0].playerId);
      expect(table.outcomeUnresolved, isFalse);

      final matchId = table.matchId;
      notifier.undo();
      expect(container.read(oneViewProvider).seats[1].life, 40);
      notifier.adjustLife(1, -40);

      notifier.rematch();
      table = container.read(oneViewProvider);
      expect(table.matchId, isNot(matchId));
      expect(table.seats[0].username, 'Host');
      expect(table.seats[1].commanderIdentity, 'Thrasios // Tymna');
      expect(table.seats[3].username, 'Liliana');
      expect(table.seats.every((s) => s.life == 40 && s.poison == 0), isTrue);
      expect(table.playHasBegun, isFalse);
      expect(table.departed, isEmpty);
    },
  );

  test(
    'session envelope restores undo and corrupt saves stay visible',
    () async {
      final box = await Hive.openBox<String>('oneViewSession');
      await box.clear();
      const started = OneViewState(
        started: true,
        matchId: 'session-restore',
        playHasBegun: true,
        seats: [
          OneViewSeat(
            index: 0,
            playerId: 'guest-a',
            username: 'A',
            isGuest: true,
            life: 37,
            seatColor: Color(0xFFFF0000),
          ),
          OneViewSeat(index: 1, life: 40, seatColor: Color(0xFF0000FF)),
        ],
      );
      await box.put(
        'current',
        jsonEncode(
          OneViewSessionEnvelope(
            table: started,
            undo: [started.copyWith(playHasBegun: false)],
          ).toJson(),
        ),
      );

      final restored = _container();
      final resume = restored.read(oneViewProvider.notifier);
      expect(await resume.resumeOrPrepare(), isTrue);
      expect(restored.read(oneViewProvider).matchId, 'session-restore');
      expect(restored.read(oneViewProvider).seats[0].life, 37);
      expect(resume.canUndo, isTrue);
      resume.undo();
      expect(restored.read(oneViewProvider).playHasBegun, isFalse);
      expect(await resume.flushSession(), isTrue);
      restored.dispose();

      await box.put('current', '{not-json');
      final broken = _container();
      addTearDown(broken.dispose);
      final brokenNotifier = broken.read(oneViewProvider.notifier);
      expect(await brokenNotifier.resumeOrPrepare(), isFalse);
      expect(brokenNotifier.lastResume.kind, OneViewResumeKind.corrupt);
      expect(broken.read(oneViewProvider).started, isFalse);
    },
  );

  test(
    'finalization journal retries each stage without duplicate awards',
    () async {
      final profile = TestProfileRepository(
        profile: PlayerProfile(username: 'Host', playerId: 'local-1'),
      );
      final matches = TestMatchRepository();
      final decks = TestDeckRepository();
      final issuer = OneViewIssuerStore();
      var failStage = OneViewFinalizeStage.matchSaved;
      final service = OneViewFinalizationService(
        profileRepo: profile,
        matchRepo: matches,
        deckRepo: decks,
        issuerStore: issuer,
        failAfter: (stage) async {
          if (stage == failStage) {
            failStage = OneViewFinalizeStage.complete;
            throw StateError('injected $stage');
          }
        },
      );

      const table = OneViewState(
        started: true,
        matchId: 'match-final',
        seats: [
          OneViewSeat(
            index: 0,
            playerId: 'local-1',
            username: 'Host',
            life: 40,
            seatColor: Color(0xFFFF0000),
          ),
          OneViewSeat(
            index: 1,
            playerId: 'friend-1',
            username: 'Alex',
            life: 12,
            seatColor: Color(0xFF0000FF),
          ),
        ],
      );

      await expectLater(
        service.finalize(
          table: table,
          winnerPlayerId: 'local-1',
          localPlayerId: 'local-1',
        ),
        throwsA(isA<StateError>()),
      );
      expect(matches.hasMatch('match-final'), isTrue);
      await profile.addXp(1000);

      final result = await service.finalize(
        table: table,
        winnerPlayerId: 'local-1',
        localPlayerId: 'local-1',
      );
      expect(result.recordedXp, greaterThan(0));
      final xp = profile.profile!.xp;
      expect(xp, 1000 + result.recordedXp);
      expect(profile.profile!.totalWins, 1);

      final again = await service.finalize(
        table: table,
        winnerPlayerId: 'local-1',
        localPlayerId: 'local-1',
      );
      expect(again.recordedXp, result.recordedXp);
      expect(profile.profile!.xp, xp);
      expect(profile.profile!.totalWins, 1);

      await expectLater(
        service.finalize(
          table: table,
          winnerPlayerId: 'friend-1',
          localPlayerId: 'local-1',
        ),
        throwsA(isA<StateError>()),
      );
    },
  );

  test('unresolved outcomes stay neutral', () async {
    final profile = TestProfileRepository(
      profile: PlayerProfile(username: 'Host', playerId: 'local-1'),
    );
    final matches = TestMatchRepository();
    final service = OneViewFinalizationService(
      profileRepo: profile,
      matchRepo: matches,
      deckRepo: TestDeckRepository(),
      issuerStore: OneViewIssuerStore(),
    );
    const table = OneViewState(
      started: true,
      matchId: 'neutral-1',
      seats: [
        OneViewSeat(
          index: 0,
          playerId: 'local-1',
          username: 'Host',
          life: 40,
          seatColor: Color(0xFFFF0000),
        ),
        OneViewSeat(
          index: 1,
          playerId: 'friend-1',
          username: 'Alex',
          life: 40,
          seatColor: Color(0xFF0000FF),
        ),
      ],
    );
    final result = await service.finalize(
      table: table,
      winnerPlayerId: null,
      localPlayerId: 'local-1',
    );
    expect(result.journal.neutral, isTrue);
    expect(matches.matches['neutral-1']!.result, 'unresolved');
    expect(profile.profile!.totalWins, 0);
    expect(profile.profile!.totalLosses, 0);
    expect(profile.profile!.xp, 50);
  });

  test('partner identity stays locked while partner damage remains', () {
    final container = _container();
    addTearDown(container.dispose);
    final notifier = container.read(oneViewProvider.notifier);
    notifier.prepareSetup(playerCount: 2);
    notifier.startTable();
    notifier.claimAsGuest(0, name: 'A');
    notifier.claimAsGuest(1, name: 'B');
    expect(
      notifier.setCommanderIdentity(
        seatIndex: 0,
        commanderName: 'Thrasios',
        partnerCommanderName: 'Tymna',
      ),
      isTrue,
    );
    notifier.adjustCommanderDamage(
      targetSeatIndex: 1,
      fromSeatIndex: 0,
      delta: 4,
      fromPartner: true,
    );
    expect(
      notifier.setCommanderIdentity(
        seatIndex: 0,
        commanderName: 'Thrasios',
        correction: true,
      ),
      isFalse,
    );
    expect(
      container.read(oneViewProvider).seats[0].partnerCommanderName,
      'Tymna',
    );
  });

  test('leaving then reusing a seat keeps departed damage attribution', () {
    final container = _container();
    addTearDown(container.dispose);
    final notifier = container.read(oneViewProvider.notifier);
    notifier.prepareSetup(playerCount: 2);
    notifier.startTable();
    notifier.claimAsGuest(0, name: 'A');
    notifier.claimAsGuest(1, name: 'B');
    notifier.setCommanderIdentity(
      seatIndex: 0,
      commanderName: 'Krenko',
      partnerCommanderName: 'Tana',
    );
    notifier.adjustCommanderDamage(
      targetSeatIndex: 1,
      fromSeatIndex: 0,
      delta: 21,
      fromPartner: true,
    );
    final departedId = container.read(oneViewProvider).seats[0].playerId!;
    expect(
      container
          .read(oneViewProvider)
          .seats[1]
          .eliminationReason(container.read(oneViewProvider).config),
      'commanderDamage',
    );
    notifier.leaveSeat(0);
    expect(notifier.claimAsGuest(0, name: 'C'), isTrue);
    final table = container.read(oneViewProvider);
    expect(table.seats[0].username, 'C');
    expect(table.seats[0].playerId, isNot(departedId));
    expect(table.seats[1].departedPartnerDamageFrom[departedId], 21);
    expect(table.seats[1].eliminationReason(table.config), 'commanderDamage');
    expect(table.departed.single.playerId, departedId);
  });

  test(
    'started tables persist after resume attaches the session box',
    () async {
      final box = Hive.box<String>('oneViewSession');
      await box.clear();
      final live = _container();
      final notifier = live.read(oneViewProvider.notifier);
      expect(await notifier.resumeOrPrepare(), isFalse);
      notifier.prepareSetup(playerCount: 2);
      notifier.startTable();
      notifier.claimAsGuest(0, name: 'A');
      notifier.adjustLife(0, -2);
      expect(await notifier.flushSession(), isTrue);
      live.dispose();

      final restored = _container();
      addTearDown(restored.dispose);
      expect(
        await restored.read(oneViewProvider.notifier).resumeOrPrepare(),
        isTrue,
      );
      expect(restored.read(oneViewProvider).seats[0].life, 38);
    },
  );

  test(
    'finalization retries every persisted stage without duplicate awards',
    () async {
      for (final stage in [
        OneViewFinalizeStage.drafted,
        OneViewFinalizeStage.matchSaved,
        OneViewFinalizeStage.profileUpdated,
        OneViewFinalizeStage.deckUpdated,
        OneViewFinalizeStage.claimsWritten,
      ]) {
        final profile = TestProfileRepository(
          profile: PlayerProfile(username: 'Host', playerId: 'local-1'),
        );
        final matches = TestMatchRepository();
        var failOnce = true;
        final service = OneViewFinalizationService(
          profileRepo: profile,
          matchRepo: matches,
          deckRepo: TestDeckRepository(),
          issuerStore: OneViewIssuerStore(),
          failAfter: (current) async {
            if (failOnce && current == stage) {
              failOnce = false;
              throw StateError('injected $stage');
            }
          },
        );
        final table = OneViewState(
          started: true,
          matchId: 'stage-${stage.name}',
          seats: const [
            OneViewSeat(
              index: 0,
              playerId: 'local-1',
              username: 'Host',
              life: 40,
              seatColor: Color(0xFFFF0000),
            ),
            OneViewSeat(
              index: 1,
              playerId: 'friend-1',
              username: 'Alex',
              life: 12,
              seatColor: Color(0xFF0000FF),
            ),
          ],
        );
        await expectLater(
          service.finalize(
            table: table,
            winnerPlayerId: 'local-1',
            localPlayerId: 'local-1',
          ),
          throwsA(isA<StateError>()),
        );
        final result = await service.finalize(
          table: table,
          winnerPlayerId: 'local-1',
          localPlayerId: 'local-1',
        );
        expect(result.journal.stage, OneViewFinalizeStage.complete);
        expect(profile.profile!.totalWins, 1);
        expect(profile.profile!.xp, result.recordedXp);
        final outgoing = Hive.box<String>('oneViewOutgoingXp');
        expect(outgoing.get('stage-${stage.name}:friend-1'), isNotNull);
      }
    },
  );

  test('host-only outcomes stay neutral and award no match XP', () async {
    final profile = TestProfileRepository(
      profile: PlayerProfile(username: 'Host', playerId: 'local-1'),
    );
    final matches = TestMatchRepository();
    final service = OneViewFinalizationService(
      profileRepo: profile,
      matchRepo: matches,
      deckRepo: TestDeckRepository(),
      issuerStore: OneViewIssuerStore(),
    );
    const table = OneViewState(
      started: true,
      matchId: 'host-only',
      seats: [
        OneViewSeat(
          index: 0,
          playerId: 'local-1',
          username: 'Host',
          life: 40,
          seatColor: Color(0xFFFF0000),
        ),
      ],
    );
    final result = await service.finalize(
      table: table,
      winnerPlayerId: null,
      localPlayerId: 'local-1',
    );
    expect(result.journal.neutral, isTrue);
    expect(result.recordedXp, 0);
    expect(profile.profile!.xp, 0);
    expect(matches.matches['host-only']!.result, 'unresolved');
  });

  test(
    'rematch after finalization uses a new match id and can award again',
    () async {
      final container = _container();
      addTearDown(container.dispose);
      final notifier = container.read(oneViewProvider.notifier);
      notifier.prepareSetup(playerCount: 2);
      notifier.startTable();
      notifier.claimAsMe(0);
      notifier.claimFromSitCode(
        seatIndex: 1,
        playerId: 'friend-1',
        username: 'Alex',
      );
      final firstId = container.read(oneViewProvider).matchId!;
      final profile = TestProfileRepository(
        profile: PlayerProfile(username: 'Host', playerId: 'local-1'),
      );
      final matches = TestMatchRepository();
      final service = OneViewFinalizationService(
        profileRepo: profile,
        matchRepo: matches,
        deckRepo: TestDeckRepository(),
        issuerStore: OneViewIssuerStore(),
      );
      final first = await service.finalize(
        table: container.read(oneViewProvider),
        winnerPlayerId: 'local-1',
        localPlayerId: 'local-1',
      );
      notifier.rematch();
      final secondId = container.read(oneViewProvider).matchId!;
      expect(secondId, isNot(firstId));
      expect(container.read(oneViewProvider).seats[1].username, 'Alex');
      final second = await service.finalize(
        table: container.read(oneViewProvider),
        winnerPlayerId: 'local-1',
        localPlayerId: 'local-1',
      );
      expect(first.recordedXp, greaterThan(0));
      expect(second.recordedXp, greaterThan(0));
      expect(profile.profile!.totalWins, 2);
      expect(matches.hasMatch(firstId), isTrue);
      expect(matches.hasMatch(secondId), isTrue);
    },
  );

  test(
    'four-player commander match survives interruption and resume',
    () async {
      final box = Hive.box<String>('oneViewSession');
      await box.clear();
      final live = _container();
      final notifier = live.read(oneViewProvider.notifier);
      expect(await notifier.resumeOrPrepare(), isFalse);
      notifier.prepareSetup(playerCount: 4);
      notifier.startTable();
      notifier.claimAsMe(0);
      notifier.claimAsGuest(1, name: 'Nissa');
      notifier.claimAsGuest(2, name: 'Jace');
      notifier.claimFromSitCode(
        seatIndex: 3,
        playerId: 'friend-3',
        username: 'Liliana',
      );
      notifier.setCommanderIdentity(
        seatIndex: 1,
        commanderName: 'Thrasios',
        partnerCommanderName: 'Tymna',
      );
      notifier.updateConfig(
        live
            .read(oneViewProvider)
            .config
            .copyWith(commanderDamageReducesLife: false),
      );
      notifier.randomStartingPlayer();
      notifier.adjustCommanderDamage(
        targetSeatIndex: 2,
        fromSeatIndex: 1,
        delta: 11,
      );
      notifier.adjustCommanderDamage(
        targetSeatIndex: 2,
        fromSeatIndex: 1,
        delta: 10,
        fromPartner: true,
      );
      notifier.adjustPoison(3, 10);
      notifier.nextTurn();
      notifier.adjustLife(2, -40);
      expect(await notifier.flushSession(), isTrue);
      final before = live.read(oneViewProvider);
      live.dispose();

      final restored = _container();
      addTearDown(restored.dispose);
      final resume = restored.read(oneViewProvider.notifier);
      expect(await resume.resumeOrPrepare(), isTrue);
      final table = restored.read(oneViewProvider);
      expect(table.matchId, before.matchId);
      expect(table.seats[1].commanderIdentity, 'Thrasios // Tymna');
      expect(table.seats[2].partnerDamageFrom[1], 10);
      expect(table.seats[3].poison, 10);
      expect(table.seats[2].life, 0);
      expect(resume.canUndo, isTrue);
      resume.undo();
      expect(restored.read(oneViewProvider).seats[2].life, 40);
    },
  );

  for (final index in [0, 1, 2, 3]) {
    test('remove active seat case $index', () {
      final c = _container();
      addTearDown(c.dispose);
      final n =
          c.read(oneViewProvider.notifier)
            ..prepareSetup(playerCount: 3)
            ..startTable(fillGuests: true);
      final ids = c.read(oneViewProvider).seats.map((s) => s.playerId).toList();
      final active = index == 3 ? 2 : index;
      for (var i = 0; i < active; i++) {
        n.nextTurn();
      }
      expect(c.read(oneViewProvider).activePlayerId, ids[active]);
      if (index == 3) n.setLife(0, 0);
      n.removeSeat(active);
      expect(
        c.read(oneViewProvider).activePlayerId,
        ids[index == 3 ? 1 : (active + 1) % 3],
      );
    });
  }

  test(
    'appearance survives reindex, save, resume and rejoin into a new chair',
    () async {
      final live = _container();
      addTearDown(live.dispose);
      final n =
          live.read(oneViewProvider.notifier)
            ..prepareSetup(playerCount: 4)
            ..startTable()
            ..claimAsMe(0)
            ..claimFromSitCode(
              seatIndex: 2,
              playerId: 'returning',
              username: 'Alex',
            );
      const color = Color(0xff14b8a6);
      n.setSeatAppearance(2, color: color, visibility: 0.39);
      expect(live.read(oneViewProvider).playHasBegun, isFalse);
      n.adjustLife(2, -4);
      expect(n.removeSeat(1), isTrue);
      final reindexed = live.read(oneViewProvider).seats[1];
      expect(reindexed.seatColor, color);
      expect(reindexed.artVisibility, 0.39);
      n.leaveSeat(1);
      expect(await n.flushSession(), isTrue);
      final resumed = _container();
      addTearDown(resumed.dispose);
      final restored = resumed.read(oneViewProvider.notifier);
      expect(await restored.resumeOrPrepare(), isTrue);
      expect(
        restored.claimFromSitCode(
          seatIndex: 2,
          playerId: 'returning',
          username: 'Alex',
        ),
        isTrue,
      );
      final seat = resumed.read(oneViewProvider).seats[2];
      expect(seat.seatColor, color);
      expect(seat.artVisibility, 0.39);
      expect(seat.life, 36);
      final legacy = seat.toJson()..remove('artVisibility');
      expect(OneViewSeat.fromJson(legacy).artVisibility, 0.24);
      expect(
        OneViewSeat.fromJson({...legacy, 'artVisibility': 2}).artVisibility,
        0.45,
      );
      restored.setSeatAppearance(2, visibility: -1);
      expect(resumed.read(oneViewProvider).seats[2].artVisibility, 0);
      expect(await restored.flushSession(), isTrue);
    },
  );

  test('rejoining preserves each commander and a single reward recipient', () {
    final c = _container();
    addTearDown(c.dispose);
    final n =
        c.read(oneViewProvider.notifier)
          ..prepareSetup(playerCount: 3)
          ..startTable()
          ..claimAsMe(0);
    bool join(int i) =>
        n.claimFromSitCode(seatIndex: i, playerId: 'guest1', username: 'Alex');
    expect(join(1), isTrue);
    n.setCommanderIdentity(
      seatIndex: 1,
      commanderName: 'A',
      partnerCommanderName: 'B',
    );
    n.adjustCommanderDamage(targetSeatIndex: 0, fromSeatIndex: 1, delta: 7);
    n.adjustCommanderDamage(
      targetSeatIndex: 0,
      fromSeatIndex: 1,
      delta: 4,
      fromPartner: true,
    );
    for (final i in [1, 2, 1]) {
      expect(
        n.setCommanderIdentity(
          seatIndex: i,
          commanderName: 'C',
          partnerCommanderName: 'B',
          correction: true,
        ),
        isFalse,
      );
      expect(
        n.setCommanderIdentity(
          seatIndex: i,
          commanderName: 'A',
          partnerCommanderName: 'C',
          correction: true,
        ),
        isFalse,
      );
      n.leaveSeat(i);
      expect(join(3 - i), isTrue);
      final t = c.read(oneViewProvider);
      expect(t.departed, isEmpty);
      expect(
        oneViewXpClaimSeats(oneView: t, localPlayerId: 'local-1'),
        hasLength(1),
      );
      final game =
          oneViewRecordingSnapshots(oneView: t, localPlayerId: 'local-1')!.game;
      expect(game.players, hasLength(2));
      expect(game.players.first.commanderDamage['guest1'], [7, 4]);
    }
  });

  test('optional box failure leaves session usable', () async {
    await Hive.openBox<int>('oneViewXpClaims');
    try {
      expect(
        await OneViewLocalStorage.openOptionalBoxes(),
        contains('oneViewXpClaims'),
      );
      expect(Hive.isBoxOpen('oneViewSession'), isTrue);
    } finally {
      await Hive.box<int>('oneViewXpClaims').close();
      await Hive.box<String>('oneViewPairing').close();
    }
  });

  test(
    'independent receipts survive reopening and unrelated progression',
    () async {
      Hive.registerAdapter(PlayerProfileAdapter());
      Hive.registerAdapter(CommanderStatsAdapter());
      Hive.registerAdapter(PlayerDeckAdapter());
      final p = ProfileRepository();
      final d = DeckRepository();
      await p.init();
      await d.init();
      await p.saveProfile(PlayerProfile(username: 'A', playerId: 'p'));
      await d.save(PlayerDeck(id: 'd', displayName: 'D', commanderName: 'C'));
      Future<void> reward() => p.applyOneViewReward('m:p', 'p', 25, 'C', true);
      await Hive.box<CommanderStats>('commanderStats').close();
      await expectLater(reward(), throwsA(anything));
      await p.init();
      await p.addXp(500);
      await d.recordMatchResult('d', false);
      await reward();
      await d.applyOneViewReward('m:p', 'd', true);
      Future<void> close() async {
        await Hive.box<PlayerProfile>('playerProfile').close();
        await Hive.box<CommanderStats>('commanderStats').close();
        await Hive.box<PlayerDeck>('playerDecks').close();
      }

      await close();
      await p.init();
      await d.init();
      await reward();
      await d.applyOneViewReward('m:p', 'd', true);
      expect(p.getProfile()!.xp, 525);
      expect(p.getProfile()!.totalWins, 1);
      expect(p.getCommanderStats('C')!.wins, 1);
      expect(d.getById('d')!.gamesPlayed, 2);
      await close();
    },
  );

  testWidgets(
    'flipped landscape identity confirmation and keyboard sheet face the seat',
    (tester) async {
      final c = _container();
      addTearDown(c.dispose);
      final n =
          c.read(oneViewProvider.notifier)
            ..persistEnabled = false
            ..prepareSetup(playerCount: 2)
            ..startTable(fillGuests: true)
            ..adjustLife(1, -1);
      n.rotateSeat(1);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            theme: AppTheme.dark(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: Scaffold(
              body: Consumer(
                builder:
                    (context, ref, _) => TextButton(
                      onPressed:
                          () => showOneViewIdentitySheet(context, ref, 1),
                      child: const Text('open'),
                    ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final rotated = find.byWidgetPredicate(
        (w) => w is RotatedBox && w.quarterTurns == 2,
      );
      expect(
        find.ancestor(of: find.byType(AlertDialog), matching: rotated),
        findsOneWidget,
      );
      await tester.tap(find.byType(FilledButton).last);
      await tester.pumpAndSettle();
      final search = find.byKey(const ValueKey('one-view-commander-search'));
      await tester.tap(search);
      tester.view.viewInsets = const FakeViewPadding(bottom: 140);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(find.ancestor(of: search, matching: rotated), findsOneWidget);
      await tester.ensureVisible(search);
      await tester.pumpAndSettle();
      expect(tester.getRect(search).bottom, lessThanOrEqualTo(460));
      expect(tester.takeException(), isNull);
    },
  );
}
