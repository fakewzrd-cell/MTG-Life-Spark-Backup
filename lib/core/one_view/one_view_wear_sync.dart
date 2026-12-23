import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import 'one_view_state.dart';
import 'one_view_wear_protocol.dart';

class OneViewWearShare {
  const OneViewWearShare({
    this.sharing = false,
    this.spectator = false,
    this.matchId,
    this.seatIds = const [],
  });

  final bool sharing;
  final bool spectator;
  final String? matchId;
  final List<String> seatIds;

  OneViewWearShare copyWith({
    bool? sharing,
    bool? spectator,
    Object? matchId = _sentinel,
    List<String>? seatIds,
  }) {
    return OneViewWearShare(
      sharing: sharing ?? this.sharing,
      spectator: spectator ?? this.spectator,
      matchId:
          identical(matchId, _sentinel) ? this.matchId : matchId as String?,
      seatIds: seatIds ?? this.seatIds,
    );
  }
}

List<String> _claimedSeatIds(OneViewState table) => [
  for (final seat in table.seats)
    if (seat.isClaimed && seat.playerId != null && seat.playerId!.isNotEmpty)
      seat.playerId!,
];

/// Keep watch sharing on the live match. A new table starts with sharing off.
/// Rematch keeps sharing, including spectator mode.
OneViewWearShare reconcileOneViewWearShare({
  required OneViewWearShare saved,
  required OneViewState table,
}) {
  if (!saved.sharing || !table.started || table.matchId == null) {
    return const OneViewWearShare();
  }
  final liveIds = _claimedSeatIds(table);
  final sameMatch = saved.matchId != null && saved.matchId == table.matchId;
  final rematch =
      saved.seatIds.isNotEmpty && saved.seatIds.every(liveIds.contains);
  if (!sameMatch && !rematch) return const OneViewWearShare();
  return OneViewWearShare(
    sharing: true,
    spectator: saved.spectator,
    matchId: table.matchId,
    seatIds: liveIds,
  );
}

const _sentinel = Object();

class OneViewWearShareNotifier extends StateNotifier<OneViewWearShare> {
  OneViewWearShareNotifier() : super(const OneViewWearShare());

  void setSharing(bool sharing, {String? matchId}) {
    state = OneViewWearShare(
      sharing: sharing,
      spectator: sharing ? state.spectator : false,
      matchId: sharing ? (matchId ?? state.matchId) : null,
      seatIds: sharing ? state.seatIds : const [],
    );
  }

  void setSpectator(bool spectator) {
    state = state.copyWith(spectator: spectator);
  }

  void restore(OneViewWearShare share) {
    state = share;
  }
}

class OneViewWearShareStore {
  static const _fileName = 'one_view_wear_share.json';

