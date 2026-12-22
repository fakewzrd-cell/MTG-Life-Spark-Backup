import 'dart:convert';

import 'package:hive/hive.dart';

import '../game/game_format.dart';
import '../game/game_state.dart';
import '../game/lobby_state.dart';
import '../game/progression_service.dart';
import '../models/match_record.dart';
import '../persistence/deck_repository.dart';
import '../persistence/match_repository.dart';
import '../persistence/profile_repository.dart';
import 'one_view_issuer.dart';
import 'one_view_match_recording.dart';
import 'one_view_state.dart';
import 'one_view_xp_claim.dart';

enum OneViewFinalizeStage {
  drafted,
  matchSaved,
  profileUpdated,
  deckUpdated,
  claimsWritten,
  complete,
}

class OneViewOutgoingClaim {
  const OneViewOutgoingClaim({
    required this.playerId,
    required this.username,
    required this.payload,
  });

  final String playerId;
  final String username;
  final String payload;

  Map<String, dynamic> toJson() => {
    'playerId': playerId,
    'username': username,
    'payload': payload,
  };

  factory OneViewOutgoingClaim.fromJson(Map<String, dynamic> json) =>
      OneViewOutgoingClaim(
        playerId: json['playerId'] as String,
        username: json['username'] as String,
        payload: json['payload'] as String,
      );
}

class OneViewFinalizationJournal {
  const OneViewFinalizationJournal({
    required this.matchId,
    required this.stage,
    required this.winnerPlayerId,
    required this.outcomeJson,
    required this.claims,
    required this.recordedXp,
    required this.neutral,
    required this.localSeated,
  });

  final String matchId;
  final OneViewFinalizeStage stage;
  final String? winnerPlayerId;
  final String outcomeJson;
  final List<OneViewOutgoingClaim> claims;
  final int recordedXp;
  final bool neutral;
  final bool localSeated;

  Map<String, dynamic> toJson() => {
    'matchId': matchId,
    'stage': stage.name,
    'winnerPlayerId': winnerPlayerId,
    'outcomeJson': outcomeJson,
    'claims': claims.map((c) => c.toJson()).toList(),
    'recordedXp': recordedXp,
    'neutral': neutral,
    'localSeated': localSeated,
  };

  factory OneViewFinalizationJournal.fromJson(Map<String, dynamic> json) {
    return OneViewFinalizationJournal(
      matchId: json['matchId'] as String,
      stage: OneViewFinalizeStage.values.firstWhere(
        (value) => value.name == json['stage'],
        orElse: () => OneViewFinalizeStage.drafted,
      ),
      winnerPlayerId: json['winnerPlayerId'] as String?,
      outcomeJson: json['outcomeJson'] as String,
      claims: [
        for (final item in json['claims'] as List? ?? const [])
          OneViewOutgoingClaim.fromJson(Map<String, dynamic>.from(item as Map)),
      ],
      recordedXp: json['recordedXp'] as int? ?? 0,
      neutral: json['neutral'] as bool? ?? false,
      localSeated: json['localSeated'] as bool? ?? false,
    );
  }

  OneViewFinalizationJournal copyWith({
    OneViewFinalizeStage? stage,
    List<OneViewOutgoingClaim>? claims,
    int? recordedXp,
  }) {
    return OneViewFinalizationJournal(
      matchId: matchId,
      stage: stage ?? this.stage,
      winnerPlayerId: winnerPlayerId,
      outcomeJson: outcomeJson,
      claims: claims ?? this.claims,
      recordedXp: recordedXp ?? this.recordedXp,
      neutral: neutral,
      localSeated: localSeated,
    );
  }
}

class OneViewFinalizationResult {
  const OneViewFinalizationResult({
    required this.journal,
    required this.recordedXp,
  });

  final OneViewFinalizationJournal journal;
  final int recordedXp;
}

typedef OneViewFinalizeFailHook =
    Future<void> Function(OneViewFinalizeStage stage);

/// Crash-safe, exactly-once One View match close-out.
class OneViewFinalizationService {
  OneViewFinalizationService({
    required ProfileRepository profileRepo,
    required MatchRepository matchRepo,
    required DeckRepository deckRepo,
    required OneViewIssuerStore issuerStore,
    this.failAfter,
  }) : _profileRepo = profileRepo,
       _matchRepo = matchRepo,
       _deckRepo = deckRepo,
       _issuerStore = issuerStore;

