import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:uuid/uuid.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../game/game_constants.dart';
import '../game/game_format.dart';
import '../game/lobby_state.dart';
import '../models/player_deck.dart';
import '../models/player_profile.dart';
import '../persistence/providers.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/utils/commander_image_resolver.dart';
import 'one_view_issuer.dart';
import 'one_view_layout.dart';

/// One claimed (or empty) seat on the One View table.
class OneViewSeat {
  final int index;
  final String? playerId;
  final String? username;
  final String? avatarUrl;
  final bool isGuest;
  final String? selectedDeckId;
  final String? commanderName;
  final String? commanderImageUrl;
  final String? partnerCommanderName;
  final String? partnerCommanderImageUrl;
  final String? artOverrideName;
  final String? artOverrideUrl;
  final List<String> commanderColorIdentity;
  final int life;
  final int poison;

  /// Commander damage dealt *to* this seat, keyed by source seat index.
  final Map<int, int> commanderDamageFrom;

  /// Partner-commander damage dealt *to* this seat, keyed by source seat index.
  final Map<int, int> partnerDamageFrom;

  /// Commander damage from players who left this match, keyed by player id.
  final Map<String, int> departedCommanderDamageFrom;

  /// Partner-commander damage from players who left this match, keyed by player id.
  final Map<String, int> departedPartnerDamageFrom;

  /// Team color index (0 = none). Center “colors” tool assigns this.
  final int teamIndex;
  final bool flipped;
  final Map<String, int> extraCounters;
  final Color seatColor;
  final double artVisibility;

  const OneViewSeat({
    required this.index,
    this.playerId,
    this.username,
    this.avatarUrl,
    this.isGuest = false,
    this.selectedDeckId,
    this.commanderName,
    this.commanderImageUrl,
    this.partnerCommanderName,
    this.partnerCommanderImageUrl,
    this.artOverrideName,
    this.artOverrideUrl,
    this.commanderColorIdentity = const [],
    required this.life,
    this.poison = 0,
    this.commanderDamageFrom = const {},
    this.partnerDamageFrom = const {},
    this.departedCommanderDamageFrom = const {},
    this.departedPartnerDamageFrom = const {},
    this.teamIndex = 0,
    this.flipped = false,
    this.extraCounters = const {},
    required this.seatColor,
    this.artVisibility = 0.24,
  });

  bool get isEmpty => playerId == null || playerId!.isEmpty;

  bool get isClaimed => !isEmpty;

  bool get hasPartner =>
      partnerCommanderName != null && partnerCommanderName!.trim().isNotEmpty;

  /// Deck or profile commander names. Decorative art never replaces this.
  String? get commanderIdentity {
    final primary = commanderName?.trim();
    final partner = partnerCommanderName?.trim();
    final hasPrimary = primary != null && primary.isNotEmpty;
    final hasPartnerName = partner != null && partner.isNotEmpty;
    if (hasPrimary && hasPartnerName) return '$primary // $partner';
    if (hasPrimary) return primary;
    if (hasPartnerName) return partner;
    return null;
  }

  /// Commander art when the seat has one, otherwise the profile photo.
  String? get cardArtUrl {
    final override = artOverrideUrl?.trim();
    if (override != null && override.isNotEmpty) return override;
    final commander = commanderImageUrl?.trim();
    if (commander != null && commander.isNotEmpty) return commander;
    final avatar = avatarUrl?.trim();
    if (avatar != null && avatar.isNotEmpty) return avatar;
    return null;
  }

  String get displayName {
    if (isEmpty) return '';
    if (isGuest) {
      return username?.trim().isNotEmpty == true ? username! : 'Guest';
    }
    return username ?? 'Player';
  }

  /// Derived from the configured table rules; correcting a counter revives a seat.
  String? eliminationReason(LobbyConfig config) {
    if (isEmpty) return null;
    if (config.autoKoFromLife && life <= 0) return 'life';
    if (config.autoKoFromPoison && poison >= GameConstants.poisonKo) {
      return 'poison';
    }
    if (config.autoKoFromCommanderDamage &&
        config.format.isCommanderStyle &&
        (commanderDamageFrom.values.any(
              (d) => d >= GameConstants.commanderDamageKo,
            ) ||
            partnerDamageFrom.values.any(
              (d) => d >= GameConstants.commanderDamageKo,
            ) ||
            departedCommanderDamageFrom.values.any(
              (d) => d >= GameConstants.commanderDamageKo,
            ) ||
            departedPartnerDamageFrom.values.any(
              (d) => d >= GameConstants.commanderDamageKo,
            ))) {
      return 'commanderDamage';
    }
    return null;
  }

  int get commanderDamageTotal =>
      commanderDamageFrom.values.fold<int>(0, (a, b) => a + b) +
      partnerDamageFrom.values.fold<int>(0, (a, b) => a + b) +
      departedCommanderDamageFrom.values.fold<int>(0, (a, b) => a + b) +
      departedPartnerDamageFrom.values.fold<int>(0, (a, b) => a + b);

  bool sourceHasPartnerDamage(String playerId) =>
      (departedPartnerDamageFrom[playerId] ?? 0) > 0;

  OneViewSeat copyWith({
    Object? playerId = _sentinel,
    Object? username = _sentinel,
    Object? avatarUrl = _sentinel,
    bool? isGuest,
    Object? selectedDeckId = _sentinel,
    Object? commanderName = _sentinel,
    Object? commanderImageUrl = _sentinel,
    Object? partnerCommanderName = _sentinel,
    Object? partnerCommanderImageUrl = _sentinel,
    Object? artOverrideName = _sentinel,
    Object? artOverrideUrl = _sentinel,
    Object? commanderColorIdentity = _sentinel,
    int? life,
    int? poison,
    Map<int, int>? commanderDamageFrom,
    Map<int, int>? partnerDamageFrom,
    Map<String, int>? departedCommanderDamageFrom,
    Map<String, int>? departedPartnerDamageFrom,
    int? teamIndex,
    bool? flipped,
    Map<String, int>? extraCounters,
    Color? seatColor,
    double? artVisibility,
  }) {
    return OneViewSeat(
      index: index,
      playerId:
          identical(playerId, _sentinel) ? this.playerId : playerId as String?,
      username:
          identical(username, _sentinel) ? this.username : username as String?,
      avatarUrl:
          identical(avatarUrl, _sentinel)
              ? this.avatarUrl
              : avatarUrl as String?,
      isGuest: isGuest ?? this.isGuest,
      selectedDeckId:
          identical(selectedDeckId, _sentinel)
              ? this.selectedDeckId
              : selectedDeckId as String?,
      commanderName:
          identical(commanderName, _sentinel)
              ? this.commanderName
              : commanderName as String?,
      commanderImageUrl:
          identical(commanderImageUrl, _sentinel)
              ? this.commanderImageUrl
              : commanderImageUrl as String?,
      partnerCommanderName:
          identical(partnerCommanderName, _sentinel)
              ? this.partnerCommanderName
              : partnerCommanderName as String?,
      partnerCommanderImageUrl:
          identical(partnerCommanderImageUrl, _sentinel)
              ? this.partnerCommanderImageUrl
              : partnerCommanderImageUrl as String?,
      artOverrideName:
          identical(artOverrideName, _sentinel)
              ? this.artOverrideName
              : artOverrideName as String?,
      artOverrideUrl:
          identical(artOverrideUrl, _sentinel)
              ? this.artOverrideUrl
              : artOverrideUrl as String?,
      commanderColorIdentity:
          identical(commanderColorIdentity, _sentinel)
              ? this.commanderColorIdentity
              : List<String>.from(commanderColorIdentity as List<String>),
      life: life ?? this.life,
      poison: poison ?? this.poison,
      commanderDamageFrom:
          commanderDamageFrom ?? Map<int, int>.from(this.commanderDamageFrom),
      partnerDamageFrom:
          partnerDamageFrom ?? Map<int, int>.from(this.partnerDamageFrom),
      departedCommanderDamageFrom:
          departedCommanderDamageFrom ??
          Map<String, int>.from(this.departedCommanderDamageFrom),
      departedPartnerDamageFrom:
          departedPartnerDamageFrom ??
          Map<String, int>.from(this.departedPartnerDamageFrom),
      teamIndex: teamIndex ?? this.teamIndex,
      flipped: flipped ?? this.flipped,
      extraCounters: extraCounters ?? Map.of(this.extraCounters),
      seatColor: seatColor ?? this.seatColor,
      artVisibility: artVisibility ?? this.artVisibility,
    );
  }