  static Future<File> _file() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$_fileName');
  }

  static Future<OneViewWearShare?> read() async {
    try {
      final file = await _file();
      if (!await file.exists()) return null;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return null;
      final assigned = decoded['assignedPlayerId'] as String?;
      final rawSeatIds = decoded['seatIds'];
      return OneViewWearShare(
        sharing: decoded['sharing'] == true,
        spectator:
            decoded.containsKey('spectator')
                ? decoded['spectator'] == true
                : assigned == null || assigned.isEmpty,
        matchId: decoded['matchId'] as String?,
        seatIds: [
          if (rawSeatIds is List)
            for (final id in rawSeatIds)
              if (id is String && id.isNotEmpty) id,
          if (assigned != null && assigned.isNotEmpty) assigned,
        ],
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> write(OneViewWearShare share) async {
    try {
      final file = await _file();
      await file.writeAsString(
        jsonEncode({
          'sharing': share.sharing,
          'spectator': share.spectator,
          'matchId': share.matchId,
          'seatIds': share.seatIds,
        }),
      );
    } catch (_) {}
  }

  static Future<void> clear() async {
    try {
      final file = await _file();
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }
}

final oneViewWearShareProvider =
    StateNotifierProvider<OneViewWearShareNotifier, OneViewWearShare>(
      (ref) => OneViewWearShareNotifier(),
    );

final oneViewWearSyncProvider = Provider<OneViewWearSync>((ref) {
  final sync = OneViewWearSync(ref)..attach();
  ref.onDispose(sync.stop);
  return sync;
});

/// Publishes public One View state to a paired watch and applies approved
/// table edits. Sharing stays off until the host enables it. Track Turns
/// is never changed by the watch.
class OneViewWearSync {
  OneViewWearSync(this._ref);

  static const _channel = MethodChannel('app.lifespark.mtg/wear');
  final Ref _ref;
  final _seen = <String>{};
  var _seq = 0;
  var _attached = false;
  Timer? _heartbeat;

  static bool get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  void attach() {
    if (_attached || !_android) return;
    _attached = true;
    _channel.setMethodCallHandler(_onNative);
    unawaited(_boot());
    _ref.listen<OneViewState>(oneViewProvider, (_, next) {
      _reconcileShareWithTable(next);
      unawaited(publish());
    }, fireImmediately: true);
    _ref.listen<OneViewWearShare>(oneViewWearShareProvider, (_, next) {
      _reconcileShareWithTable(_ref.read(oneViewProvider));
      final share = _ref.read(oneViewWearShareProvider);
      unawaited(OneViewWearShareStore.write(share));
      _syncHeartbeat(share.sharing);
      unawaited(publish());
    });
    _syncHeartbeat(_ref.read(oneViewWearShareProvider).sharing);
  }

  void stop() {
    _attached = false;
    _heartbeat?.cancel();
    _heartbeat = null;
    _channel.setMethodCallHandler(null);
  }

  void _syncHeartbeat(bool sharing) {
    _heartbeat?.cancel();
    _heartbeat = null;
    if (!_attached || !sharing) return;
    _heartbeat = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!_attached) return;
      if (_ref.read(oneViewWearShareProvider).sharing) unawaited(publish());
    });
  }

  Future<void> _boot() async {
    final saved = await OneViewWearShareStore.read();
    if (!_attached) return;
    await _ref.read(oneViewProvider.notifier).resumeOrPrepare();
    if (!_attached) return;
    final next = reconcileOneViewWearShare(
      saved: saved ?? const OneViewWearShare(),
      table: _ref.read(oneViewProvider),
    );
    _applyShare(next);
    await OneViewWearShareStore.write(next);
    await publish();
  }

  void _reconcileShareWithTable(OneViewState table) {
    if (!_attached) return;
    _applyShare(
      reconcileOneViewWearShare(
        saved: _ref.read(oneViewWearShareProvider),
        table: table,
      ),
    );
  }

  void _applyShare(OneViewWearShare next) {
    final current = _ref.read(oneViewWearShareProvider);
    if (current.sharing == next.sharing &&
        current.spectator == next.spectator &&
        current.matchId == next.matchId &&
        current.seatIds.length == next.seatIds.length &&
        current.seatIds.every(next.seatIds.contains)) {
      return;
    }
    _ref.read(oneViewWearShareProvider.notifier).restore(next);
  }

  Future<void> detach() async {
    stop();
    _ref.read(oneViewWearShareProvider.notifier).setSharing(false);
    await OneViewWearShareStore.clear();
    await _clear();
  }

  Future<void> publish() async {
    if (!_attached || !_android) return;
    final table = _ref.read(oneViewProvider);
    final share = _ref.read(oneViewWearShareProvider);
    final now = DateTime.now().millisecondsSinceEpoch;
    _seq = now > _seq ? now : _seq + 1;
    final payload = OneViewWearProtocol.snapshot(
      table: table,
      seq: _seq,
      sharing: share.sharing,
      spectator: share.spectator,
    );
    try {
      await _channel.invokeMethod<void>('publish', jsonEncode(payload));
    } catch (_) {}
  }

  Future<void> _clear() async {
    if (!_android) return;
    try {
      await _channel.invokeMethod<void>('clear');
    } catch (_) {}
  }

  Future<dynamic> _onNative(MethodCall call) async {
    if (call.method != 'command') return null;
    final raw = call.arguments;
    final decoded = raw is String ? jsonDecode(raw) : raw;
    final command = OneViewWearProtocol.parseCommand(decoded);
    if (command == null) return {'ok': false, 'reason': 'badCommand'};
    final table = _ref.read(oneViewProvider);
    final share = _ref.read(oneViewWearShareProvider);
    final reason = OneViewWearProtocol.rejectReason(
      table: table,
      sharing: share.sharing,
      spectator: share.spectator,
      command: command,
      seenRequestIds: _seen,
    );
    if (reason != null) {
      return {'ok': false, 'reason': reason, 'requestId': command.requestId};
    }
    _seen.add(command.requestId);
    if (_seen.length > 64) _seen.remove(_seen.first);
    _apply(table, command);
    await publish();
    return {'ok': true, 'requestId': command.requestId};
  }

  void _apply(OneViewState table, OneViewWearCommand command) {
    final notifier = _ref.read(oneViewProvider.notifier);
    final seatIndex = table.seats.indexWhere(
      (seat) => seat.playerId == command.playerId,
    );
    if (seatIndex < 0) return;
    switch (command.op) {
      case 'life':
        notifier.adjustLife(seatIndex, command.delta);
      case 'poison':
        notifier.adjustPoison(seatIndex, command.delta);
      case 'counter':
        notifier.adjustExtraCounter(seatIndex, command.counter!, command.delta);
      case 'cmd':
        final from = table.seats.indexWhere(
          (seat) => seat.playerId == command.fromPlayerId,
        );
        notifier.adjustCommanderDamage(
          targetSeatIndex: seatIndex,
          fromSeatIndex: from,
          delta: command.delta,
          fromPartner: command.partner,
        );
      case 'turn':
        if (table.trackTurns) notifier.nextTurn();
    }
  }
}