  static const boxName = 'oneViewFinalization';
  static const outgoingBoxName = 'oneViewOutgoingXp';

  final ProfileRepository _profileRepo;
  final MatchRepository _matchRepo;
  final DeckRepository _deckRepo;
  final OneViewIssuerStore _issuerStore;
  final OneViewFinalizeFailHook? failAfter;

  Future<Box<String>> _box() async {
    if (!Hive.isBoxOpen(boxName)) {
      await Hive.openBox<String>(boxName);
    }
    return Hive.box<String>(boxName);
  }

  Future<OneViewFinalizationJournal?> load(String matchId) async {
    final box = await _box();
    final raw = box.get(matchId);
    if (raw == null) return null;
    return OneViewFinalizationJournal.fromJson(
      Map<String, dynamic>.from(jsonDecode(raw) as Map),
    );
  }

  Future<void> _save(OneViewFinalizationJournal journal) async {
    final box = await _box();
    await box.put(journal.matchId, jsonEncode(journal.toJson()));
  }

  Future<void> _checkpoint(OneViewFinalizeStage stage) async {
    final hook = failAfter;
    if (hook != null) await hook(stage);
  }

  Future<OneViewFinalizationResult> finalize({
    required OneViewState table,
    required String? winnerPlayerId,
    required String? localPlayerId,
  }) async {
    return OneViewLocalStorage.serializeReward(
      () => _finish(table, winnerPlayerId, localPlayerId),
    );
  }

  Future<OneViewFinalizationResult> _finish(
    OneViewState table,
    String? winnerPlayerId,
    String? localPlayerId,
  ) async {
    await _matchRepo.init();
    final matchId = table.matchId ?? (throw StateError('Missing match ID'));
    var journal = await load(matchId);
    if (journal != null && journal.winnerPlayerId != winnerPlayerId) {
      throw StateError('Winner is locked after finalization starts');
    }
    if (journal?.stage == OneViewFinalizeStage.complete) {
      return OneViewFinalizationResult(
        journal: journal!,
        recordedXp: journal.recordedXp,
      );
    }

    journal ??= await _draft(
      table: table,
      matchId: matchId,
      winnerPlayerId: winnerPlayerId,
      localPlayerId: localPlayerId,
    );
    await _save(journal);
    await _checkpoint(OneViewFinalizeStage.drafted);

    final outcome = jsonDecode(journal.outcomeJson) as Map<String, dynamic>;
    final record = _recordFromOutcome(outcome);
    if (journal.localSeated &&
        outcome['localId'] == null &&
        journal.stage.index <= OneViewFinalizeStage.profileUpdated.index) {
      throw StateError('Legacy journal lacks a durable reward owner');
    }

    if (journal.stage.index <= OneViewFinalizeStage.drafted.index) {
      if (!_matchRepo.hasMatch(matchId)) {
        await _matchRepo.saveMatch(record);
      }
      journal = journal.copyWith(stage: OneViewFinalizeStage.matchSaved);
      await _save(journal);
      await _checkpoint(OneViewFinalizeStage.matchSaved);
    }

    if (journal.stage.index <= OneViewFinalizeStage.matchSaved.index) {
      final recordedXp = journal.recordedXp;
      if (journal.localSeated) {
        final id =
            outcome['localId'] as String? ??
            (throw StateError('Missing reward owner'));
        await _profileRepo.applyOneViewReward(
          '$matchId:$id',
          id,
          recordedXp,
          record.commanderName,
          journal.neutral ? null : outcome['localWon'] as bool,
        );
      }
      journal = journal.copyWith(
        stage: OneViewFinalizeStage.profileUpdated,
        recordedXp: recordedXp,
      );
      await _save(journal);
      await _checkpoint(OneViewFinalizeStage.profileUpdated);
    }

    if (journal.stage.index <= OneViewFinalizeStage.profileUpdated.index) {
      if (!journal.neutral && journal.localSeated) {
        final deckId = record.localDeckIdSnapshot;
        if (deckId != null && deckId.isNotEmpty) {
          await _deckRepo.applyOneViewReward(
            '$matchId:${outcome["localId"]}',
            deckId,
            outcome['localWon'] as bool,
          );
        }
      }
      journal = journal.copyWith(stage: OneViewFinalizeStage.deckUpdated);
      await _save(journal);
      await _checkpoint(OneViewFinalizeStage.deckUpdated);
    }

    if (journal.stage.index <= OneViewFinalizeStage.deckUpdated.index) {
      await _writeOutgoingClaims(journal);
      journal = journal.copyWith(stage: OneViewFinalizeStage.claimsWritten);
      await _save(journal);
      await _checkpoint(OneViewFinalizeStage.claimsWritten);
    }

    journal = journal.copyWith(stage: OneViewFinalizeStage.complete);
    await _save(journal);
    return OneViewFinalizationResult(
      journal: journal,
      recordedXp: journal.recordedXp,
    );
  }

