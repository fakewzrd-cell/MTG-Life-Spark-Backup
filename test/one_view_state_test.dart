import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mgt_life_spark/core/models/player_deck.dart';
import 'package:mgt_life_spark/core/one_view/one_view_layout.dart';
import 'package:mgt_life_spark/core/one_view/one_view_state.dart';
import 'package:mgt_life_spark/core/models/player_profile.dart';
import 'package:mgt_life_spark/core/persistence/providers.dart';

import 'support/test_deck_repository.dart';
import 'support/test_profile_repository.dart';
import 'support/test_settings_repository.dart';

ProviderContainer _container({
  String playerId = 'local-1',
  PlayerProfile? profile,
  List<PlayerDeck> decks = const [],
}) {
  return ProviderContainer(
    overrides: [
      profileRepositoryProvider.overrideWithValue(
        TestProfileRepository(
          profile:
              profile ?? PlayerProfile(username: 'Host', playerId: playerId),
        ),
      ),
      deckRepositoryProvider.overrideWithValue(
        TestDeckRepository(decks: decks),
      ),
      settingsRepositoryProvider.overrideWithValue(TestSettingsRepository()),
    ],
  );
}

PlayerDeck _deck({
  required String id,
  required String commander,
  String? image,
  String? partner,
  String? partnerImage,
}) {
  return PlayerDeck(
    id: id,
    displayName: commander,
    commanderName: commander,
    commanderImageUrl: image,
    partnerCommanderName: partner,
    partnerCommanderImageUrl: partnerImage,
    format: 'commander',
    deckStyleId: 'voltron',
  );
}