  Map<String, dynamic> toJson() => {
    'index': index,
    'playerId': playerId,
    'username': username,
    'avatarUrl': avatarUrl,
    'isGuest': isGuest,
    'selectedDeckId': selectedDeckId,
    'commanderName': commanderName,
    'commanderImageUrl': commanderImageUrl,
    'partnerCommanderName': partnerCommanderName,
    'partnerCommanderImageUrl': partnerCommanderImageUrl,
    'artOverrideName': artOverrideName,
    'artOverrideUrl': artOverrideUrl,
    'commanderColorIdentity': commanderColorIdentity,
    'life': life,
    'poison': poison,
    'commanderDamageFrom': {
      for (final entry in commanderDamageFrom.entries)
        '${entry.key}': entry.value,
    },
    'partnerDamageFrom': {
      for (final entry in partnerDamageFrom.entries)
        '${entry.key}': entry.value,
    },
    'departedCommanderDamageFrom': departedCommanderDamageFrom,
    'departedPartnerDamageFrom': departedPartnerDamageFrom,
    'teamIndex': teamIndex,
    'flipped': flipped,
    'extraCounters': extraCounters,
    'seatColor': seatColor.toARGB32(),
    'artVisibility': artVisibility,
  };

  factory OneViewSeat.fromJson(Map<String, dynamic> json) => OneViewSeat(
    index: json['index'] as int,
    playerId: json['playerId'] as String?,
    username: json['username'] as String?,
    avatarUrl: json['avatarUrl'] as String?,
    isGuest: json['isGuest'] as bool? ?? false,
    selectedDeckId: json['selectedDeckId'] as String?,
    commanderName: json['commanderName'] as String?,
    commanderImageUrl: json['commanderImageUrl'] as String?,
    partnerCommanderName: json['partnerCommanderName'] as String?,
    partnerCommanderImageUrl: json['partnerCommanderImageUrl'] as String?,
    artOverrideName: json['artOverrideName'] as String?,
    artOverrideUrl: json['artOverrideUrl'] as String?,
    commanderColorIdentity: List<String>.from(
      json['commanderColorIdentity'] as List? ?? [],
    ),
    life: (json['life'] as int).clamp(-999, 999),
    poison: (json['poison'] as int? ?? 0).clamp(0, 99),
    commanderDamageFrom: {
      for (final entry in (json['commanderDamageFrom'] as Map? ?? {}).entries)
        int.parse(entry.key as String): (entry.value as int).clamp(0, 99),
    },
    partnerDamageFrom: {
      for (final entry in (json['partnerDamageFrom'] as Map? ?? {}).entries)
        int.parse(entry.key as String): (entry.value as int).clamp(0, 99),
    },
    departedCommanderDamageFrom: {
      for (final entry
          in (json['departedCommanderDamageFrom'] as Map? ?? {}).entries)
        entry.key as String: (entry.value as int).clamp(0, 99),
    },
    departedPartnerDamageFrom: {
      for (final entry
          in (json['departedPartnerDamageFrom'] as Map? ?? {}).entries)
        entry.key as String: (entry.value as int).clamp(0, 99),
    },
    teamIndex: (json['teamIndex'] as int? ?? 0).clamp(0, 4),
    flipped: json['flipped'] as bool? ?? false,
    extraCounters: Map<String, int>.from(json['extraCounters'] as Map? ?? {}),
    seatColor: Color(json['seatColor'] as int),
    artVisibility: ((json['artVisibility'] as num?)?.toDouble() ?? 0.24).clamp(
      0.0,
      0.45,
    ),
  );

  static const Object _sentinel = Object();

  /// Empty placeholder seat for [seatCount] setup.
  factory OneViewSeat.empty({required int index, required int startingLife}) {
    return OneViewSeat(
      index: index,
      life: startingLife,
      seatColor: AppTheme.playerColor(index),
    );
  }
}

String? _trimmedOrNull(String? value) {
  final trimmed = value?.trim();
  if (trimmed == null || trimmed.isEmpty) return null;
  return trimmed;
}

/// Deck and picture already saved on a profile.
///
/// One deck, or the deck whose commander matches the profile, is applied.
/// With no deck, the profile commander's picture is used. The profile photo
/// stays available when there is no commander art.
class OneViewProfileSeatIdentity {
  const OneViewProfileSeatIdentity({
    this.deckId,
    this.commanderName,
    this.commanderImageUrl,
    this.partnerCommanderName,
    this.partnerCommanderImageUrl,
    this.colorIdentity = const [],
    this.avatarUrl,
  });

  final String? deckId;
  final String? commanderName;
  final String? commanderImageUrl;
  final String? partnerCommanderName;
  final String? partnerCommanderImageUrl;
  final List<String> colorIdentity;
  final String? avatarUrl;
}

OneViewProfileSeatIdentity oneViewProfileSeatIdentity({
  required PlayerProfile profile,
  required Iterable<PlayerDeck> decks,
  required GameFormat format,
}) {
  final eligible = [
    for (final deck in decks)
      if (!isPreviewPlaceholderDeck(deck) &&
          deck.matchesLobbyFormat(format) &&
          deck.hasDeckStyle)
        deck,
  ];
  final selectedName =
      _trimmedOrNull(profile.selectedCommanderName)?.toLowerCase();
  PlayerDeck? deck;
  if (selectedName != null) {
    for (final candidate in eligible) {
      if (candidate.commanderName.trim().toLowerCase() == selectedName) {
        deck = candidate;
        break;
      }
    }
  }
  deck ??= eligible.length == 1 ? eligible.single : null;

  String? commanderName;
  String? commanderImageUrl;
  String? partnerCommanderName;
  String? partnerCommanderImageUrl;
  var colors = const <String>[];
  String? deckId;
  if (deck != null) {
    deckId = deck.id;
    commanderName = _trimmedOrNull(deck.commanderName);
    colors = List<String>.from(deck.commanderColorIdentity);
    commanderImageUrl = _trimmedOrNull(
      resolveDeckCommanderImageUrl(deck: deck, profile: profile),
    );
    if (deck.hasPartner) {
      partnerCommanderName = _trimmedOrNull(deck.partnerCommanderName);
      partnerCommanderImageUrl = _trimmedOrNull(deck.partnerCommanderImageUrl);
    }
  } else {
    commanderImageUrl = _trimmedOrNull(profile.selectedCommanderImageUrl);
    if (commanderImageUrl != null) {
      commanderName = _trimmedOrNull(profile.selectedCommanderName);
    }
  }

  return OneViewProfileSeatIdentity(
    deckId: deckId,
    commanderName: commanderName,
    commanderImageUrl: commanderImageUrl,
    partnerCommanderName: partnerCommanderName,
    partnerCommanderImageUrl: partnerCommanderImageUrl,
    colorIdentity: colors,
    avatarUrl: _trimmedOrNull(profile.profileAvatarImageUrl),
  );
}

LobbyConfig oneViewSupportedConfig(LobbyConfig config) {
  return config.copyWith(
    planechaseEnabled: false,
    archenemyEnabled: false,
    bountyEnabled: false,
    maxPlayers: LobbyConfig.clampMaxPlayers(config.maxPlayers),
  );
}

/// A player who left a started match. Identity stays on the table for damage
/// history even after the seat is reused.
class OneViewDepartedPlayer {
  const OneViewDepartedPlayer({
    this.snapshot,
    required this.playerId,
    required this.username,
    this.commanderName,
    this.partnerCommanderName,
    this.isGuest = false,
  });