  Future<void> _writeOutgoingClaims(OneViewFinalizationJournal journal) async {
    if (journal.claims.isEmpty) return;
    if (!Hive.isBoxOpen(outgoingBoxName)) {
      await Hive.openBox<String>(outgoingBoxName);
    }
    final box = Hive.box<String>(outgoingBoxName);
    for (final claim in journal.claims) {
      await box.put('${journal.matchId}:${claim.playerId}', claim.payload);
    }
  }

  Future<OneViewFinalizationJournal> _draft({
    required OneViewState table,
    required String matchId,
    required String? winnerPlayerId,
    required String? localPlayerId,
  }) async {
    final snapshots = oneViewRecordingSnapshots(
      oneView: table,
      localPlayerId: localPlayerId,
      winnerPlayerId: winnerPlayerId,
    );
    final claimedCount =
        table.seats.where((s) => s.isClaimed).length + table.departed.length;
    final localInGame =
        snapshots != null && snapshots.game.localPlayerId.isNotEmpty;
    final localDeparted =
        localPlayerId != null &&
        table.departed.any((player) => player.playerId == localPlayerId);
    final localSeated = localInGame || localDeparted;
    final neutral =
        snapshots == null ||
        claimedCount < 2 ||
        winnerPlayerId == null ||
        !localInGame;
    final profile = _profileRepo.getProfile();
    final durationSeconds = DateTime.now()
        .difference(table.startTime ?? DateTime.now())
        .inSeconds
        .clamp(0, 1 << 30);

    late final MatchRecord record;
    if (neutral) {
      record = oneViewNeutralRecord(
        table: table,
        matchId: matchId,
        localId: localPlayerId,
        winnerId: winnerPlayerId,
      );
    } else {
      record = _competitiveRecord(
        snapshots: snapshots,
        matchId: matchId,
        startTime: table.startTime ?? DateTime.now(),
      );
    }

    final identity = await _issuerStore.loadOrCreate();
    final claims = <OneViewOutgoingClaim>[];
    if (claimedCount >= 2) {
      for (final seat in oneViewXpClaimSeats(
        oneView: table,
        localPlayerId: localPlayerId,
      )) {
        claims.add(
          OneViewOutgoingClaim(
            playerId: seat.playerId!,
            username: seat.displayName,
            payload: await OneViewXpClaim.buildSigned(
              hostId: identity.hostId,
              keyPair: identity.keyPair,
              matchId: matchId,
              playerId: seat.playerId!,
              username: seat.displayName,
              won: winnerPlayerId != null && winnerPlayerId == seat.playerId,
              hasWinner: winnerPlayerId != null,
              playerCount: claimedCount.clamp(2, 6),
              format: table.config.format.displayName,
              startingLife: table.config.startingLife,
              commanderName: seat.commanderIdentity ?? seat.commanderName,
              opponentNames: [
                for (final other in table.seats)
                  if (other.isClaimed && other.playerId != seat.playerId)
                    other.displayName,
                for (final departed in table.departed)
                  if (departed.playerId != seat.playerId) departed.username,
              ],
              durationSeconds: durationSeconds,
            ),
          ),
        );
      }
      for (final departed in oneViewXpClaimDeparted(
        oneView: table,
        localPlayerId: localPlayerId,
      )) {
        claims.add(
          OneViewOutgoingClaim(
            playerId: departed.playerId,
            username: departed.username,
            payload: await OneViewXpClaim.buildSigned(
              hostId: identity.hostId,
              keyPair: identity.keyPair,
              matchId: matchId,
              playerId: departed.playerId,
              username: departed.username,
              won:
                  winnerPlayerId != null && winnerPlayerId == departed.playerId,
              hasWinner: winnerPlayerId != null,
              playerCount: claimedCount.clamp(2, 6),
              format: table.config.format.displayName,
              startingLife: table.config.startingLife,
              commanderName: departed.commanderName,
              opponentNames: [
                for (final other in table.seats)
                  if (other.isClaimed && other.playerId != departed.playerId)
                    other.displayName,
              ],
              durationSeconds: durationSeconds,
            ),
          ),
        );
      }
    }

    return OneViewFinalizationJournal(
      matchId: matchId,
      stage: OneViewFinalizeStage.drafted,
      winnerPlayerId: winnerPlayerId,
      outcomeJson: jsonEncode({
        'record': _recordToJson(record),
        'playerCount': claimedCount,
        'localWon': winnerPlayerId != null && winnerPlayerId == localPlayerId,
        'localId': localPlayerId,
      }),
      claims: claims,
      recordedXp:
          !localSeated || claimedCount < 2
              ? 0
              : kXpParticipate +
                  (!neutral && winnerPlayerId == localPlayerId
                      ? kXpWin + (profile?.totalWins == 0 ? kXpFirstWin : 0)
                      : 0),
      neutral: neutral,
      localSeated: localSeated,
    );
  }

