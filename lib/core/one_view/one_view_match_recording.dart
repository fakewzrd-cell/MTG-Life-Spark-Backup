import 'dart:convert';

import 'package:flutter/material.dart';

import '../models/match_record.dart';
import '../game/game_format.dart';
import '../game/game_state.dart';
import '../game/lobby_state.dart';
import '../game/player_game_state.dart';
import '../game/progression_service.dart';
import '../models/player_slot.dart';
import 'one_view_state.dart';

Map<String, List<int>> _damageByPlayer(OneViewState oneView, OneViewSeat? s) {
  if (s == null) return {};
  final cmdDmg = <String, List<int>>{};
  final sources = {...s.commanderDamageFrom.keys, ...s.partnerDamageFrom.keys};
  for (final fromIndex in sources) {
    if (fromIndex < 0 || fromIndex >= oneView.seats.length) continue;
    final from = oneView.seats[fromIndex];
    if (!from.isClaimed || from.playerId == null) continue;
    cmdDmg[from.playerId!] = [
      s.commanderDamageFrom[fromIndex] ?? 0,
      s.partnerDamageFrom[fromIndex] ?? 0,
    ];
  }
  final departedIds = {
    ...s.departedCommanderDamageFrom.keys,
    ...s.departedPartnerDamageFrom.keys,
  };
  for (final fromId in departedIds) {
    cmdDmg[fromId] = [
      s.departedCommanderDamageFrom[fromId] ?? 0,
      s.departedPartnerDamageFrom[fromId] ?? 0,
    ];
  }
  return cmdDmg;
}

/// Builds lobby + game snapshots from One View for on-device match recording.
///
/// [winnerPlayerId] comes from the optional end-table winner picker (null = none).
({LobbyState lobby, GameState game})? oneViewRecordingSnapshots({
  required OneViewState oneView,
  required String? localPlayerId,
  String? winnerPlayerId,
}) {
  oneView.validateParticipants();
  final claimed = oneView.seats.where((s) => s.isClaimed).toList();
  if (claimed.isEmpty) return null;

  final players = <PlayerGameState>[
    ...claimed.map((s) {
      return PlayerGameState(
        playerId: s.playerId!,
        username: s.displayName,
        playerColor: s.seatColor,
        commanderName: s.commanderName,
        commanderImageUrl: s.commanderImageUrl,
        partnerCommanderName: s.partnerCommanderName,
        partnerCommanderImageUrl: s.partnerCommanderImageUrl,
        hasPartner: s.hasPartner,
        commanderColorIdentity: s.commanderColorIdentity,
        selectedDeckId: s.isGuest ? null : s.selectedDeckId,
        life: s.life,
        poison: s.poison,
        isEliminated: s.eliminationReason(oneView.config) != null,
        eliminationReason: s.eliminationReason(oneView.config),
        commanderDamage: _damageByPlayer(oneView, s),
      );
    }),
    for (final player in oneView.departed)
      PlayerGameState(
        playerId: player.playerId,
        username: player.username,
        playerColor: Colors.grey,
        commanderName: player.commanderName,
        partnerCommanderName: player.partnerCommanderName,
        hasPartner: player.hasPartner,
        commanderDamage: _damageByPlayer(oneView, player.snapshot),
        life: 0,
        isEliminated: true,
        eliminationReason: 'concede',
      ),
  ];

  final slots =
      claimed
          .map(
            (s) => PlayerSlot(
              playerId: s.playerId!,
              username: s.displayName,
              playerColor: s.seatColor,
              commanderName: s.commanderName,
              commanderImageUrl: s.commanderImageUrl,
              partnerCommanderName: s.partnerCommanderName,
              partnerCommanderImageUrl: s.partnerCommanderImageUrl,
              hasPartner: s.hasPartner,
              commanderColorIdentity: s.commanderColorIdentity,
              selectedDeckId: s.isGuest ? null : s.selectedDeckId,
              isReady: true,
            ),
          )
          .toList();

  final localId = localPlayerId ?? '';
  final localSeated = players.any((p) => p.playerId == localId);

  final teamAssignments = <String, int>{
    for (final s in claimed)
      if (oneView.config.teamsEnabled && s.teamIndex > 0)
        s.playerId!: s.teamIndex,
  };

  final lobby = LobbyState(
    players: slots,
    config: oneView.config,
    isHost: true,
    isGameStarted: true,
  );

  final resolvedWinner =
      (winnerPlayerId != null &&
              players.any((p) => p.playerId == winnerPlayerId))
          ? winnerPlayerId
          : null;

  final game = GameState(
    players: players,
    turnOrder: players.map((p) => p.playerId).toList(),
    activePlayerIndex: players
        .indexWhere((p) => p.playerId == oneView.activePlayerId)
        .clamp(0, players.length - 1),
    alliancesEnabled: oneView.config.alliancesEnabled,
    teamsEnabled: oneView.config.teamsEnabled || teamAssignments.isNotEmpty,
    isHost: true,
    localPlayerId: localSeated ? localId : '',
    teamAssignments: teamAssignments,
    gameStartTime: oneView.startTime ?? DateTime.now(),
    gameOver: true,
    winnerPlayerId: resolvedWinner,
    autoKoFromLife: oneView.config.autoKoFromLife,
    autoKoFromPoison: oneView.config.autoKoFromPoison,
    autoKoFromCommanderDamage: oneView.config.autoKoFromCommanderDamage,
    commanderDamageReducesLife: oneView.config.commanderDamageReducesLife,
    turnTimeLimitSeconds: oneView.config.turnTimeLimitSeconds,
    trackTurnDuration: oneView.config.trackTurnDuration,
    phasesEnabled: oneView.config.phasesEnabled,
    planechaseEnabled: oneView.config.planechaseEnabled,
    archenemyEnabled: oneView.config.archenemyEnabled,
    bountyEnabled: oneView.config.bountyEnabled,
  );

  return (lobby: lobby, game: game);
}

