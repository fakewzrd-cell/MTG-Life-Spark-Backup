import 'dart:io';
import 'package:hive/hive.dart';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mgt_life_spark/core/game/progression_service.dart';
import 'package:mgt_life_spark/core/models/player_profile.dart';
import 'package:mgt_life_spark/core/one_view/one_view_issuer.dart';
import 'package:mgt_life_spark/core/one_view/one_view_xp_claim.dart';
import 'package:mgt_life_spark/core/one_view/one_view_xp_claim_repository.dart';
import 'package:mgt_life_spark/core/one_view/one_view_xp_claim_service.dart';

import 'support/test_match_repository.dart';
import 'support/test_profile_repository.dart';

void main() {
  late SimpleKeyPair keyPair;
  late String publicKey;
  const hostId = 'host-1';

  late Directory dir;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp();
    Hive.init(dir.path);
    await Hive.openBox<String>('oneViewXpClaims');
  });
  tearDown(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });

  setUpAll(() async {
    OneViewLocalStorage.hiveReady = false;
    keyPair = await Ed25519().newKeyPairFromSeed(
      Uint8List.fromList(List<int>.generate(32, (i) => i + 1)),
    );
    publicKey = base64Encode((await keyPair.extractPublicKey()).bytes);
  });

  Future<String> signed({
    bool won = true,
    bool hasWinner = true,
    int playerCount = 4,
    String playerId = 'p1',
    String matchId = 'm1',
  }) {
    return OneViewXpClaim.buildSigned(
      hostId: hostId,
      keyPair: keyPair,
      matchId: matchId,
      playerId: playerId,
      username: 'Alex',
      won: won,
      hasWinner: hasWinner,
      playerCount: playerCount,
      format: 'Commander',
      startingLife: 40,
      commanderName: 'Atraxa',
      opponentNames: const ['Bob', 'Cara'],
      durationSeconds: 1200,
    );
  }

  test('closed ledger cannot redeem', () async {
    await Hive.close();
    final profile = TestProfileRepository(
      profile: PlayerProfile(username: 'Alex', playerId: 'p1'),
    );
    final service = OneViewXpClaimService(
      profileRepo: profile,
      matchRepo: TestMatchRepository(),
      claimRepo: OneViewXpClaimRepository(),
      pairingStore: OneViewPairingStore(),
    );
    expect(
      (await service.applyRaw(await signed())).status,
      OneViewXpClaimStatus.storageUnavailable,
    );
    expect(profile.profile!.xp, 0);
  });

  test('signed build/parse round-trip', () async {
    final raw = await signed();
    expect(raw.startsWith(OneViewXpClaim.schemePrefix), isTrue);
    final parsed = OneViewXpClaim.parse(raw);
    expect(parsed, isNotNull);
    expect(parsed!.matchId, 'm1');
    expect(parsed.playerId, 'p1');
    expect(parsed.hostId, hostId);
    expect(parsed.username, 'Alex');
    expect(parsed.won, isTrue);
    expect(parsed.playerCount, 4);
    expect(parsed.commanderName, 'Atraxa');
    expect(parsed.opponentNames, ['Bob', 'Cara']);
    expect(parsed.claimKey, 'm1:p1');
    final inspected = OneViewXpClaim.inspect(raw);
    expect(
      await OneViewXpClaim.verify(
        claim: parsed,
        signedPayload: inspected.signedPayload!,
        publicKeyB64: publicKey,
      ),
      isTrue,
    );
  });

  test('xpForClaim matches progression constants', () {
    expect(
      OneViewXpClaim.xpForClaim(won: false, isFirstWin: false, playerCount: 4),
      kXpParticipate,
    );
    expect(
      OneViewXpClaim.xpForClaim(won: true, isFirstWin: false, playerCount: 4),
      kXpParticipate + kXpWin,
    );
    expect(
      OneViewXpClaim.xpForClaim(won: true, isFirstWin: true, playerCount: 4),
      kXpParticipate + kXpWin + kXpFirstWin,
    );
    expect(
      OneViewXpClaim.xpForClaim(won: true, isFirstWin: true, playerCount: 1),
      0,
    );
  });

  test('rejects non-claim payloads and unsigned legacy claims', () async {
    expect(OneViewXpClaim.parse('lifespark-sit:{}'), isNull);
    expect(OneViewXpClaim.parse('garbage'), isNull);
    const legacy =
        'lifespark-xp:{"matchId":"m1","pid":"p1","name":"Alex","won":true,"playerCount":4,"format":"Commander","startingLife":40}';
    expect(
      OneViewXpClaim.inspect(legacy).status,
      OneViewXpClaimParseStatus.legacyUnsigned,
    );
    expect(OneViewXpClaim.parse(legacy), isNull);
  });

  test(
    'unresolved claims do not imply a loss and invalid player counts are rejected',
    () async {
      Future<String> build(int count) => OneViewXpClaim.buildSigned(
        hostId: hostId,
        keyPair: keyPair,
        matchId: 'm1',
        playerId: 'p1',
        username: 'A',
        won: false,
        hasWinner: false,
        playerCount: count,
        format: 'Commander',
        startingLife: 40,
      );
      expect(OneViewXpClaim.parse(await build(2))?.hasWinner, isFalse);
      expect(OneViewXpClaim.parse(await build(7)), isNull);
      expect(OneViewXpClaim.parse(await build(1)), isNull);
    },
  );

  test('tampered signed claims fail verification', () async {
    final raw = await signed();
    final tampered = raw.replaceFirst('"won":true', '"won":false');
    final inspected = OneViewXpClaim.inspect(tampered);
    expect(inspected.data, isNotNull);
    expect(
      await OneViewXpClaim.verify(
        claim: inspected.data!,
        signedPayload: inspected.signedPayload!,
        publicKeyB64: publicKey,
      ),
      isFalse,
    );
  });

  test(
    'pairing, recipient binding, replay, and crash retry stay exactly once',
    () async {
      final pairing = OneViewPairingStore();
      await pairing.init();
      await pairing.pair(hostId: hostId, publicKey: publicKey);
      final claims = OneViewXpClaimRepository();
      await claims.init();
      final profile = TestProfileRepository(
        profile: PlayerProfile(username: 'Alex', playerId: 'p1'),
      );
      final matches = TestMatchRepository();
      var failOnce = true;
      final service = OneViewXpClaimService(
        profileRepo: profile,
        matchRepo: matches,
        claimRepo: claims,
        pairingStore: pairing,
        failAfter: (stage) async {
          if (failOnce && stage == OneViewClaimRedeemStage.matchSaved) {
            failOnce = false;
            throw StateError('injected');
          }
        },
      );

      final raw = await signed();
      final first = await service.applyRaw(raw);
      expect(first.status, OneViewXpClaimStatus.failed);
      expect(profile.profile!.xp, 0);

      await profile.addXp(1000);
      final retry = await service.applyRaw(raw);
      expect(retry.status, OneViewXpClaimStatus.applied);
      expect(retry.xpGained, kXpParticipate + kXpWin + kXpFirstWin);
      expect(profile.profile!.totalWins, 1);

      final replay = await service.applyRaw(raw);
      expect(replay.status, OneViewXpClaimStatus.alreadyClaimed);
      expect(profile.profile!.xp, 1000 + retry.xpGained);

      final unpaired = OneViewXpClaimService(
        profileRepo: profile,
        matchRepo: matches,
        claimRepo: OneViewXpClaimRepository(),
        pairingStore: OneViewPairingStore(),
      );
      expect(
        (await unpaired.applyRaw(
          await OneViewXpClaim.buildSigned(
            hostId: 'unpaired-host',
            keyPair: keyPair,
            matchId: 'm-unpaired',
            playerId: 'p1',
            username: 'Alex',
            won: true,
            playerCount: 4,
            format: 'Commander',
            startingLife: 40,
          ),
        )).status,
        OneViewXpClaimStatus.needsPairing,
      );

      final wrong = TestProfileRepository(
        profile: PlayerProfile(username: 'Other', playerId: 'other'),
      );
      final wrongService = OneViewXpClaimService(
        profileRepo: wrong,
        matchRepo: matches,
        claimRepo: OneViewXpClaimRepository(),
        pairingStore: pairing,
      );
      expect(
        (await wrongService.applyRaw(raw)).status,
        OneViewXpClaimStatus.wrongProfile,
      );
    },
  );

  test('claim redemption retries every journal stage exactly once', () async {
    for (final stage in [
      OneViewClaimRedeemStage.started,
      OneViewClaimRedeemStage.matchSaved,
      OneViewClaimRedeemStage.xpApplied,
    ]) {
      final pairing = OneViewPairingStore();
      await pairing.init();
      await pairing.pair(hostId: hostId, publicKey: publicKey);
      final claims = OneViewXpClaimRepository();
      await claims.init();
      final profile = TestProfileRepository(
        profile: PlayerProfile(username: 'Alex', playerId: 'p1'),
      );
      final matches = TestMatchRepository();
      var failOnce = true;
      final service = OneViewXpClaimService(
        profileRepo: profile,
        matchRepo: matches,
        claimRepo: claims,
        pairingStore: pairing,
        failAfter: (current) {
          if (failOnce && current == stage) {
            failOnce = false;
            return Future<void>.error(StateError('injected $stage'));
          }
          return Future<void>.value();
        },
      );
      final raw = await signed(playerId: 'p1', matchId: 'stage-${stage.name}');
      expect((await service.applyRaw(raw)).status, OneViewXpClaimStatus.failed);
      final retry = await service.applyRaw(raw);
      expect(retry.status, OneViewXpClaimStatus.applied);
      expect(profile.profile!.totalWins, 1);
      expect(
        (await service.applyRaw(raw)).status,
        OneViewXpClaimStatus.alreadyClaimed,
      );
      expect(profile.profile!.totalWins, 1);
    }
  });

  test('legacy applyRaw is rejected', () async {
    final pairing = OneViewPairingStore();
    await pairing.pair(hostId: hostId, publicKey: publicKey);
    final service = OneViewXpClaimService(
      profileRepo: TestProfileRepository(
        profile: PlayerProfile(username: 'Alex', playerId: 'p1'),
      ),
      matchRepo: TestMatchRepository(),
      claimRepo: OneViewXpClaimRepository(),
      pairingStore: pairing,
    );
    const legacy =
        'lifespark-xp:{"matchId":"m1","pid":"p1","name":"Alex","won":true,"playerCount":4,"format":"Commander","startingLife":40}';
    expect(
      (await service.applyRaw(legacy)).status,
      OneViewXpClaimStatus.legacyUnsigned,
    );
  });
}