  MatchRecord _competitiveRecord({
    required ({LobbyState lobby, GameState game}) snapshots,
    required String matchId,
    required DateTime startTime,
  }) {
    final game = snapshots.game;
    final lobby = snapshots.lobby;
    final local = game.localPlayer!;
    final elapsed = DateTime.now().difference(startTime);
    final winnerId = game.winnerPlayerId;
    return MatchRecord(
      matchId: matchId,
      date: DateTime.now(),
      commanderName: local.commanderName ?? 'Unknown',
      partnerCommanderName: local.partnerCommanderName,
      opponentNames:
          game.players
              .where((p) => p.playerId != local.playerId)
              .map((p) => p.username)
              .toList(),
      result: winnerId == local.playerId ? 'win' : 'loss',
      eliminationReason: local.eliminationReason ?? 'survived',
      format: lobby.config.format.displayName,
      durationMinutes: elapsed.inMinutes,
      startingLifeTotal: lobby.config.startingLife,
      playerCount: game.players.length,
      durationSeconds: elapsed.inSeconds,
      participantsJson: jsonEncode([
        for (final p in game.players)
          {
            'playerId': p.playerId,
            'username': p.username,
            'commanderName': p.commanderName,
            'partnerCommanderName': p.partnerCommanderName,
            'commanderDamage': p.commanderDamage,
            'commanderImageUrl': p.commanderImageUrl,
            'teamIndex': game.teamAssignments[p.playerId] ?? 0,
            'finalLife': p.life,
            'isWinner': p.playerId == winnerId,
            'placementRank': p.playerId == winnerId ? 1 : 0,
          },
      ]),
      localDeckIdSnapshot: local.selectedDeckId,
    );
  }

  Map<String, dynamic> _recordToJson(MatchRecord record) => {
    'matchId': record.matchId,
    'date': record.date.toIso8601String(),
    'commanderName': record.commanderName,
    'partnerCommanderName': record.partnerCommanderName,
    'opponentNames': record.opponentNames,
    'result': record.result,
    'eliminationReason': record.eliminationReason,
    'format': record.format,
    'durationMinutes': record.durationMinutes,
    'startingLifeTotal': record.startingLifeTotal,
    'playerCount': record.playerCount,
    'durationSeconds': record.durationSeconds,
    'participantsJson': record.participantsJson,
    'localDeckIdSnapshot': record.localDeckIdSnapshot,
  };

  MatchRecord _recordFromOutcome(Map<String, dynamic> outcome) {
    final json = Map<String, dynamic>.from(outcome['record'] as Map);
    return MatchRecord(
      matchId: json['matchId'] as String,
      date: DateTime.parse(json['date'] as String),
      commanderName: json['commanderName'] as String,
      partnerCommanderName: json['partnerCommanderName'] as String?,
      opponentNames: List<String>.from(json['opponentNames'] as List),
      result: json['result'] as String,
      eliminationReason: json['eliminationReason'] as String,
      format: json['format'] as String,
      durationMinutes: json['durationMinutes'] as int,
      startingLifeTotal: json['startingLifeTotal'] as int,
      playerCount: json['playerCount'] as int,
      durationSeconds: json['durationSeconds'] as int?,
      participantsJson: json['participantsJson'] as String?,
      localDeckIdSnapshot: json['localDeckIdSnapshot'] as String?,
    );
  }
}
