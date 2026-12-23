import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mgt_life_spark/core/game/game_format.dart';
import 'package:mgt_life_spark/core/game/lobby_state.dart';
import 'package:mgt_life_spark/core/one_view/one_view_state.dart';
import 'package:mgt_life_spark/core/one_view/one_view_wear_protocol.dart';

OneViewSeat _seat({
  required int index,
  required String id,
  required String name,
  int life = 40,
  int poison = 0,
  Map<int, int> commanderDamageFrom = const {},
  Map<String, int> extraCounters = const {},
  String? partner,
  String? commanderImageUrl,
  String? avatarUrl,
}) {
  return OneViewSeat(
    index: index,
    playerId: id,
    username: name,
    life: life,
    poison: poison,
    commanderDamageFrom: commanderDamageFrom,
    extraCounters: extraCounters,
    partnerCommanderName: partner,
    commanderImageUrl: commanderImageUrl,
    avatarUrl: avatarUrl,
    seatColor: const Color(0xFF112233),
  );
}

OneViewState _table({
  bool started = true,
  bool trackTurns = false,
  String? activePlayerId,
  List<OneViewSeat>? seats,
}) {
  return OneViewState(
    started: started,
    matchId: started ? 'match-1' : null,
    trackTurns: trackTurns,
    activePlayerId: activePlayerId,
    config: const LobbyConfig(format: GameFormat.commander),
    seats:
        seats ??
        [
          _seat(
            index: 0,
            id: 'p0',
            name: 'Host',
            extraCounters: {'treasure': 2},
          ),
          _seat(
            index: 1,
            id: 'p1',
            name: 'Alex',
            commanderDamageFrom: {0: 4},
            partner: 'Tymna',
          ),
        ],
  );
}

void main() {
  test(
    'public snapshot omits private seat fields and stays off by default',
    () {
      final hidden = OneViewWearProtocol.snapshot(
        table: _table(),
        seq: 1,
        sharing: false,
        spectator: false,
      );
      expect(hidden['sharing'], isFalse);
      expect(hidden['seats'], isEmpty);
      expect(hidden['trackTurns'], isFalse);

      final open = OneViewWearProtocol.snapshot(
        table: _table(trackTurns: true),
        seq: 2,
        sharing: true,
        spectator: false,
      );
      expect(open['role'], 'player');
      expect(open['trackTurns'], isTrue);
      expect(open['activePlayerId'], isNull);
      final seats = open['seats']! as List;
      expect(seats, hasLength(2));
      final first = seats.first as Map;
      expect(first.containsKey('selectedDeckId'), isFalse);
      expect(first.containsKey('avatarUrl'), isFalse);
      expect(first['cardArtUrl'], isNull);
      expect(open['startingLife'], 40);
      expect(first['counters'], {'treasure': 2});
      final second = seats[1] as Map;
      expect(second['commanderDamageFrom'], {'p0': 4});
    },
  );

  test('public snapshot can include commander art and still omits avatars', () {
    final open = OneViewWearProtocol.snapshot(
      table: _table(
        seats: [
          _seat(
            index: 0,
            id: 'p0',
            name: 'Host',
            commanderImageUrl: 'https://cards.example/atraxa.jpg',
            avatarUrl: 'https://example.com/face.png',
          ),
        ],
      ),
      seq: 3,
      sharing: true,
      spectator: false,
    );
    final first = (open['seats']! as List).first as Map;
    expect(first['cardArtUrl'], 'https://cards.example/atraxa.jpg');
    expect(first.containsKey('avatarUrl'), isFalse);
    expect(first.containsKey('selectedDeckId'), isFalse);
  });

  test('spectator commands are rejected and any seated player can be edited', () {
    final table = _table();
    final hostLife =
        OneViewWearProtocol.parseCommand({
          'matchId': 'match-1',
          'requestId': 'r1',
          'playerId': 'p0',
          'op': 'life',
          'delta': -1,
        })!;
    final guestLife =
        OneViewWearProtocol.parseCommand({
          'matchId': 'match-1',
          'requestId': 'r5',
          'playerId': 'p1',
          'op': 'life',
          'delta': -1,
        })!;
    expect(
      OneViewWearProtocol.rejectReason(
        table: table,
        sharing: true,
        spectator: true,
        command: hostLife,
        seenRequestIds: {},
      ),
      'spectator',
    );
    expect(
      OneViewWearProtocol.rejectReason(
        table: table,
        sharing: true,
        spectator: false,
        command: guestLife,
        seenRequestIds: {},
      ),
      isNull,
    );
    expect(
      OneViewWearProtocol.rejectReason(
        table: table,
        sharing: true,
        spectator: false,
        command: hostLife,
        seenRequestIds: {'r1'},
      ),
      'duplicate',
    );
  });

  test('table life command is accepted and attacks are not a watch op', () {
    final command = OneViewWearProtocol.parseCommand({
      'matchId': 'match-1',
      'requestId': 'r2',
      'playerId': 'p0',
      'op': 'life',
      'delta': -1,
    });
    expect(command, isNotNull);
    expect(
      OneViewWearProtocol.rejectReason(
        table: _table(),
        sharing: true,
        spectator: false,
        command: command!,
        seenRequestIds: {},
      ),
      isNull,
    );
    expect(
      OneViewWearProtocol.parseCommand({
        'matchId': 'match-1',
        'requestId': 'r3',
        'playerId': 'p0',
        'op': 'attack',
        'delta': 3,
      }),
      isNull,
    );
  });

  test('end turn is accepted for the table watch while turns are on', () {
    final command = OneViewWearProtocol.parseCommand({
      'matchId': 'match-1',
      'requestId': 'r4',
      'playerId': 'p0',
      'op': 'turn',
    });
    expect(command, isNotNull);
    expect(command!.op, 'turn');

    expect(
      OneViewWearProtocol.rejectReason(
        table: _table(trackTurns: false, activePlayerId: 'p0'),
        sharing: true,
        spectator: false,
        command: command,
        seenRequestIds: {},
      ),
      'turnsOff',
    );
    expect(
      OneViewWearProtocol.rejectReason(
        table: _table(trackTurns: true, activePlayerId: 'p1'),
        sharing: true,
        spectator: false,
        command: command,
        seenRequestIds: {},
      ),
      isNull,
    );
    expect(
      OneViewWearProtocol.rejectReason(
        table: _table(trackTurns: true, activePlayerId: 'p0'),
        sharing: true,
        spectator: true,
        command: command,
        seenRequestIds: {},
      ),
      'spectator',
    );
    expect(
      OneViewWearProtocol.rejectReason(
        table: _table(trackTurns: true, activePlayerId: 'p0'),
        sharing: true,
        spectator: false,
        command: command,
        seenRequestIds: {},
      ),
      isNull,
    );

    final open = OneViewWearProtocol.snapshot(
      table: _table(trackTurns: true, activePlayerId: 'p0'),
      seq: 4,
      sharing: true,
      spectator: false,
    );
    expect(open['activePlayerId'], 'p0');
  });
}