  final OneViewSeat? snapshot;
  final String playerId;
  final String username;
  final String? commanderName;
  final String? partnerCommanderName;
  final bool isGuest;

  bool get hasPartner =>
      partnerCommanderName != null && partnerCommanderName!.trim().isNotEmpty;

  Map<String, dynamic> toJson() => {
    'snapshot': snapshot?.toJson(),
    'playerId': playerId,
    'username': username,
    'commanderName': commanderName,
    'partnerCommanderName': partnerCommanderName,
    'isGuest': isGuest,
  };

  factory OneViewDepartedPlayer.fromJson(Map<String, dynamic> json) =>
      OneViewDepartedPlayer(
        snapshot:
            json['snapshot'] == null
                ? null
                : OneViewSeat.fromJson(
                  Map<String, dynamic>.from(json['snapshot'] as Map),
                ),
        playerId: json['playerId'] as String,
        username: (json['username'] as String?) ?? 'Player',
        commanderName: json['commanderName'] as String?,
        partnerCommanderName: json['partnerCommanderName'] as String?,
        isGuest: json['isGuest'] as bool? ?? false,
      );

  factory OneViewDepartedPlayer.fromSeat(
    OneViewSeat seat,
    List<OneViewSeat> seats,
  ) => OneViewDepartedPlayer(
    snapshot: seat.copyWith(
      commanderDamageFrom: const {},
      partnerDamageFrom: const {},
      departedCommanderDamageFrom: {
        ...seat.departedCommanderDamageFrom,
        for (final e in seat.commanderDamageFrom.entries)
          if (seats[e.key].isClaimed) seats[e.key].playerId!: e.value,
      },
      departedPartnerDamageFrom: {
        ...seat.departedPartnerDamageFrom,
        for (final e in seat.partnerDamageFrom.entries)
          if (seats[e.key].isClaimed) seats[e.key].playerId!: e.value,
      },
    ),
    playerId: seat.playerId!,
    username: seat.displayName,
    commanderName: seat.commanderName,
    partnerCommanderName: seat.partnerCommanderName,
    isGuest: seat.isGuest,
  );
}

/// Recovery result for the local One View session.
enum OneViewResumeKind { resumed, empty, corrupt, unavailable }

class OneViewResumeStatus {
  const OneViewResumeStatus({required this.kind, this.message});

  final OneViewResumeKind kind;
  final String? message;

  bool get resumed => kind == OneViewResumeKind.resumed;
}

class OneViewState {
  final LobbyConfig config;
  final List<OneViewSeat> seats;
  final bool started;
  final DateTime? startTime;
  final String? matchId;
  final bool trackTurns;
  final String? activePlayerId;
  final DateTime? turnStartedAt;
  final OneViewSeatLayout layout;
  final bool playHasBegun;
  final int? lastActiveSeatIndex;
  final List<OneViewDepartedPlayer> departed;

  const OneViewState({
    this.config = const LobbyConfig(),
    this.seats = const [],
    this.started = false,
    this.startTime,
    this.matchId,
    this.trackTurns = false,
    this.activePlayerId,
    this.turnStartedAt,
    this.layout = OneViewSeatLayout.grid2x2,
    this.playHasBegun = false,
    this.lastActiveSeatIndex,
    this.departed = const [],
  });

  int get seatCount => seats.length;

  bool get commanderDamageEnabled => config.format.isCommanderStyle;

  List<OneViewSeat> get eligibleSeats =>
      seats
          .where((s) => s.isClaimed && s.eliminationReason(config) == null)
          .toList();

  OneViewSeat? get suggestedWinner {
    final eligible = eligibleSeats;
    if (eligible.length == 1 && seats.where((s) => s.isClaimed).length >= 2) {
      return eligible.single;
    }
    return null;
  }

  bool get outcomeUnresolved {
    final claimed = seats.where((s) => s.isClaimed).length;
    if (claimed < 2) return true;
    return eligibleSeats.length != 1;
  }

  OneViewState copyWith({
    LobbyConfig? config,
    List<OneViewSeat>? seats,
    bool? started,
    Object? startTime = _sentinel,
    Object? matchId = _sentinel,
    bool? trackTurns,
    Object? activePlayerId = _sentinel,
    Object? turnStartedAt = _sentinel,
    OneViewSeatLayout? layout,
    bool? playHasBegun,
    Object? lastActiveSeatIndex = _sentinel,
    List<OneViewDepartedPlayer>? departed,
  }) {
    return OneViewState(
      config: config ?? this.config,
      seats: seats ?? this.seats,
      started: started ?? this.started,
      startTime:
          identical(startTime, _sentinel)
              ? this.startTime
              : startTime as DateTime?,
      matchId:
          identical(matchId, _sentinel) ? this.matchId : matchId as String?,
      trackTurns: trackTurns ?? this.trackTurns,
      activePlayerId:
          identical(activePlayerId, _sentinel)
              ? this.activePlayerId
              : activePlayerId as String?,
      turnStartedAt:
          identical(turnStartedAt, _sentinel)
              ? this.turnStartedAt
              : turnStartedAt as DateTime?,
      layout: layout ?? this.layout,
      playHasBegun: playHasBegun ?? this.playHasBegun,
      lastActiveSeatIndex:
          identical(lastActiveSeatIndex, _sentinel)
              ? this.lastActiveSeatIndex
              : lastActiveSeatIndex as int?,
      departed: departed ?? List<OneViewDepartedPlayer>.from(this.departed),
    );
  }

  void validateParticipants() {
    final ids = <String>{};
    for (final id in [
      for (final seat in seats)
        if (seat.isClaimed) seat.playerId!,
      for (final player in departed) player.playerId,
    ]) {
      if (id.trim().isEmpty || !ids.add(id.trim())) {
        throw const FormatException('Duplicate or empty participant');
      }
    }
  }

  Map<String, dynamic> toJson() => {
    'version': 2,
    'config': config.toJson(),
    'started': started,
    'startTime': startTime?.toIso8601String(),
    'matchId': matchId,
    'trackTurns': trackTurns,
    'activePlayerId': activePlayerId,
    'turnStartedAt': turnStartedAt?.toIso8601String(),
    'layout': layout.name,
    'playHasBegun': playHasBegun,
    'lastActiveSeatIndex': lastActiveSeatIndex,
    'departed': departed.map((player) => player.toJson()).toList(),
    'seats': seats.map((seat) => seat.toJson()).toList(),
  };

  factory OneViewState.fromJson(Map<String, dynamic> json) {
    final version = json['version'];
    if (version != 1 && version != 2) {
      throw const FormatException('Unsupported table version');
    }
    final config = LobbyConfig.fromJson(
      Map<String, dynamic>.from(json['config'] as Map),
    );
    final seats =
        (json['seats'] as List)
            .map(
              (seat) =>
                  OneViewSeat.fromJson(Map<String, dynamic>.from(seat as Map)),
            )
            .toList();
    final started = json['started'] as bool;
    if (seats.length > 6 ||
        (started && seats.isEmpty) ||
        List.generate(seats.length, (i) => i).any((i) => seats[i].index != i)) {
      throw const FormatException('Invalid saved seats');
    }
    final layout =
        OneViewSeatLayout.values
            .where((l) => l.name == json['layout'] && l.fits(seats.length))
            .firstOrNull;
    final departed =
        version == 2
            ? [
              for (final item in json['departed'] as List? ?? const [])
                OneViewDepartedPlayer.fromJson(
                  Map<String, dynamic>.from(item as Map),
                ),
            ]
            : const <OneViewDepartedPlayer>[];
    return OneViewState(
      config: config,
      seats: seats,
      started: started,
      startTime: DateTime.tryParse(json['startTime'] as String? ?? ''),
      matchId: json['matchId'] as String?,
      trackTurns: json['trackTurns'] as bool? ?? false,
      activePlayerId: json['activePlayerId'] as String?,
      turnStartedAt: DateTime.tryParse(json['turnStartedAt'] as String? ?? ''),
      layout: layout ?? OneViewSeatLayout.defaultFor(seats.length),
      playHasBegun: json['playHasBegun'] as bool? ?? false,
      lastActiveSeatIndex: json['lastActiveSeatIndex'] as int?,
      departed: departed,
    )..validateParticipants();
  }

