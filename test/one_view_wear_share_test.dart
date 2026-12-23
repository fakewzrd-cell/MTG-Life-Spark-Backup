import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mgt_life_spark/core/game/game_format.dart';
import 'package:mgt_life_spark/core/game/lobby_state.dart';
import 'package:mgt_life_spark/core/one_view/one_view_state.dart';
import 'package:mgt_life_spark/core/one_view/one_view_wear_sync.dart';

OneViewSeat _seat(int index, String id) {
  return OneViewSeat(
    index: index,
    playerId: id,
    username: 'Guest ${index + 1}',
    life: 40,
    seatColor: const Color(0xFF112233),
  );
}

OneViewState _table({
  required bool started,
  String? matchId,
  List<OneViewSeat> seats = const [],
}) {
  return OneViewState(
    started: started,
    matchId: matchId,
    config: const LobbyConfig(format: GameFormat.commander),
    seats: seats,
  );
}

void main() {
  test('sharing stays off until a live table enables it', () {
    final next = reconcileOneViewWearShare(
      saved: const OneViewWearShare(
        sharing: true,
        spectator: true,
        matchId: 'match-old',
        seatIds: ['guest-old'],
      ),
      table: _table(started: false),
    );
    expect(next.sharing, isFalse);
    expect(next.spectator, isFalse);
    expect(next.matchId, isNull);
  });

  test('same match restores table control after restart', () {
    final next = reconcileOneViewWearShare(
      saved: const OneViewWearShare(
        sharing: true,
        matchId: 'match-1',
        seatIds: ['p0', 'p1'],
      ),
      table: _table(
        started: true,
        matchId: 'match-1',
        seats: [_seat(0, 'p0'), _seat(1, 'p1')],
      ),
    );
    expect(next.sharing, isTrue);
    expect(next.spectator, isFalse);
    expect(next.matchId, 'match-1');
  });

  test('legacy share files do not follow a new table with new guest ids', () {
    final next = reconcileOneViewWearShare(
      saved: const OneViewWearShare(
        sharing: true,
        spectator: true,
        seatIds: ['guest-old'],
      ),
      table: _table(
        started: true,
        matchId: 'match-new',
        seats: [_seat(0, 'guest-new-1'), _seat(1, 'guest-new-2')],
      ),
    );
    expect(next.sharing, isFalse);
  });

  test('a new table starts with sharing off', () {
    final next = reconcileOneViewWearShare(
      saved: const OneViewWearShare(
        sharing: true,
        matchId: 'match-old',
        seatIds: ['guest-old'],
      ),
      table: _table(
        started: true,
        matchId: 'match-new',
        seats: [_seat(0, 'guest-new-1'), _seat(1, 'guest-new-2')],
      ),
    );
    expect(next.sharing, isFalse);
    expect(next.spectator, isFalse);
  });

  test('spectator rematch keeps sharing on the same seated players', () {
    final next = reconcileOneViewWearShare(
      saved: const OneViewWearShare(
        sharing: true,
        spectator: true,
        matchId: 'match-1',
        seatIds: ['p0', 'p1'],
      ),
      table: _table(
        started: true,
        matchId: 'match-2',
        seats: [_seat(0, 'p0'), _seat(1, 'p1')],
      ),
    );
    expect(next.sharing, isTrue);
    expect(next.spectator, isTrue);
    expect(next.matchId, 'match-2');
  });

  test('rematch keeps table control sharing', () {
    final next = reconcileOneViewWearShare(
      saved: const OneViewWearShare(
        sharing: true,
        matchId: 'match-1',
        seatIds: ['p0', 'p1'],
      ),
      table: _table(
        started: true,
        matchId: 'match-2',
        seats: [_seat(0, 'p0'), _seat(1, 'p1')],
      ),
    );
    expect(next.sharing, isTrue);
    expect(next.spectator, isFalse);
    expect(next.matchId, 'match-2');
  });
}
