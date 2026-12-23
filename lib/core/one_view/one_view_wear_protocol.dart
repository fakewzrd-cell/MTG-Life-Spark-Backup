import 'one_view_state.dart';

/// Public One View snapshot and watch commands. Never includes decks,
/// claim codes, reward credentials, or private profile fields.
abstract final class OneViewWearProtocol {
  static const version = 1;
  static const allowedCounters = {
    'energy',
    'experience',
    'rad',
    'treasure',
    'blood',
    'clue',
  };
  static const allowedOps = {'life', 'poison', 'counter', 'cmd', 'turn'};

  static Map<String, Object?> snapshot({
    required OneViewState table,
    required int seq,
    required bool sharing,
    required bool spectator,
  }) {
    if (!sharing || !table.started || table.matchId == null) {
      return {
        'v': version,
        'sharing': false,
        'started': false,
        'matchId': null,
        'seq': seq,
        'role': 'spectator',
        'assignedPlayerId': null,
        'trackTurns': false,
        'activePlayerId': null,
        'seats': const <Map<String, Object?>>[],
      };
    }

    return {
      'v': version,
      'sharing': true,
      'started': true,
      'matchId': table.matchId,
      'seq': seq,
      'role': spectator ? 'spectator' : 'player',
      'assignedPlayerId': null,
      'trackTurns': table.trackTurns,
      'activePlayerId': table.trackTurns ? table.activePlayerId : null,
      'startingLife': table.config.startingLife,
      'seats': [
        for (final seat in table.seats)
          if (seat.isClaimed) _publicSeat(table, seat),
      ],
    };
  }

  static Map<String, Object?> _publicSeat(
    OneViewState table,
    OneViewSeat seat,
  ) {
    return {
      'playerId': seat.playerId,
      'name': seat.displayName,
      'life': seat.life,
      'poison': seat.poison,
      'commanderDamageTotal': seat.commanderDamageTotal,
      'eliminated': seat.eliminationReason(table.config) != null,
      'hasPartner': seat.hasPartner,
      'cardArtUrl': _commanderArt(seat),
      'counters': {
        for (final key in allowedCounters)
          if ((seat.extraCounters[key] ?? 0) != 0) key: seat.extraCounters[key],
      },
      'commanderDamageFrom': _damageByPlayer(table, seat.commanderDamageFrom),
      'partnerDamageFrom': _damageByPlayer(table, seat.partnerDamageFrom),
    };
  }

  static String? _commanderArt(OneViewSeat seat) {
    final override = seat.artOverrideUrl?.trim();
    if (override != null && override.isNotEmpty) return override;
    final commander = seat.commanderImageUrl?.trim();
    if (commander != null && commander.isNotEmpty) return commander;
    return null;
  }

  static Map<String, int> _damageByPlayer(
    OneViewState table,
    Map<int, int> bySeat,
  ) {
    final out = <String, int>{};
    bySeat.forEach((index, value) {
      if (index < 0 || index >= table.seats.length) return;
      final id = table.seats[index].playerId;
      if (id == null || id.isEmpty || value == 0) return;
      out[id] = value;
    });
    return out;
  }

  static OneViewWearCommand? parseCommand(Object? raw) {
    if (raw is! Map) return null;
    final map = raw.map((key, value) => MapEntry('$key', value));
    final matchId = map['matchId'] as String?;
    final requestId = map['requestId'] as String?;
    final playerId = map['playerId'] as String?;
    final op = map['op'] as String?;
    final delta = map['delta'];
    if (matchId == null ||
        matchId.isEmpty ||
        requestId == null ||
        requestId.isEmpty ||
        playerId == null ||
        playerId.isEmpty ||
        op == null ||
        !allowedOps.contains(op)) {
      return null;
    }
    if (op != 'turn' && (delta is! int || delta == 0)) {
      return null;
    }
    return OneViewWearCommand(
      matchId: matchId,
      requestId: requestId,
      playerId: playerId,
      op: op,
      delta: op == 'turn' ? 1 : delta as int,
      counter: map['counter'] as String?,
      fromPlayerId: map['fromPlayerId'] as String?,
      partner: map['partner'] == true,
    );
  }

  static String? rejectReason({
    required OneViewState table,
    required bool sharing,
    required bool spectator,
    required OneViewWearCommand command,
    required Set<String> seenRequestIds,
  }) {
    if (!sharing) return 'sharingOff';
    if (!table.started || table.matchId == null) return 'noMatch';
    if (command.matchId != table.matchId) return 'wrongMatch';
    if (seenRequestIds.contains(command.requestId)) return 'duplicate';
    if (spectator) return 'spectator';
    final seatIndex = table.seats.indexWhere(
      (seat) => seat.playerId == command.playerId,
    );
    if (seatIndex < 0) return 'missingSeat';
    if (command.op == 'counter' &&
        (command.counter == null ||
            !allowedCounters.contains(command.counter))) {
      return 'badCounter';
    }
    if (command.op == 'cmd') {
      final from = command.fromPlayerId;
      if (from == null || from == command.playerId) return 'badSource';
      final source = table.seats.indexWhere((seat) => seat.playerId == from);
      if (source < 0) return 'badSource';
      if (command.partner && !table.seats[source].hasPartner) {
        return 'badSource';
      }
    }
    if (command.op == 'turn') {
      if (!table.trackTurns) return 'turnsOff';
      if (table.activePlayerId == null) return 'noActiveTurn';
    }
    return null;
  }
}

class OneViewWearCommand {
  const OneViewWearCommand({
    required this.matchId,
    required this.requestId,
    required this.playerId,
    required this.op,
    required this.delta,
    this.counter,
    this.fromPlayerId,
    this.partner = false,
  });

  final String matchId;
  final String requestId;
  final String playerId;
  final String op;
  final int delta;
  final String? counter;
  final String? fromPlayerId;
  final bool partner;
}