  static const Object _sentinel = Object();
}

class OneViewSessionEnvelope {
  const OneViewSessionEnvelope({required this.table, this.undo = const []});

  final OneViewState table;
  final List<OneViewState> undo;

  Map<String, dynamic> toJson() => {
    'version': 2,
    'table': table.toJson(),
    'undo': undo.map((item) => item.toJson()).toList(),
  };

  factory OneViewSessionEnvelope.fromJson(Map<String, dynamic> json) {
    if (json.containsKey('table')) {
      final table = OneViewState.fromJson(
        Map<String, dynamic>.from(json['table'] as Map),
      );
      final undo = <OneViewState>[
        for (final item in json['undo'] as List? ?? const [])
          OneViewState.fromJson(Map<String, dynamic>.from(item as Map)),
      ];
      if (undo.length > 100) {
        undo.removeRange(0, undo.length - 100);
      }
      return OneViewSessionEnvelope(table: table, undo: undo);
    }
    return OneViewSessionEnvelope(table: OneViewState.fromJson(json));
  }
}

class OneViewNotifier extends StateNotifier<OneViewState> {
  OneViewNotifier(this._ref) : super(const OneViewState()) {
    addListener(_saveTable, fireImmediately: false);
  }

  final Ref _ref;
  Box<String>? _savedTables;
  Future<void> _pendingSave = Future.value();
  Future<bool>? _opening;
  OneViewResumeStatus lastResume = const OneViewResumeStatus(
    kind: OneViewResumeKind.empty,
  );
  String? lastSaveError;
  var persistEnabled = true;
  var _persistEpoch = 0;

  /// Load the local single-phone session when the lobby opens. Tests that use
  /// prepareSetup directly remain pure and do not require Hive initialization.
  Future<bool> resumeOrPrepare() =>
      _opening ??= _resumeOrPrepare().whenComplete(() => _opening = null);

  Future<bool> retryResume() {
    _opening = null;
    lastResume = const OneViewResumeStatus(kind: OneViewResumeKind.empty);
    return resumeOrPrepare();
  }

  void _attachOpenSessionBox() {
    if (_savedTables != null && _savedTables!.isOpen) return;
    if (Hive.isBoxOpen('oneViewSession')) {
      try {
        _savedTables = Hive.box<String>('oneViewSession');
      } catch (error) {
        lastSaveError = error.toString();
      }
    }
  }

  Future<bool> _ensureSessionBox({required bool openIfNeeded}) async {
    _attachOpenSessionBox();
    if (_savedTables != null && _savedTables!.isOpen) return true;
    if (!openIfNeeded) return false;
    try {
      _savedTables = await Hive.openBox<String>('oneViewSession');
      return true;
    } catch (error) {
      lastSaveError = error.toString();
      debugPrint('One View session storage unavailable: $error');
      return false;
    }
  }

