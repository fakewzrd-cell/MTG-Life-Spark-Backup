import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import '../game/progression_service.dart';

/// Offline cross-phone XP handoff for sit-code seats (no cloud / Wi‑Fi game).
///
/// v2 claims are Ed25519-signed by the table phone after the recipient paired
/// with that phone's public key. A valid signature proves the paired issuer
/// produced this payload. It does **not** prove a real match occurred.
/// Unsigned legacy `lifespark-xp:` JSON is rejected.
class OneViewXpClaim {
  OneViewXpClaim._();

  static const schemePrefix = 'lifespark-xp:';
  static const currentVersion = 2;

  static Map<String, dynamic> payloadMap({
    required String hostId,
    required String matchId,
    required String playerId,
    required String username,
    required bool won,
    bool hasWinner = true,
    required int playerCount,
    required String format,
    required int startingLife,
    String? commanderName,
    List<String> opponentNames = const [],
    int durationSeconds = 0,
    String? issuedAt,
  }) {
    return <String, dynamic>{
      'v': currentVersion,
      'hostId': hostId,
      'matchId': matchId,
      'pid': playerId,
      'name': username,
      'won': won,
      'hasWinner': hasWinner,
      'playerCount': playerCount,
      'format': format,
      'startingLife': startingLife,
      if (commanderName != null && commanderName.isNotEmpty)
        'commander': commanderName,
      if (opponentNames.isNotEmpty) 'opponents': opponentNames,
      if (durationSeconds > 0) 'durationSec': durationSeconds,
      'issuedAt': issuedAt ?? DateTime.now().toUtc().toIso8601String(),
    };
  }

  static String canonicalJson(Map<String, dynamic> payload) {
    final copy = Map<String, dynamic>.from(payload)..remove('sig');
    return jsonEncode(_sort(copy));
  }

  static Object? _sort(Object? value) {
    if (value is Map) {
      final keys = value.keys.map((k) => k.toString()).toList()..sort();
      return {for (final key in keys) key: _sort(value[key])};
    }
    if (value is List) return [for (final item in value) _sort(item)];
    return value;
  }

  static Future<String> sign({
    required Map<String, dynamic> payload,
    required SimpleKeyPair keyPair,
  }) async {
    final algorithm = Ed25519();
    final message = utf8.encode(canonicalJson(payload));
    final signature = await algorithm.sign(message, keyPair: keyPair);
    final signed = Map<String, dynamic>.from(payload)
      ..['sig'] = base64Encode(signature.bytes);
    return '$schemePrefix${jsonEncode(signed)}';
  }

  static Future<String> buildSigned({
    required String hostId,
    required SimpleKeyPair keyPair,
    required String matchId,
    required String playerId,
    required String username,
    required bool won,
    bool hasWinner = true,
    required int playerCount,
    required String format,
    required int startingLife,
    String? commanderName,
    List<String> opponentNames = const [],
    int durationSeconds = 0,
  }) {
    return sign(
      payload: payloadMap(
        hostId: hostId,
        matchId: matchId,
        playerId: playerId,
        username: username,
        won: won,
        hasWinner: hasWinner,
        playerCount: playerCount,
        format: format,
        startingLife: startingLife,
        commanderName: commanderName,
        opponentNames: opponentNames,
        durationSeconds: durationSeconds,
      ),
      keyPair: keyPair,
    );
  }

  /// Structural parse. Unsigned legacy payloads return [legacyUnsigned].
  static OneViewXpClaimInspect inspect(String raw) {
    final trimmed = raw.trim();
    if (!trimmed.startsWith(schemePrefix)) {
      return const OneViewXpClaimInspect(status: OneViewXpClaimParseStatus.invalid);
    }
    final body = trimmed.substring(schemePrefix.length);
    try {
      final json = jsonDecode(body);
      if (json is! Map) {
        return const OneViewXpClaimInspect(
          status: OneViewXpClaimParseStatus.invalid,
        );
      }
      final map = Map<String, dynamic>.from(json);
      final version = map['v'];
      final sig = (map['sig'] as String?)?.trim() ?? '';
      if (version != currentVersion || sig.isEmpty) {
        return const OneViewXpClaimInspect(
          status: OneViewXpClaimParseStatus.legacyUnsigned,
        );
      }
      final data = _dataFromMap(map, signature: sig);
      if (data == null) {
        return const OneViewXpClaimInspect(
          status: OneViewXpClaimParseStatus.invalid,
        );
      }
      return OneViewXpClaimInspect(
        status: OneViewXpClaimParseStatus.signed,
        data: data,
        signedPayload: map,
      );
    } catch (_) {
      return const OneViewXpClaimInspect(status: OneViewXpClaimParseStatus.invalid);
    }
  }