void main() {
  test(
    'visual edits retain the deck but changing either commander unlinks it',
    () {
      final deck = _deck(id: 'local', commander: 'Thrasios', partner: 'Tymna');
      final container = _container(decks: [deck]);
      addTearDown(container.dispose);
      final notifier =
          container.read(oneViewProvider.notifier)
            ..prepareSetup(playerCount: 2)
            ..startTable()
            ..claimAsMe(0)
            ..claimFromSitCode(
              seatIndex: 1,
              playerId: 'friend',
              username: 'Alex',
            );
      OneViewSeat local() => container.read(oneViewProvider).seats.first;
      expect(local().selectedDeckId, 'local');
      notifier.setCommanderVisual(
        seatIndex: 0,
        name: 'Island',
        imageUrl: 'island',
      );
      notifier.setCommanderIdentity(
        seatIndex: 0,
        commanderName: 'Thrasios',
        partnerCommanderName: 'Tymna',
      );
      expect(local().selectedDeckId, 'local');
      notifier.setCommanderIdentity(
        seatIndex: 0,
        commanderName: 'Thrasios',
        partnerCommanderName: 'Tana',
      );
      expect(local().selectedDeckId, isNull);
      expect(local().cardArtUrl, 'island');
      notifier.applyDeck(seatIndex: 0, deck: deck);
      notifier.setCommanderIdentity(
        seatIndex: 0,
        commanderName: 'Kraum',
        partnerCommanderName: 'Tymna',
      );
      expect(local().selectedDeckId, isNull);
      notifier.setCommanderIdentity(
        seatIndex: 1,
        commanderName: 'Alex’s commander',
      );
      notifier.applyDeck(seatIndex: 1, deck: deck);
      notifier.clearDeck(1);
      expect(
        container.read(oneViewProvider).seats[1].commanderName,
        'Alex’s commander',
      );
      expect(
        notifier.setCommanderIdentity(
          seatIndex: 1,
          partnerCommanderName: 'Tymna',
        ),
        isFalse,
      );
    },
  );

  test('startTable seeds empty seats from player count', () {
    final container = _container();
    addTearDown(container.dispose);

    final notifier = container.read(oneViewProvider.notifier);
    notifier.prepareSetup(playerCount: 4);
    notifier.setStartingLife(40);
    notifier.startTable();

    final state = container.read(oneViewProvider);
    expect(state.started, isTrue);
    expect(state.seats, hasLength(4));
    expect(state.seats.every((s) => s.isEmpty), isTrue);
    expect(state.seats.every((s) => s.life == 40), isTrue);
  });

  test('claimAsMe then second seat with same profile is blocked', () {
    final container = _container();
    addTearDown(container.dispose);

    final notifier = container.read(oneViewProvider.notifier);
    notifier.prepareSetup(playerCount: 2);
    notifier.startTable();

    expect(notifier.claimAsMe(0), isTrue);
    expect(notifier.claimAsMe(1), isFalse);
    expect(container.read(oneViewProvider).seats[0].username, 'Host');
  });

  test(
    'sitting as yourself uses the deck commander, then the profile photo',
    () {
      final withDeck = _container(
        profile: PlayerProfile(
          username: 'Host',
          playerId: 'local-1',
          profileAvatarImageUrl: 'https://example.com/face.png',
        ),
        decks: [
          _deck(
            id: 'deck-1',
            commander: 'Atraxa',
            image: 'https://example.com/atraxa.jpg',
          ),
        ],
      );
      addTearDown(withDeck.dispose);
      final decked = withDeck.read(oneViewProvider.notifier);
      decked.prepareSetup(playerCount: 1);
      decked.startTable();
      expect(decked.claimAsMe(0), isTrue);
      final seated = withDeck.read(oneViewProvider).seats[0];
      expect(seated.selectedDeckId, 'deck-1');
      expect(seated.commanderName, 'Atraxa');
      expect(seated.cardArtUrl, 'https://example.com/atraxa.jpg');

      final photoOnly = _container(
        profile: PlayerProfile(
          username: 'Host',
          playerId: 'local-1',
          profileAvatarImageUrl: 'https://example.com/face.png',
          selectedCommanderName: 'Atraxa',
          selectedCommanderImageUrl: 'https://example.com/atraxa.jpg',
        ),
      );
      addTearDown(photoOnly.dispose);
      final plain = photoOnly.read(oneViewProvider.notifier);
      plain.prepareSetup(playerCount: 1);
      plain.startTable();
      expect(plain.claimAsMe(0), isTrue);
      final face = photoOnly.read(oneViewProvider).seats[0];
      expect(face.selectedDeckId, isNull);
      expect(face.commanderImageUrl, 'https://example.com/atraxa.jpg');
      expect(face.cardArtUrl, 'https://example.com/atraxa.jpg');

      final avatarOnly = _container(
        profile: PlayerProfile(
          username: 'Host',
          playerId: 'local-1',
          profileAvatarImageUrl: 'https://example.com/face.png',
        ),
      );
      addTearDown(avatarOnly.dispose);
      final avatarNotifier = avatarOnly.read(oneViewProvider.notifier);
      avatarNotifier.prepareSetup(playerCount: 1);
      avatarNotifier.startTable();
      expect(avatarNotifier.claimAsMe(0), isTrue);
      final avatarSeat = avatarOnly.read(oneViewProvider).seats[0];
      expect(avatarSeat.commanderImageUrl, isNull);
      expect(avatarSeat.cardArtUrl, 'https://example.com/face.png');
    },
  );

  test(
    'a scanned profile keeps its own photo and does not take a local deck',
    () {
      final container = _container(
        decks: [
          _deck(
            id: 'deck-1',
            commander: 'Atraxa',
            image: 'https://example.com/atraxa.jpg',
          ),
        ],
      );
      addTearDown(container.dispose);
      final notifier = container.read(oneViewProvider.notifier);
      notifier.prepareSetup(playerCount: 2);
      notifier.startTable();

      expect(
        notifier.claimFromSitCode(
          seatIndex: 0,
          playerId: 'friend-2',
          username: 'Nissa',
          avatarUrl: 'https://example.com/nissa.png',
        ),
        isTrue,
      );
      final friend = container.read(oneViewProvider).seats[0];
      expect(friend.selectedDeckId, isNull);
      expect(friend.commanderImageUrl, isNull);
      expect(friend.cardArtUrl, 'https://example.com/nissa.png');

      expect(
        notifier.claimFromSitCode(
          seatIndex: 1,
          playerId: 'local-1',
          username: 'Host',
          avatarUrl: 'https://example.com/face.png',
        ),
        isTrue,
      );
      final mine = container.read(oneViewProvider).seats[1];
      expect(mine.selectedDeckId, 'deck-1');
      expect(mine.cardArtUrl, 'https://example.com/atraxa.jpg');
    },
  );

  test('guests skip deck identity fields', () {
    final container = _container();
    addTearDown(container.dispose);

    final notifier = container.read(oneViewProvider.notifier);
    notifier.prepareSetup(playerCount: 1);
    notifier.startTable();
    expect(notifier.claimAsGuest(0, name: 'Bob'), isTrue);
    final seat = container.read(oneViewProvider).seats[0];
    expect(seat.isGuest, isTrue);
    expect(seat.username, 'Bob');
    expect(seat.selectedDeckId, isNull);
  });

  test(
    'a guest can set decorative art without changing commander identity',
    () {
      final container = _container();
      addTearDown(container.dispose);

      final notifier = container.read(oneViewProvider.notifier);
      notifier.prepareSetup(playerCount: 1);
      notifier.startTable();
      notifier.claimAsGuest(0, name: 'Bob');
      notifier.setCommanderVisual(
        seatIndex: 0,
        name: 'Forest',
        imageUrl: 'https://example.com/forest.jpg',
        colorIdentity: const ['G'],
      );

      final seat = container.read(oneViewProvider).seats[0];
      expect(seat.isGuest, isTrue);
      expect(seat.selectedDeckId, isNull);
      expect(seat.commanderName, isNull);
      expect(seat.commanderIdentity, isNull);
      expect(seat.cardArtUrl, 'https://example.com/forest.jpg');

      notifier.clearCommanderVisual(0);
      final cleared = container.read(oneViewProvider).seats[0];
      expect(cleared.commanderName, isNull);
      expect(cleared.cardArtUrl, isNull);
      expect(cleared.username, 'Bob');
    },
  );

  test('startTable picks the default sitting layout for the count', () {
    final container = _container();
    addTearDown(container.dispose);

    final notifier = container.read(oneViewProvider.notifier);
    notifier.prepareSetup(playerCount: 4);
    notifier.startTable();
    expect(container.read(oneViewProvider).layout, OneViewSeatLayout.grid2x2);

    notifier.setLayout(OneViewSeatLayout.oneOverThree);
    expect(
      container.read(oneViewProvider).layout,
      OneViewSeatLayout.oneOverThree,
    );
    notifier.setLayout(OneViewSeatLayout.sideBySide);
    expect(
      container.read(oneViewProvider).layout,
      OneViewSeatLayout.oneOverThree,
    );
  });

  test('adding a seat drops a layout that no longer fits', () {
    final container = _container();
    addTearDown(container.dispose);

    final notifier = container.read(oneViewProvider.notifier);
    notifier.prepareSetup(playerCount: 2);
    notifier.startTable();
    notifier.setLayout(OneViewSeatLayout.sideBySide);
    notifier.addSeats(1);

    final state = container.read(oneViewProvider);
    expect(state.seats, hasLength(3));
    expect(state.layout, OneViewSeatLayout.oneOverTwo);
  });

  test('rename updates seat nicknames without changing the profile', () async {
    final container = _container();
    addTearDown(container.dispose);
    final notifier = container.read(oneViewProvider.notifier);
    final profiles =
        container.read(profileRepositoryProvider) as TestProfileRepository;
    notifier.prepareSetup(playerCount: 2);
    notifier.startTable();
    expect(notifier.claimAsMe(0), isTrue);
    expect(notifier.claimAsGuest(1, name: 'Nissa'), isTrue);

    await notifier.renameSeat(0, 'Ada');
    expect(container.read(oneViewProvider).seats[0].username, 'Ada');
    expect(profiles.profile!.username, 'Host');
    expect(profiles.saveCount, 0);

    await notifier.renameSeat(1, '   ');
    expect(container.read(oneViewProvider).seats[1].username, 'Nissa');
    expect(profiles.saveCount, 0);

    await notifier.renameSeat(1, 'Jace');
    expect(container.read(oneViewProvider).seats[1].username, 'Jace');
    expect(profiles.profile!.username, 'Host');
    expect(profiles.saveCount, 0);
  });

  test('commander damage only changes life by the applied counter delta', () {
    final container = _container();
    addTearDown(container.dispose);
    final notifier = container.read(oneViewProvider.notifier);
    notifier.prepareSetup(playerCount: 2);
    notifier.startTable();
    notifier.claimAsGuest(0, name: 'A');
    notifier.claimAsGuest(1, name: 'B');
    OneViewSeat target() => container.read(oneViewProvider).seats[1];
    notifier.adjustCommanderDamage(
      targetSeatIndex: 1,
      fromSeatIndex: 0,
      delta: -1,
    );
    expect(target().life, 40);
    notifier.adjustCommanderDamage(
      targetSeatIndex: 1,
      fromSeatIndex: 0,
      delta: 5,
    );
    expect(target().life, 35);
    notifier.adjustCommanderDamage(
      targetSeatIndex: 1,
      fromSeatIndex: 0,
      delta: -10,
    );
    expect(target().life, 40);
    expect(target().commanderDamageFrom, isEmpty);
  });

  test(
    'clearing a mistaken seat removes outgoing damage and undo restores identity',
    () {
      final container = _container();
      addTearDown(container.dispose);
      final notifier = container.read(oneViewProvider.notifier);
      notifier.prepareSetup(playerCount: 2);
      notifier.startTable();
      notifier.claimAsGuest(0, name: 'A');
      notifier.claimAsGuest(1, name: 'B');
      notifier.adjustCommanderDamage(
        targetSeatIndex: 1,
        fromSeatIndex: 0,
        delta: 7,
      );
      notifier.clearSeat(0);
      expect(
        container.read(oneViewProvider).seats[1].commanderDamageFrom,
        isEmpty,
      );
      expect(container.read(oneViewProvider).seats[1].life, 33);
      notifier.undo();
      expect(container.read(oneViewProvider).seats[0].displayName, 'A');
      expect(
        container.read(oneViewProvider).seats[1].commanderDamageFrom[0],
        7,
      );
      notifier.clearSeat(0);
      notifier.claimAsGuest(0, name: 'C');
      expect(
        container.read(oneViewProvider).seats[1].commanderDamageFrom,
        isEmpty,
      );
    },
  );

  test(
    'leaving a match keeps departed commander damage so opponents stay down',
    () {
      final container = _container();
      addTearDown(container.dispose);
      final notifier = container.read(oneViewProvider.notifier);
      notifier.prepareSetup(playerCount: 2);
      notifier.startTable();
      notifier.claimAsGuest(0, name: 'A');
      notifier.claimAsGuest(1, name: 'B');
      notifier.updateConfig(
        container
            .read(oneViewProvider)
            .config
            .copyWith(commanderDamageReducesLife: false),
      );
      notifier.adjustCommanderDamage(
        targetSeatIndex: 1,
        fromSeatIndex: 0,
        delta: 21,
      );
      final departedId = container.read(oneViewProvider).seats[0].playerId!;
      notifier.leaveSeat(0);
      final table = container.read(oneViewProvider);
      expect(table.seats[0].isEmpty, isTrue);
      expect(table.departed.single.playerId, departedId);
      expect(table.seats[1].departedCommanderDamageFrom[departedId], 21);
      expect(table.seats[1].eliminationReason(table.config), 'commanderDamage');
      notifier.claimAsGuest(0, name: 'C');
      expect(
        container
            .read(oneViewProvider)
            .seats[1]
            .eliminationReason(container.read(oneViewProvider).config),
        'commanderDamage',
      );
    },
  );

  test('Auto-KO checks each source and correcting life revives a seat', () {
    final container = _container();
    addTearDown(container.dispose);
    final notifier = container.read(oneViewProvider.notifier);
    notifier.prepareSetup(playerCount: 3);
    notifier.startTable();
    for (var i = 0; i < 3; i++) {
      notifier.claimAsGuest(i, name: 'Player $i');
    }
    notifier.updateConfig(
      container
          .read(oneViewProvider)
          .config
          .copyWith(commanderDamageReducesLife: false),
    );
    OneViewState table() => container.read(oneViewProvider);
    notifier.adjustCommanderDamage(
      targetSeatIndex: 2,
      fromSeatIndex: 0,
      delta: 11,
    );
    notifier.adjustCommanderDamage(
      targetSeatIndex: 2,
      fromSeatIndex: 1,
      delta: 10,
    );
    expect(table().seats[2].eliminationReason(table().config), isNull);
    notifier.adjustCommanderDamage(
      targetSeatIndex: 2,
      fromSeatIndex: 0,
      delta: 10,
    );
    expect(
      table().seats[2].eliminationReason(table().config),
      'commanderDamage',
    );
    notifier.undo();
    expect(table().seats[2].eliminationReason(table().config), isNull);
    notifier.adjustPoison(2, 10);
    expect(table().seats[2].eliminationReason(table().config), 'poison');
  });

  test('session round trip retains seats, turn, layout and match ID', () {
    final container = _container();
    addTearDown(container.dispose);
    final notifier = container.read(oneViewProvider.notifier);
    notifier.prepareSetup(playerCount: 2);
    notifier.startTable();
    notifier.claimAsGuest(0, name: 'A');
    notifier.claimAsGuest(1, name: 'B');
    notifier.adjustLife(1, -4);
    notifier.nextTurn();
    final original = container.read(oneViewProvider);
    final restored = OneViewState.fromJson(original.toJson());
    expect(restored.matchId, original.matchId);
    expect(restored.activePlayerId, original.activePlayerId);
    expect(restored.turnStartedAt, original.turnStartedAt);
    expect(restored.layout, original.layout);
    expect(restored.seats[1].life, 36);
    notifier.adjustLife(1, -36);
    expect(
      container.read(oneViewProvider).activePlayerId,
      original.seats[0].playerId,
    );
  });

  test('decorative art preserves an assigned deck commander', () {
    final container = _container(
      decks: [
        _deck(
          id: 'deck-1',
          commander: 'Atraxa',
          image: 'https://example.com/atraxa.jpg',
        ),
      ],
    );
    addTearDown(container.dispose);
    final notifier = container.read(oneViewProvider.notifier);
    notifier.prepareSetup(playerCount: 1);
    notifier.startTable();
    notifier.claimAsMe(0);
    notifier.setCommanderVisual(
      seatIndex: 0,
      name: 'Forest',
      imageUrl: 'https://example.com/forest.jpg',
    );
    final seat = container.read(oneViewProvider).seats.single;
    expect(seat.commanderName, 'Atraxa');
    expect(seat.selectedDeckId, 'deck-1');
    expect(seat.cardArtUrl, 'https://example.com/forest.jpg');
    notifier.clearCommanderVisual(0);
    expect(
      container.read(oneViewProvider).seats.single.cardArtUrl,
      'https://example.com/atraxa.jpg',
    );
  });
  test('quick guests, rotation and secondary counters remain recoverable', () {
    final container = _container();
    addTearDown(container.dispose);
    final notifier = container.read(oneViewProvider.notifier);
    notifier.prepareSetup(playerCount: 4);
    notifier.startTable(fillGuests: true);
    expect(
      container.read(oneViewProvider).seats.every((seat) => seat.isGuest),
      isTrue,
    );
    notifier.rotateSeat(0);
    notifier.adjustExtraCounter(0, 'energy', 5);
    final restored = OneViewState.fromJson(
      container.read(oneViewProvider).toJson(),
    );
    expect(restored.seats.first.flipped, isTrue);
    expect(restored.seats.first.extraCounters['energy'], 5);
    notifier.undo();
    expect(container.read(oneViewProvider).seats.first.extraCounters, isEmpty);
  });

  test('partner decks keep both commander identities and separate damage', () {
    final container = _container(
      decks: [
        _deck(
          id: 'partners',
          commander: 'Thrasios',
          image: 'https://example.com/thrasios.jpg',
          partner: 'Tymna',
          partnerImage: 'https://example.com/tymna.jpg',
        ),
      ],
    );
    addTearDown(container.dispose);
    final notifier = container.read(oneViewProvider.notifier);
    notifier.prepareSetup(playerCount: 2);
    notifier.startTable();
    expect(notifier.claimAsMe(0), isTrue);
    expect(notifier.claimAsGuest(1, name: 'Nissa'), isTrue);

    final host = container.read(oneViewProvider).seats[0];
    expect(host.commanderName, 'Thrasios');
    expect(host.partnerCommanderName, 'Tymna');
    expect(host.commanderIdentity, 'Thrasios // Tymna');
    expect(host.hasPartner, isTrue);

    notifier.setCommanderVisual(
      seatIndex: 0,
      name: 'Forest',
      imageUrl: 'https://example.com/forest.jpg',
    );
    final painted = container.read(oneViewProvider).seats[0];
    expect(painted.commanderIdentity, 'Thrasios // Tymna');
    expect(painted.cardArtUrl, 'https://example.com/forest.jpg');

    notifier.updateConfig(
      container
          .read(oneViewProvider)
          .config
          .copyWith(commanderDamageReducesLife: false),
    );
    notifier.adjustCommanderDamage(
      targetSeatIndex: 1,
      fromSeatIndex: 0,
      delta: 11,
    );
    notifier.adjustCommanderDamage(
      targetSeatIndex: 1,
      fromSeatIndex: 0,
      delta: 11,
      fromPartner: true,
    );
    var table = container.read(oneViewProvider);
    expect(table.seats[1].eliminationReason(table.config), isNull);
    notifier.adjustCommanderDamage(
      targetSeatIndex: 1,
      fromSeatIndex: 0,
      delta: 10,
      fromPartner: true,
    );
    table = container.read(oneViewProvider);
    expect(table.seats[1].commanderDamageFrom[0], 11);
    expect(table.seats[1].partnerDamageFrom[0], 21);
    expect(table.seats[1].eliminationReason(table.config), 'commanderDamage');

    final restored = OneViewState.fromJson(table.toJson());
    expect(restored.seats[0].partnerCommanderName, 'Tymna');
    expect(restored.seats[1].partnerDamageFrom[0], 21);
  });

  test('unsupported One View modes stay off after config updates', () {
    final container = _container();
    addTearDown(container.dispose);
    final notifier = container.read(oneViewProvider.notifier);
    notifier.prepareSetup(playerCount: 4);
    notifier.updateConfig(
      container
          .read(oneViewProvider)
          .config
          .copyWith(
            planechaseEnabled: true,
            archenemyEnabled: true,
            bountyEnabled: true,
          ),
    );
    final config = container.read(oneViewProvider).config;
    expect(config.planechaseEnabled, isFalse);
    expect(config.archenemyEnabled, isFalse);
    expect(config.bountyEnabled, isFalse);
  });
}