  Future<bool> _resumeOrPrepare() async {
    if (state.started) {
      await _ensureSessionBox(openIfNeeded: Hive.isBoxOpen('oneViewSession'));
      lastResume = const OneViewResumeStatus(kind: OneViewResumeKind.resumed);
      _saveTable(state);
      return true;
    }
    try {
      if (!await _ensureSessionBox(openIfNeeded: true)) {
        lastResume = OneViewResumeStatus(
          kind: OneViewResumeKind.unavailable,
          message: lastSaveError,
        );
        return false;
      }
      final raw = _savedTables!.get('current');
      if (raw == null || raw.isEmpty) {
        lastResume = const OneViewResumeStatus(kind: OneViewResumeKind.empty);
        prepareSetup();
        return false;
      }
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        throw const FormatException('Saved table is not an object');
      }
      final envelope = OneViewSessionEnvelope.fromJson(
        Map<String, dynamic>.from(decoded),
      );
      final restored = envelope.table;
      if (restored.started) {
        _undo
          ..clear()
          ..addAll(envelope.undo);
        persistEnabled = false;
        state = restored.copyWith(
          config: oneViewSupportedConfig(restored.config),
        );
        persistEnabled = true;
        lastResume = const OneViewResumeStatus(kind: OneViewResumeKind.resumed);
        lastSaveError = null;
        return true;
      }
      lastResume = const OneViewResumeStatus(kind: OneViewResumeKind.empty);
      prepareSetup();
      return false;
    } on FormatException catch (error) {
      lastResume = OneViewResumeStatus(
        kind: OneViewResumeKind.corrupt,
        message: error.message,
      );
      debugPrint('One View session is corrupt: $error');
      return false;
    } catch (error) {
      lastResume = OneViewResumeStatus(
        kind: OneViewResumeKind.unavailable,
        message: error.toString(),
      );
      debugPrint('One View session recovery unavailable: $error');
      return false;
    }
  }

  void _saveTable(OneViewState snapshot) {
    if (!persistEnabled) return;
    _attachOpenSessionBox();
    final box = _savedTables;
    if (box == null || !box.isOpen) return;
    final encoded = jsonEncode(
      OneViewSessionEnvelope(table: snapshot, undo: List.of(_undo)).toJson(),
    );
    final epoch = _persistEpoch;
    _pendingSave = _pendingSave
        .then((_) async {
          if (epoch != _persistEpoch || !persistEnabled) return;
          if (!box.isOpen) return;
          await box.put('current', encoded);
          lastSaveError = null;
        })
        .catchError((Object error) {
          lastSaveError = error.toString();
          debugPrint('One View session save failed: $error');
        });
  }

  @override
  void dispose() {
    persistEnabled = false;
    _persistEpoch++;
    super.dispose();
  }

  Future<bool> flushSession() async {
    final available = await _ensureSessionBox(
      openIfNeeded: OneViewLocalStorage.hiveReady,
    );
    if (!available && OneViewLocalStorage.hiveReady) return false;
    if (state.started) _saveTable(state);
    await _pendingSave;
    return lastSaveError == null;
  }

  Future<bool> retrySave() async {
    lastSaveError = null;
    _saveTable(state);
    return flushSession();
  }

  Future<void> clearSavedSession() async {
    final box = _savedTables;
    if (box == null || !box.isOpen) return;
    await box.delete('current');
  }

  final List<OneViewState> _undo = [];

  bool get canUndo => _undo.isNotEmpty;

  List<OneViewSeat> _eligible(OneViewState table) => table.eligibleSeats;

  int _anchorIndex(OneViewState table, OneViewState previous) {
    final activeId = table.activePlayerId ?? previous.activePlayerId;
    if (activeId != null) {
      final live = table.seats.indexWhere((s) => s.playerId == activeId);
      if (live >= 0) return live;
      final old = previous.seats.indexWhere((s) => s.playerId == activeId);
      if (old >= 0) {
        return old % math.max(1, table.seats.length);
      }
    }
    final last = table.lastActiveSeatIndex ?? previous.lastActiveSeatIndex;
    if (last != null && table.seats.isNotEmpty) {
      return last.clamp(0, table.seats.length - 1);
    }
    return 0;
  }

  OneViewSeat? _nextEligibleFrom(
    OneViewState table, {
    required int fromIndex,
    required bool includeFrom,
  }) {
    final n = table.seats.length;
    if (n == 0) return null;
    final start = includeFrom ? 0 : 1;
    final steps = includeFrom ? n : n;
    for (var step = start; step < start + steps; step++) {
      final seat = table.seats[(fromIndex + step) % n];
      if (seat.isClaimed && seat.eliminationReason(table.config) == null) {
        return seat;
      }
    }
    return null;
  }

  void _commit(OneViewState next, {bool markPlay = false}) {
    next.validateParticipants();
    if (identical(next, state) && !markPlay) return;
    if (markPlay && next.started) {
      next = next.copyWith(playHasBegun: true);
    }
    final eligible = _eligible(next);
    if (next.started) {
      final currentEligible = eligible.any(
        (s) => s.playerId == next.activePlayerId,
      );
      if (!currentEligible) {
        final from = _anchorIndex(next, state);
        final activeStillSeated = next.seats.any(
          (s) => s.playerId == next.activePlayerId,
        );
        final includeFrom = next.activePlayerId == null || !activeStillSeated;
        final chosen = _nextEligibleFrom(
          next,
          fromIndex: from,
          includeFrom: includeFrom,
        );
        next = next.copyWith(
          activePlayerId: chosen?.playerId,
          turnStartedAt: chosen == null ? null : DateTime.now(),
          lastActiveSeatIndex: chosen?.index ?? from,
        );
      } else {
        final live = next.seats.indexWhere(
          (s) => s.playerId == next.activePlayerId,
        );
        if (live >= 0) {
          next = next.copyWith(lastActiveSeatIndex: live);
        }
      }
    }
    if (state.started) {
      _undo.add(state);
      if (_undo.length > 100) _undo.removeAt(0);
    }
    state = next;
  }

  void undo() {
    if (_undo.isEmpty) return;
    persistEnabled = false;
    state = _undo.removeLast();
    persistEnabled = true;
    _saveTable(state);
  }

  void setTurnTracking(bool enabled) {
    if (enabled == state.trackTurns) return;
    _commit(
      state.copyWith(
        trackTurns: enabled,
        turnStartedAt:
            enabled && state.activePlayerId != null ? DateTime.now() : null,
      ),
    );
  }

  void nextTurn() {
    if (_eligible(state).isEmpty) return;
    final from = _anchorIndex(state, state);
    final next = _nextEligibleFrom(
      state,
      fromIndex: from,
      includeFrom: state.activePlayerId == null,
    );
    if (next == null) return;
    _commit(
      state.copyWith(
        activePlayerId: next.playerId,
        turnStartedAt: DateTime.now(),
        lastActiveSeatIndex: next.index,
      ),
      markPlay: true,
    );
  }

  void randomStartingPlayer() {
    final eligible = _eligible(state);
    if (eligible.isEmpty) return;
    final chosen = eligible[math.Random().nextInt(eligible.length)];
    _commit(
      state.copyWith(
        activePlayerId: chosen.playerId,
        turnStartedAt: DateTime.now(),
        lastActiveSeatIndex: chosen.index,
      ),
      markPlay: true,
    );
  }

  /// Prepare setup defaults from Settings (format + starting life).
  void prepareSetup({int? playerCount}) {
    final settings = _ref.read(settingsRepositoryProvider).settings;
    final format =
        GameFormatDetails.fromDisplayName(settings.defaultFormat) ??
        state.config.format;
    final life = settings.defaultStartingLife.clamp(1, 999);
    final count = LobbyConfig.clampMaxPlayers(playerCount ?? 4);
    _undo.clear();
    state = OneViewState(
      config: LobbyConfig(
        format: format,
        startingLife: life,
        maxPlayers: count,
        attackSwipeEnabled: true,
      ),
      seats: const [],
      started: false,
      startTime: null,
    );
  }

  void updateConfig(LobbyConfig config) {
    _commit(state.copyWith(config: oneViewSupportedConfig(config)));
  }

  void setPlayerCount(int count) {
    updateConfig(
      state.config.copyWith(maxPlayers: LobbyConfig.clampMaxPlayers(count)),
    );
  }

  void setStartingLife(int life) {
    updateConfig(state.config.copyWith(startingLife: life.clamp(1, 999)));
  }

  /// Seeds empty seats from setup and marks the table as started.
  void startTable({bool fillGuests = false, String guestLabel = 'Guest'}) {
    final n = LobbyConfig.clampMaxPlayers(state.config.maxPlayers);
    final life = state.config.startingLife.clamp(1, 999);
    final seats = List<OneViewSeat>.generate(
      n,
      (i) => OneViewSeat.empty(index: i, startingLife: life),
    );
    _undo.clear();
    state = state.copyWith(
      seats: seats,
      started: true,
      startTime: DateTime.now(),
      matchId: const Uuid().v4(),
      activePlayerId: null,
      turnStartedAt: null,
      config: state.config.copyWith(maxPlayers: n, startingLife: life),
      layout: OneViewSeatLayout.defaultFor(n),
      playHasBegun: false,
      lastActiveSeatIndex: null,
      departed: const [],
    );
    if (fillGuests) {
      for (var i = 0; i < n; i++) {
        claimAsGuest(i, name: '$guestLabel ${i + 1}');
      }
      _undo.clear();
    }
  }

  /// Sitting arrangement for the current player count. Ignored if it does not fit.
  void setLayout(OneViewSeatLayout layout) {
    final count = state.seats.length;
    if (count < 1 || !layout.fits(count)) return;
    _commit(state.copyWith(layout: layout));
  }

  void reset() {
    _undo.clear();
    state = OneViewState(config: state.config);
    unawaited(clearSavedSession());
  }

  /// Start a fresh match with the same seating and identities.
  void rematch({bool keepLayout = true}) {
    if (!state.started || state.seats.isEmpty) return;
    final life = state.config.startingLife.clamp(1, 999);
    final layout =
        keepLayout && state.layout.fits(state.seats.length)
            ? state.layout
            : OneViewSeatLayout.defaultFor(state.seats.length);
    _undo.clear();
    state = state.copyWith(
      seats: [
        for (final seat in state.seats)
          seat.copyWith(
            life: life,
            poison: 0,
            commanderDamageFrom: const {},
            partnerDamageFrom: const {},
            departedCommanderDamageFrom: const {},
            departedPartnerDamageFrom: const {},
            extraCounters: const {},
            flipped: seat.flipped,
          ),
      ],
      startTime: DateTime.now(),
      matchId: const Uuid().v4(),
      activePlayerId: null,
      turnStartedAt: null,
      playHasBegun: false,
      lastActiveSeatIndex: null,
      departed: const [],
      layout: layout,
    );
  }

  bool get identityLocked => state.playHasBegun;

  bool _canChangeIdentity({required bool correction}) =>
      !state.playHasBegun || correction;

  bool _damageExistsFrom(int seatIndex, {required bool partner}) {
    final id = state.seats[seatIndex].playerId;
    for (final target in [
      ...state.seats,
      ...state.departed.map((d) => d.snapshot).whereType<OneViewSeat>(),
    ]) {
      if (((partner
                      ? target.partnerDamageFrom
                      : target.commanderDamageFrom)[seatIndex] ??
                  0) >
              0 ||
          ((partner
                      ? target.departedPartnerDamageFrom
                      : target.departedCommanderDamageFrom)[id] ??
                  0) >
              0) {
        return true;
      }
    }
    return false;
  }

  /// Assign or clear commander identity on any claimed seat.
  ///
  /// Local deck ownership stays separate. After play begins, [correction]
  /// must be true so identity cannot silently change.
  bool setCommanderIdentity({
    required int seatIndex,
    String? commanderName,
    String? commanderImageUrl,
    String? partnerCommanderName,
    String? partnerCommanderImageUrl,
    List<String> colorIdentity = const [],
    bool correction = false,
  }) {
    if (!_validSeat(seatIndex)) return false;
    final seat = state.seats[seatIndex];
    if (seat.isEmpty) return false;
    if (!_canChangeIdentity(correction: correction)) return false;
    final partner = _trimmedOrNull(partnerCommanderName);
    final primary = _trimmedOrNull(commanderName);
    if (partner != null &&
        (primary == null || partner.toLowerCase() == primary.toLowerCase())) {
      return false;
    }
    if ((primary != seat.commanderName &&
            _damageExistsFrom(seatIndex, partner: false)) ||
        (partner != seat.partnerCommanderName &&
            _damageExistsFrom(seatIndex, partner: true))) {
      return false;
    }
    _replaceSeat(
      seat.copyWith(
        selectedDeckId:
            primary == seat.commanderName &&
                    partner == seat.partnerCommanderName
                ? seat.selectedDeckId
                : null,
        commanderName: primary,
        commanderImageUrl: _trimmedOrNull(commanderImageUrl),
        partnerCommanderName: partner,
        partnerCommanderImageUrl:
            partner == null ? null : _trimmedOrNull(partnerCommanderImageUrl),
        commanderColorIdentity: List<String>.from(colorIdentity),
      ),
    );
    return true;
  }

  bool clearCommanderIdentity(int seatIndex, {bool correction = false}) {
    return setCommanderIdentity(
      seatIndex: seatIndex,
      commanderName: null,
      commanderImageUrl: null,
      partnerCommanderName: null,
      partnerCommanderImageUrl: null,
      correction: correction,
    );
  }

  bool _profileAlreadySeated(String playerId) {
    return state.seats.any((s) => s.playerId == playerId);
  }

  /// Sit as the local profile on [seatIndex]. Returns false if blocked.
  ///
  /// Uses that profile's deck commander art, or their profile photo. The
  /// player is not asked to search for a card.
  bool claimAsMe(int seatIndex) {
    if (!_validSeat(seatIndex)) return false;
    final seat = state.seats[seatIndex];
    if (seat.isClaimed) return false;

    final profile = _ref.read(profileRepositoryProvider).getProfile();
    if (profile == null) return false;
    if (_profileAlreadySeated(profile.playerId)) return false;

    final identity = oneViewProfileSeatIdentity(
      profile: profile,
      decks: _ref.read(deckRepositoryProvider).getAll(),
      format: state.config.format,
    );
    _replaceSeat(
      seat.copyWith(
        playerId: profile.playerId,
        username: profile.username,
        avatarUrl: identity.avatarUrl,
        isGuest: false,
        selectedDeckId: identity.deckId,
        commanderName: identity.commanderName,
        commanderImageUrl: identity.commanderImageUrl,
        partnerCommanderName: identity.partnerCommanderName,
        partnerCommanderImageUrl: identity.partnerCommanderImageUrl,
        commanderColorIdentity: identity.colorIdentity,
        artOverrideName: null,
        artOverrideUrl: null,
      ),
    );
    return true;
  }

  /// Claim as guest with optional [name]. Guests skip deck pick.
  bool claimAsGuest(int seatIndex, {String? name}) {
    if (!_validSeat(seatIndex)) return false;
    final seat = state.seats[seatIndex];
    if (seat.isClaimed) return false;

    final guestId = 'guest-${const Uuid().v4()}';
    final trimmed = name?.trim();
    _replaceSeat(
      seat.copyWith(
        playerId: guestId,
        username: (trimmed == null || trimmed.isEmpty) ? 'Guest' : trimmed,
        avatarUrl: null,
        isGuest: true,
        selectedDeckId: null,
        commanderName: null,
        commanderImageUrl: null,
        partnerCommanderName: null,
        partnerCommanderImageUrl: null,
        commanderColorIdentity: const <String>[],
        artOverrideName: null,
        artOverrideUrl: null,
      ),
    );
    return true;
  }

  /// Claim from a sit-code scan (profile id + name + avatar). No Wi‑Fi session.
  bool claimFromSitCode({
    required int seatIndex,
    required String playerId,
    required String username,
    String? avatarUrl,
  }) {
    if (!_validSeat(seatIndex)) return false;
    final seat = state.seats[seatIndex];
    if (seat.isClaimed) return false;
    final id = playerId.trim();
    if (id.isEmpty) return false;
    if (_profileAlreadySeated(id)) return false;

    final local = _ref.read(profileRepositoryProvider).getProfile();
    final scannedAvatar = _trimmedOrNull(avatarUrl);
    String? deckId;
    String? commanderName;
    String? commanderImageUrl;
    String? partnerCommanderName;
    String? partnerCommanderImageUrl;
    var colors = const <String>[];
    var avatar = scannedAvatar;
    // This phone only has decks for the local profile. Another player's
    // code contributes their photo and nothing else.
    if (local != null && local.playerId == id) {
      final identity = oneViewProfileSeatIdentity(
        profile: local,
        decks: _ref.read(deckRepositoryProvider).getAll(),
        format: state.config.format,
      );
      deckId = identity.deckId;
      commanderName = identity.commanderName;
      commanderImageUrl = identity.commanderImageUrl;
      partnerCommanderName = identity.partnerCommanderName;
      partnerCommanderImageUrl = identity.partnerCommanderImageUrl;
      colors = identity.colorIdentity;
      avatar ??= identity.avatarUrl;
    }

    _replaceSeat(
      seat.copyWith(
        playerId: id,
        username: username.trim().isEmpty ? 'Player' : username.trim(),
        avatarUrl: avatar,
        isGuest: false,
        selectedDeckId: deckId,
        commanderName: commanderName,
        commanderImageUrl: commanderImageUrl,
        partnerCommanderName: partnerCommanderName,
        partnerCommanderImageUrl: partnerCommanderImageUrl,
        commanderColorIdentity: colors,
        artOverrideName: null,
        artOverrideUrl: null,
      ),
    );
    return true;
  }

  void applyDeck({required int seatIndex, required PlayerDeck deck}) {
    if (!_validSeat(seatIndex)) return;
    final seat = state.seats[seatIndex];
    if (seat.isEmpty || seat.isGuest) return;

    final profile = _ref.read(profileRepositoryProvider).getProfile();
    if (state.playHasBegun) return;
    if (profile == null ||
        seat.playerId != profile.playerId ||
        !deck.matchesLobbyFormat(state.config.format)) {
      return;
    }
    final commanderImageUrl =
        resolveDeckCommanderImageUrl(deck: deck, profile: profile) ??
        deck.commanderImageUrl;
    final partnerName =
        deck.hasPartner ? _trimmedOrNull(deck.partnerCommanderName) : null;
    final partnerImage =
        partnerName == null
            ? null
            : _trimmedOrNull(deck.partnerCommanderImageUrl);

    _replaceSeat(
      seat.copyWith(
        selectedDeckId: deck.id,
        artOverrideName: null,
        artOverrideUrl: null,
        commanderName: deck.commanderName,
        commanderImageUrl: commanderImageUrl,
        partnerCommanderName: partnerName,
        partnerCommanderImageUrl: partnerImage,
        commanderColorIdentity: List<String>.from(deck.commanderColorIdentity),
      ),
    );
  }

  /// Decorative card art for this seat, including guests.
  /// Commander identity stays on the deck or profile commander.
  void setCommanderVisual({
    required int seatIndex,
    required String name,
    required String? imageUrl,
    List<String> colorIdentity = const [],
  }) {
    if (!_validSeat(seatIndex)) return;
    final seat = state.seats[seatIndex];
    if (seat.isEmpty) return;
    final trimmed = name.trim();
    if (trimmed.isEmpty && (imageUrl == null || imageUrl.trim().isEmpty)) {
      return;
    }
    _replaceSeat(
      seat.copyWith(
        artOverrideName: trimmed.isEmpty ? seat.artOverrideName : trimmed,
        artOverrideUrl: imageUrl,
      ),
    );
  }

  void setSeatAppearance(int index, {Color? color, double? visibility}) {
    if (!_validSeat(index) || state.seats[index].isEmpty) return;
    final seat = state.seats[index];
    final next = visibility?.clamp(0.0, 0.45);
    if ((color == null || color == seat.seatColor) &&
        (next == null || next == seat.artVisibility)) {
      return;
    }
    _replaceSeat(seat.copyWith(seatColor: color, artVisibility: next));
  }

  void clearCommanderVisual(int seatIndex) {
    if (!_validSeat(seatIndex)) return;
    final seat = state.seats[seatIndex];
    if (seat.isEmpty) return;
    _replaceSeat(seat.copyWith(artOverrideName: null, artOverrideUrl: null));
  }

  void clearDeck(int seatIndex) {
    if (!_validSeat(seatIndex)) return;
    if (state.playHasBegun) return;
    final seat = state.seats[seatIndex];
    if (seat.isEmpty ||
        seat.isGuest ||
        seat.playerId !=
            _ref.read(profileRepositoryProvider).getProfile()?.playerId) {
      return;
    }
    _replaceSeat(
      seat.copyWith(
        selectedDeckId: null,
        commanderName: null,
        commanderImageUrl: null,
        partnerCommanderName: null,
        partnerCommanderImageUrl: null,
        artOverrideName: null,
        artOverrideUrl: null,
        commanderColorIdentity: const <String>[],
      ),
    );
  }

  /// Rename a claimed seat. A blank name is ignored.
  ///
  /// A table nickname is local to this session; profile identity is unchanged.
  Future<void> renameSeat(int seatIndex, String name) async {
    if (!_validSeat(seatIndex)) return;
    final seat = state.seats[seatIndex];
    if (!seat.isClaimed) return;
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed == seat.username) return;
    _replaceSeat(seat.copyWith(username: trimmed));
  }

  List<OneViewSeat> _seatsWithoutOutgoing(int seatIndex, {String? playerId}) {
    final life = state.config.startingLife;
    return [
      for (final seat in state.seats)
        if (seat.index == seatIndex)
          OneViewSeat.empty(index: seatIndex, startingLife: life)
        else
          seat.copyWith(
            commanderDamageFrom: Map.of(seat.commanderDamageFrom)
              ..remove(seatIndex),
            partnerDamageFrom: Map.of(seat.partnerDamageFrom)
              ..remove(seatIndex),
            departedCommanderDamageFrom:
                playerId == null
                    ? seat.departedCommanderDamageFrom
                    : (Map.of(seat.departedCommanderDamageFrom)
                      ..remove(playerId)),
            departedPartnerDamageFrom:
                playerId == null
                    ? seat.departedPartnerDamageFrom
                    : (Map.of(seat.departedPartnerDamageFrom)
                      ..remove(playerId)),
          ),
    ];
  }

  /// Misclaimed seat: remove this identity and the damage they dealt.
  void clearSeat(int seatIndex) {
    if (!_validSeat(seatIndex)) return;
    final leaving = state.seats[seatIndex];
    _commit(
      state.copyWith(
        seats: _seatsWithoutOutgoing(seatIndex, playerId: leaving.playerId),
        departed: [
          for (final player in state.departed)
            if (player.playerId != leaving.playerId) player,
        ],
      ),
    );
  }

  /// Player left a real match. Keep their damage so opponents stay eliminated.
  void leaveSeat(int seatIndex) {
    if (!_validSeat(seatIndex)) return;
    final leaving = state.seats[seatIndex];
    if (leaving.isEmpty) return;
    if (!state.playHasBegun) {
      clearSeat(seatIndex);
      return;
    }
    final life = state.config.startingLife;
    final playerId = leaving.playerId!;
    final seats = <OneViewSeat>[];
    for (final seat in state.seats) {
      if (seat.index == seatIndex) {
        seats.add(OneViewSeat.empty(index: seatIndex, startingLife: life));
        continue;
      }
      final primary = seat.commanderDamageFrom[seatIndex] ?? 0;
      final partner = seat.partnerDamageFrom[seatIndex] ?? 0;
      final departedPrimary = Map<String, int>.of(
        seat.departedCommanderDamageFrom,
      );
      final departedPartner = Map<String, int>.of(
        seat.departedPartnerDamageFrom,
      );
      if (primary > 0) departedPrimary[playerId] = primary;
      if (partner > 0) departedPartner[playerId] = partner;
      seats.add(
        seat.copyWith(
          commanderDamageFrom: Map.of(seat.commanderDamageFrom)
            ..remove(seatIndex),
          partnerDamageFrom: Map.of(seat.partnerDamageFrom)..remove(seatIndex),
          departedCommanderDamageFrom: departedPrimary,
          departedPartnerDamageFrom: departedPartner,
        ),
      );
    }
    final departed = [
      for (final player in state.departed)
        if (player.playerId != playerId) player,
      OneViewDepartedPlayer.fromSeat(leaving, state.seats),
    ];
    _commit(state.copyWith(seats: seats, departed: departed));
  }

  void adjustDepartedCommanderDamage({
    required int targetSeatIndex,
    required String fromPlayerId,
    required int delta,
    bool fromPartner = false,
  }) {
    if (!state.commanderDamageEnabled) return;
    if (!_validSeat(targetSeatIndex)) return;
    final seat = state.seats[targetSeatIndex];
    if (seat.isEmpty) return;
    if (!state.departed.any((p) => p.playerId == fromPlayerId)) return;
    final map = Map<String, int>.from(
      fromPartner
          ? seat.departedPartnerDamageFrom
          : seat.departedCommanderDamageFrom,
    );
    final previous = map[fromPlayerId] ?? 0;
    final next = (previous + delta).clamp(0, 99);
    final appliedDelta = next - previous;
    if (appliedDelta == 0) return;
    if (next == 0) {
      map.remove(fromPlayerId);
    } else {
      map[fromPlayerId] = next;
    }
    var updated =
        fromPartner
            ? seat.copyWith(departedPartnerDamageFrom: map)
            : seat.copyWith(departedCommanderDamageFrom: map);
    if (state.config.commanderDamageReducesLife) {
      updated = updated.copyWith(
        life: (updated.life - appliedDelta).clamp(-999, 999),
      );
    }
    _replaceSeat(updated, markPlay: true);
  }

  void adjustLife(int seatIndex, int delta) {
    if (!_validSeat(seatIndex)) return;
    final seat = state.seats[seatIndex];
    final next = (seat.life + delta).clamp(-999, 999);
    if (next == seat.life) return;
    _replaceSeat(seat.copyWith(life: next), markPlay: true);
  }

  void setLife(int seatIndex, int life) {
    if (!_validSeat(seatIndex)) return;
    _replaceSeat(
      state.seats[seatIndex].copyWith(life: life.clamp(-999, 999)),
      markPlay: true,
    );
  }

  void adjustPoison(int seatIndex, int delta) {
    if (!_validSeat(seatIndex)) return;
    final seat = state.seats[seatIndex];
    final next = (seat.poison + delta).clamp(0, 99);
    if (next == seat.poison) return;
    _replaceSeat(seat.copyWith(poison: next), markPlay: true);
  }

  void adjustCommanderDamage({
    required int targetSeatIndex,
    required int fromSeatIndex,
    required int delta,
    bool fromPartner = false,
  }) {
    if (!state.commanderDamageEnabled) return;
    if (!_validSeat(targetSeatIndex) || !_validSeat(fromSeatIndex)) return;
    final seat = state.seats[targetSeatIndex];
    final source = state.seats[fromSeatIndex];
    if (targetSeatIndex == fromSeatIndex || seat.isEmpty || source.isEmpty) {
      return;
    }
    if (fromPartner && !source.hasPartner) return;
    final map = Map<int, int>.from(
      fromPartner ? seat.partnerDamageFrom : seat.commanderDamageFrom,
    );
    final previous = map[fromSeatIndex] ?? 0;
    final next = (previous + delta).clamp(0, 99);
    final appliedDelta = next - previous;
    if (appliedDelta == 0) return;
    if (next == 0) {
      map.remove(fromSeatIndex);
    } else {
      map[fromSeatIndex] = next;
    }
    var updated =
        fromPartner
            ? seat.copyWith(partnerDamageFrom: map)
            : seat.copyWith(commanderDamageFrom: map);
    if (state.config.commanderDamageReducesLife) {
      updated = updated.copyWith(
        life: (updated.life - appliedDelta).clamp(-999, 999),
      );
    }
    _replaceSeat(updated, markPlay: true);
  }

  /// Add empty seats mid-game (up to max).
  void addSeats(int count) {
    if (count <= 0) return;
    final life = state.config.startingLife;
    final seats = List<OneViewSeat>.from(state.seats);
    final room = GameConstants.maxLobbyPlayers - seats.length;
    final add = count.clamp(0, room);
    for (var i = 0; i < add; i++) {
      seats.add(OneViewSeat.empty(index: seats.length, startingLife: life));
    }
    _commit(
      state.copyWith(
        seats: seats,
        config: state.config.copyWith(maxPlayers: seats.length),
        layout: _layoutForCount(seats.length),
      ),
    );
  }

  /// Remove last seat when empty, or [seatIndex] after confirm by caller.
  bool removeSeat(int seatIndex) {
    if (!_validSeat(seatIndex)) return false;
    if (state.seats.length <= 1) return false;
    var working = state;
    final leaving = working.seats[seatIndex];
    var departed = List<OneViewDepartedPlayer>.from(working.departed);
    var seatsNow = List<OneViewSeat>.from(working.seats);
    if (leaving.isClaimed && working.playHasBegun && leaving.playerId != null) {
      final playerId = leaving.playerId!;
      seatsNow = [
        for (final seat in seatsNow)
          if (seat.index == seatIndex)
            seat
          else
            seat.copyWith(
              commanderDamageFrom: Map.of(seat.commanderDamageFrom)
                ..remove(seatIndex),
              partnerDamageFrom: Map.of(seat.partnerDamageFrom)
                ..remove(seatIndex),
              departedCommanderDamageFrom: {
                ...seat.departedCommanderDamageFrom,
                if ((seat.commanderDamageFrom[seatIndex] ?? 0) > 0)
                  playerId: seat.commanderDamageFrom[seatIndex]!,
              },
              departedPartnerDamageFrom: {
                ...seat.departedPartnerDamageFrom,
                if ((seat.partnerDamageFrom[seatIndex] ?? 0) > 0)
                  playerId: seat.partnerDamageFrom[seatIndex]!,
              },
            ),
      ];
      departed = [
        for (final player in departed)
          if (player.playerId != playerId) player,
        OneViewDepartedPlayer.fromSeat(leaving, state.seats),
      ];
    }
    seatsNow = List<OneViewSeat>.from(seatsNow)..removeAt(seatIndex);
    final reindexed = <OneViewSeat>[];
    for (var i = 0; i < seatsNow.length; i++) {
      final s = seatsNow[i];
      reindexed.add(
        OneViewSeat(
          index: i,
          playerId: s.playerId,
          username: s.username,
          avatarUrl: s.avatarUrl,
          isGuest: s.isGuest,
          selectedDeckId: s.selectedDeckId,
          commanderName: s.commanderName,
          commanderImageUrl: s.commanderImageUrl,
          partnerCommanderName: s.partnerCommanderName,
          partnerCommanderImageUrl: s.partnerCommanderImageUrl,
          artOverrideName: s.artOverrideName,
          artOverrideUrl: s.artOverrideUrl,
          commanderColorIdentity: s.commanderColorIdentity,
          life: s.life,
          poison: s.poison,
          commanderDamageFrom: _remapDamageKeys(
            s.commanderDamageFrom,
            seatIndex,
          ),
          partnerDamageFrom: _remapDamageKeys(s.partnerDamageFrom, seatIndex),
          departedCommanderDamageFrom: s.departedCommanderDamageFrom,
          departedPartnerDamageFrom: s.departedPartnerDamageFrom,
          teamIndex: s.teamIndex,
          flipped: s.flipped,
          extraCounters: s.extraCounters,
          seatColor: s.seatColor,
          artVisibility: s.artVisibility,
        ),
      );
    }
    _commit(
      working.copyWith(
        seats: reindexed,
        departed: departed,
        config: working.config.copyWith(maxPlayers: reindexed.length),
        layout: _layoutForCount(reindexed.length),
      ),
    );
    return true;
  }

  OneViewSeatLayout _layoutForCount(int count) {
    if (state.layout.fits(count)) return state.layout;
    return OneViewSeatLayout.defaultFor(count);
  }

  void resetLifeTotals() {
    final life = state.config.startingLife;
    _commit(
      state.copyWith(
        seats:
            state.seats
                .map(
                  (s) => s.copyWith(
                    life: life,
                    poison: 0,
                    commanderDamageFrom: const {},
                    partnerDamageFrom: const {},
                    departedCommanderDamageFrom: const {},
                    departedPartnerDamageFrom: const {},
                    extraCounters: const {},
                  ),
                )
                .toList(),
      ),
    );
  }

  void rotateSeat(int seatIndex) {
    if (!_validSeat(seatIndex)) return;
    final seat = state.seats[seatIndex];
    _replaceSeat(seat.copyWith(flipped: !seat.flipped));
  }

  void adjustExtraCounter(int seatIndex, String counter, int delta) {
    if (!_validSeat(seatIndex) ||
        state.seats[seatIndex].isEmpty ||
        counter.trim().isEmpty) {
      return;
    }
    final seat = state.seats[seatIndex];
    final counters = Map<String, int>.of(seat.extraCounters);
    final next = ((counters[counter] ?? 0) + delta).clamp(0, 999);
    if (next == 0) {
      counters.remove(counter);
    } else {
      counters[counter] = next;
    }
    _replaceSeat(seat.copyWith(extraCounters: counters), markPlay: true);
  }

  void assignTeam(int seatIndex, int teamIndex) {
    if (!_validSeat(seatIndex)) return;
    final seat = state.seats[seatIndex];
    _replaceSeat(seat.copyWith(teamIndex: teamIndex.clamp(0, 4)));
  }

  Map<int, int> _remapDamageKeys(Map<int, int> src, int removedIndex) {
    final out = <int, int>{};
    src.forEach((from, dmg) {
      if (from == removedIndex) return;
      final newKey = from > removedIndex ? from - 1 : from;
      out[newKey] = dmg;
    });
    return out;
  }

  bool _validSeat(int index) => index >= 0 && index < state.seats.length;

  // Damage on archived targets is keyed by player ID, never by a reusable chair.
  OneViewSeat _restoreSources(OneViewSeat seat, List<OneViewSeat> active) {
    final primary = Map.of(seat.commanderDamageFrom);
    final partner = Map.of(seat.partnerDamageFrom);
    final oldPrimary = Map.of(seat.departedCommanderDamageFrom);
    final oldPartner = Map.of(seat.departedPartnerDamageFrom);
    for (final source in active.where((s) => s.isClaimed)) {
      final a = oldPrimary.remove(source.playerId);
      final b = oldPartner.remove(source.playerId);
      if (a != null) primary[source.index] = (primary[source.index] ?? 0) + a;
      if (b != null) partner[source.index] = (partner[source.index] ?? 0) + b;
    }
    return seat.copyWith(
      commanderDamageFrom: primary,
      partnerDamageFrom: partner,
      departedCommanderDamageFrom: oldPrimary,
      departedPartnerDamageFrom: oldPartner,
    );
  }

  void _replaceSeat(OneViewSeat seat, {bool markPlay = false}) {
    final prior =
        state.departed.where((d) => d.playerId == seat.playerId).firstOrNull;
    if (prior != null && state.seats[seat.index].isEmpty) {
      final restored =
          prior.snapshot == null
              ? seat.copyWith(
                commanderName: prior.commanderName,
                partnerCommanderName: prior.partnerCommanderName,
              )
              : OneViewSeat.fromJson({
                ...prior.snapshot!.toJson(),
                'index': seat.index,
                'flipped': seat.flipped,
              });
      final active = List.of(state.seats)..[seat.index] = restored;
      _commit(
        state.copyWith(
          seats: [for (final target in active) _restoreSources(target, active)],
          departed: List.of(state.departed)..remove(prior),
        ),
      );
      return;
    }
    final seats = List<OneViewSeat>.from(state.seats);
    seats[seat.index] = seat;
    _commit(state.copyWith(seats: seats), markPlay: markPlay);
  }
}

final oneViewProvider = StateNotifierProvider<OneViewNotifier, OneViewState>((
  ref,
) {
  return OneViewNotifier(ref);
});