/// Non-guest sit-code seats that need an XP claim QR (everyone except local).
List<OneViewSeat> oneViewXpClaimSeats({
  required OneViewState oneView,
  required String? localPlayerId,
}) {
  oneView.validateParticipants();
  final local = localPlayerId ?? '';
  return [
    ...oneView.seats.where(
      (s) =>
          s.isClaimed &&
          !s.isGuest &&
          s.playerId != null &&
          s.playerId != local,
    ),
  ];
}

/// Departed sit-code players who still need a claim QR.
List<OneViewDepartedPlayer> oneViewXpClaimDeparted({
  required OneViewState oneView,
  required String? localPlayerId,
}) {
  oneView.validateParticipants();
  final local = localPlayerId ?? '';
  return oneView.departed
      .where((p) => !p.isGuest && p.playerId != local)
      .toList();
}

/// Whether [ProgressionService.recordMatch] can award XP for this table.
bool oneViewCanAwardProgression(GameState game) =>
    matchAwardsProgression(game) && game.localPlayerId.isNotEmpty;

/// Neutral/host-only history does not update win/loss or deck statistics.
MatchRecord oneViewNeutralRecord({
  required OneViewState table,
  required String matchId,
  required String? localId,
  required String? winnerId,
}) {
  table.validateParticipants();
  final seats = [...table.seats.where((s) => s.isClaimed)];
  final localSeat = seats.where((s) => s.playerId == localId).firstOrNull;
  final localDeparted =
      table.departed.where((player) => player.playerId == localId).firstOrNull;
  final departedNames = [
    for (final player in table.departed)
      if (player.playerId != localId) player.username,
  ];
  final elapsed = DateTime.now()
      .difference(table.startTime ?? DateTime.now())
      .inSeconds
      .clamp(0, 1 << 30);
  final participants = [
    for (final seat in seats)
      {
        ...MatchParticipantSnapshot(
          playerId: seat.playerId!,
          username: seat.displayName,
          commanderName: seat.commanderIdentity ?? seat.commanderName,
          commanderImageUrl: seat.commanderImageUrl,
          teamIndex: table.config.teamsEnabled ? seat.teamIndex : 0,
          finalLife: seat.life,
          isWinner: winnerId != null && seat.playerId == winnerId,
          placementRank: winnerId != null && seat.playerId == winnerId ? 1 : 0,
        ).toJson(),
        'partnerCommanderName': seat.partnerCommanderName,
        'commanderDamage': _damageByPlayer(table, seat),
      },
    for (final player in table.departed)
      {
        ...MatchParticipantSnapshot(
          playerId: player.playerId,
          username: player.username,
          commanderName: player.commanderName,
          commanderImageUrl: null,
          teamIndex: 0,
          finalLife: 0,
          isWinner: winnerId != null && player.playerId == winnerId,
          placementRank:
              winnerId != null && player.playerId == winnerId ? 1 : 0,
        ).toJson(),
        'partnerCommanderName': player.partnerCommanderName,
        'commanderDamage': _damageByPlayer(table, player.snapshot),
      },
  ];
  return MatchRecord(
    matchId: matchId,
    date: DateTime.now(),
    commanderName:
        localSeat?.commanderIdentity ??
        localSeat?.commanderName ??
        localDeparted?.commanderName ??
        'Unknown',
    partnerCommanderName:
        localSeat?.partnerCommanderName ?? localDeparted?.partnerCommanderName,
    opponentNames: [
      ...seats.where((s) => s.playerId != localId).map((s) => s.displayName),
      ...departedNames,
    ],
    result:
        localSeat == null && localDeparted == null ? 'hosted' : 'unresolved',
    eliminationReason:
        localSeat?.eliminationReason(table.config) ??
        (localDeparted != null ? 'concede' : 'survived'),
    format: table.config.format.displayName,
    durationMinutes: elapsed ~/ 60,
    startingLifeTotal: table.config.startingLife,
    playerCount: seats.length + table.departed.length,
    durationSeconds: elapsed,
    participantsJson: jsonEncode(participants),
    localDeckIdSnapshot: localSeat?.selectedDeckId,
  );
}