  /// Returns signed claim data only. Unsigned legacy claims are rejected.
  static OneViewXpClaimData? parse(String raw) {
    final inspected = inspect(raw);
    if (inspected.status != OneViewXpClaimParseStatus.signed) return null;
    return inspected.data;
  }

  static OneViewXpClaimData? _dataFromMap(
    Map<String, dynamic> json, {
    required String signature,
  }) {
    final matchId = (json['matchId'] as String?)?.trim() ?? '';
    final pid = (json['pid'] as String?)?.trim() ?? '';
    final hostId = (json['hostId'] as String?)?.trim() ?? '';
    if (matchId.isEmpty ||
        pid.isEmpty ||
        hostId.isEmpty ||
        matchId.length > 128 ||
        pid.length > 128 ||
        hostId.length > 128) {
      return null;
    }
    final count = json['playerCount'];
    final life = json['startingLife'];
    final duration = json['durationSec'] ?? 0;
    if (count is! int ||
        count < 2 ||
        count > 6 ||
        life is! int ||
        life < 1 ||
        life > 999 ||
        duration is! int ||
        duration < 0) {
      return null;
    }
    if (json['won'] is! bool ||
        (json['hasWinner'] == false && json['won'] == true)) {
      return null;
    }
    try {
      if (base64Decode(signature).length != 64) return null;
    } catch (_) {
      return null;
    }
    final opponents = json['opponents'];
    return OneViewXpClaimData(
      matchId: matchId,
      playerId: pid,
      hostId: hostId,
      username:
          ((json['name'] as String?)?.trim().isNotEmpty ?? false)
              ? (json['name'] as String).trim()
              : 'Player',
      won: json['won'] as bool,
      hasWinner: json['hasWinner'] as bool? ?? true,
      playerCount: count,
      format: (json['format'] as String?)?.trim() ?? 'Commander',
      startingLife: life,
      commanderName: (json['commander'] as String?)?.trim(),
      opponentNames:
          opponents is List
              ? opponents.map((e) => e.toString()).toList()
              : const [],
      durationSeconds: duration,
      issuedAt: json['issuedAt'] as String?,
      signature: signature,
    );
  }

  static Future<bool> verify({
    required OneViewXpClaimData claim,
    required Map<String, dynamic> signedPayload,
    required String publicKeyB64,
  }) async {
    try {
      final publicBytes = base64Decode(publicKeyB64);
      if (publicBytes.length != 32) return false;
      final signatureBytes = base64Decode(claim.signature);
      if (signatureBytes.length != 64) return false;
      final algorithm = Ed25519();
      return await algorithm.verify(
        utf8.encode(canonicalJson(signedPayload)),
        signature: Signature(
          signatureBytes,
          publicKey: SimplePublicKey(publicBytes, type: KeyPairType.ed25519),
        ),
      );
    } catch (_) {
      return false;
    }
  }

  /// XP the claiming device should award (first-win bonus applied there).
  static int xpForClaim({
    required bool won,
    required bool isFirstWin,
    required int playerCount,
  }) {
    if (playerCount < 2 || playerCount > 6) return 0;
    var xp = kXpParticipate;
    if (won) {
      xp += kXpWin;
      if (isFirstWin) xp += kXpFirstWin;
    }
    return xp;
  }
}

enum OneViewXpClaimParseStatus { signed, legacyUnsigned, invalid }

class OneViewXpClaimInspect {
  const OneViewXpClaimInspect({
    required this.status,
    this.data,
    this.signedPayload,
  });

  final OneViewXpClaimParseStatus status;
  final OneViewXpClaimData? data;
  final Map<String, dynamic>? signedPayload;
}

class OneViewXpClaimData {
  const OneViewXpClaimData({
    required this.matchId,
    required this.playerId,
    required this.hostId,
    required this.username,
    required this.won,
    this.hasWinner = true,
    required this.playerCount,
    required this.format,
    required this.startingLife,
    this.commanderName,
    this.opponentNames = const [],
    this.durationSeconds = 0,
    this.issuedAt,
    required this.signature,
  });

  final String matchId;
  final String playerId;
  final String hostId;
  final String username;
  final bool won;
  final bool hasWinner;
  final int playerCount;
  final String format;
  final int startingLife;
  final String? commanderName;
  final List<String> opponentNames;
  final int durationSeconds;
  final String? issuedAt;
  final String signature;

  String get claimKey => '$matchId:$playerId';

  bool get didWin => won;
}
