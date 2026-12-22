import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:hive/hive.dart';

/// Hive-backed One View stores only open boxes after app/test Hive setup.

class OneViewLocalStorage {
  OneViewLocalStorage._();

  static bool hiveReady = false;

  static Future<Set<String>> openOptionalBoxes() async {
    final failed = <String>{};
    for (final name in [
      'oneViewXpClaims',
      'oneViewIssuer',
      'oneViewPairing',
      'oneViewFinalization',
      'oneViewSession',
      'oneViewOutgoingXp',
    ]) {
      try {
        await Hive.openBox<String>(name);
      } catch (_) {
        failed.add(name);
      }
    }
    return failed;
  }

  static Future<void> _tail = Future.value();
  static Future<T> serializeReward<T>(Future<T> Function() work) {
    final result = _tail.then((_) => work());
    _tail = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }
}

/// On-device Ed25519 issuer for One View XP claims.
///
/// The private seed lives in local Hive storage. It is never shipped in source
/// and never leaves this install except as a public key in a pairing QR.
class OneViewIssuerIdentity {
  const OneViewIssuerIdentity({
    required this.hostId,
    required this.publicKey,
    required this.keyPair,
  });

  final String hostId;
  final String publicKey;
  final SimpleKeyPair keyPair;
}

class OneViewIssuerStore {
  static const boxName = 'oneViewIssuer';
  static const _hostIdKey = 'hostId';
  static const _seedKey = 'seed';
  static const _publicKey = 'publicKey';

  OneViewIssuerIdentity? _cached;

  Future<void> init() async {
    await Hive.openBox<String>(boxName);
  }

  Future<OneViewIssuerIdentity> loadOrCreate() async {
    await init();
    if (_cached != null) return _cached!;
    final box = Hive.box<String>(boxName);
    var hostId = box.get(_hostIdKey);
    var seedB64 = box.get(_seedKey);
    var publicB64 = box.get(_publicKey);
    final algorithm = Ed25519();
    SimpleKeyPair keyPair;
    if (hostId == null || seedB64 == null || publicB64 == null) {
      final seed = Uint8List.fromList(
        List<int>.generate(32, (_) => Random.secure().nextInt(256)),
      );
      keyPair = await algorithm.newKeyPairFromSeed(seed);
      final publicKey = await keyPair.extractPublicKey();
      hostId = _hostIdFromPublic(publicKey.bytes);
      seedB64 = base64Encode(seed);
      publicB64 = base64Encode(publicKey.bytes);
      await box.putAll({
        _hostIdKey: hostId,
        _seedKey: seedB64,
        _publicKey: publicB64,
      });
    } else {
      keyPair = await algorithm.newKeyPairFromSeed(base64Decode(seedB64));
    }
    _cached = OneViewIssuerIdentity(
      hostId: hostId,
      publicKey: publicB64,
      keyPair: keyPair,
    );
    return _cached!;
  }

  Future<String> pairingPayload() async {
    final identity = await loadOrCreate();
    return OneViewPairingCode.build(
      hostId: identity.hostId,
      publicKey: identity.publicKey,
    );
  }
}

String _hostIdFromPublic(List<int> publicKey) {
  return base64UrlEncode(publicKey).replaceAll('=', '');
}

/// Pairing QR: host id + Ed25519 public key. No private material.
class OneViewPairingCode {
  OneViewPairingCode._();

  static const schemePrefix = 'lifespark-pair:';

  static String build({required String hostId, required String publicKey}) {
    return '$schemePrefix${jsonEncode({'v': 1, 'hostId': hostId, 'pk': publicKey})}';
  }

  static ({String hostId, String publicKey})? parse(String raw) {
    final trimmed = raw.trim();
    if (!trimmed.startsWith(schemePrefix)) return null;
    try {
      final json = jsonDecode(trimmed.substring(schemePrefix.length));
      if (json is! Map) return null;
      if (json['v'] != 1) return null;
      final hostId = (json['hostId'] as String?)?.trim() ?? '';
      final pk = (json['pk'] as String?)?.trim() ?? '';
      if (hostId.isEmpty ||
          pk.isEmpty ||
          hostId.length > 128 ||
          pk.length > 128) {
        return null;
      }
      final bytes = base64Decode(pk);
      if (bytes.length != 32) return null;
      return (hostId: hostId, publicKey: pk);
    } catch (_) {
      return null;
    }
  }
}

/// Recipient-side record of table phones this install has paired with.
class OneViewPairingStore {
  static const boxName = 'oneViewPairing';

  Future<void> init() async {
    await Hive.openBox<String>(boxName);
  }

  String? publicKeyFor(String hostId) => Hive.box<String>(boxName).get(hostId);

  Future<void> pair({required String hostId, required String publicKey}) async {
    await init();
    await Hive.box<String>(boxName).put(hostId, publicKey);
  }

  bool matches(String hostId, String publicKey) =>
      publicKeyFor(hostId) == publicKey;
}
