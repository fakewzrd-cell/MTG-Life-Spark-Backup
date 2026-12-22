import '../models/match_record.dart';
import '../persistence/match_repository.dart';
import '../persistence/profile_repository.dart';
import 'one_view_issuer.dart';
import 'one_view_xp_claim.dart';
import 'one_view_xp_claim_repository.dart';

enum OneViewXpClaimStatus {
  applied,
  alreadyClaimed,
  wrongProfile,
  noProfile,
  failed,
  storageUnavailable,
  needsPairing,
  unpairedIssuer,
  tampered,
  legacyUnsigned,
}

class OneViewXpClaimResult {
  const OneViewXpClaimResult({
    required this.status,
    this.xpGained = 0,
    this.leveledUp = false,
    this.newLevel,
  });

  final OneViewXpClaimStatus status;
  final int xpGained;
  final bool leveledUp;
  final int? newLevel;
}

typedef OneViewClaimFailHook =
    Future<void> Function(OneViewClaimRedeemStage stage);

/// Applies a scanned One View XP claim QR on this device.
class OneViewXpClaimService {
  OneViewXpClaimService({
    required ProfileRepository profileRepo,
    required MatchRepository matchRepo,
    required OneViewXpClaimRepository claimRepo,
    required OneViewPairingStore pairingStore,
    this.failAfter,
  }) : _profileRepo = profileRepo,
       _matchRepo = matchRepo,
       _claimRepo = claimRepo,
       _pairingStore = pairingStore;

  final ProfileRepository _profileRepo;
  final MatchRepository _matchRepo;
  final OneViewXpClaimRepository _claimRepo;
  final OneViewPairingStore _pairingStore;
  final OneViewClaimFailHook? failAfter;

  final Map<String, Future<OneViewXpClaimResult>> _inFlight = {};

  Future<OneViewXpClaimResult> applyRaw(String raw) async {
    final inspected = OneViewXpClaim.inspect(raw);
    switch (inspected.status) {
      case OneViewXpClaimParseStatus.legacyUnsigned:
        return const OneViewXpClaimResult(
          status: OneViewXpClaimStatus.legacyUnsigned,
        );
      case OneViewXpClaimParseStatus.invalid:
        return const OneViewXpClaimResult(status: OneViewXpClaimStatus.failed);
      case OneViewXpClaimParseStatus.signed:
        return apply(inspected.data!, signedPayload: inspected.signedPayload!);
    }
  }

  Future<OneViewXpClaimResult> apply(
    OneViewXpClaimData claim, {
    Map<String, dynamic>? signedPayload,
  }) => _inFlight.putIfAbsent(
    claim.claimKey,
    () => OneViewLocalStorage.serializeReward(
          () => _apply(claim, signedPayload: signedPayload),
        )
        .catchError(
          (Object _) => const OneViewXpClaimResult(
            status: OneViewXpClaimStatus.storageUnavailable,
          ),
        )
        .whenComplete(() {
          _inFlight.remove(claim.claimKey);
        }),
  );

  Future<void> _checkpoint(OneViewClaimRedeemStage stage) async {
    final hook = failAfter;
    if (hook != null) await hook(stage);
  }

  Future<OneViewXpClaimResult> _apply(
    OneViewXpClaimData claim, {
    Map<String, dynamic>? signedPayload,
  }) async {
    if (claim.playerCount < 2 ||
        claim.playerCount > 6 ||
        claim.startingLife < 1 ||
        claim.startingLife > 999 ||
        claim.durationSeconds < 0 ||
        (!claim.hasWinner && claim.won)) {
      return const OneViewXpClaimResult(status: OneViewXpClaimStatus.failed);
    }
    await _claimRepo.init();
    await _matchRepo.init();
    await _pairingStore.init();
    final profile = _profileRepo.getProfile();
    if (profile == null) {
      return const OneViewXpClaimResult(status: OneViewXpClaimStatus.noProfile);
    }
    if (profile.playerId != claim.playerId) {
      return const OneViewXpClaimResult(
        status: OneViewXpClaimStatus.wrongProfile,
      );
    }

    final paired = _pairingStore.publicKeyFor(claim.hostId);
    if (paired == null || paired.isEmpty) {
      return const OneViewXpClaimResult(
        status: OneViewXpClaimStatus.needsPairing,
      );
    }
    final payload =
        signedPayload ??
        OneViewXpClaim.payloadMap(
          hostId: claim.hostId,
          matchId: claim.matchId,
          playerId: claim.playerId,
          username: claim.username,
          won: claim.won,
          hasWinner: claim.hasWinner,
          playerCount: claim.playerCount,
          format: claim.format,
          startingLife: claim.startingLife,
          commanderName: claim.commanderName,
          opponentNames: claim.opponentNames,
          durationSeconds: claim.durationSeconds,
          issuedAt: claim.issuedAt,
        );
    final verified = await OneViewXpClaim.verify(
      claim: claim,
      signedPayload: payload,
      publicKeyB64: paired,
    );
    if (!verified) {
      return const OneViewXpClaimResult(status: OneViewXpClaimStatus.tampered);
    }

    final existing = _claimRepo.journalFor(claim.claimKey);
    if (existing?.isDone ?? false) {
      return const OneViewXpClaimResult(
        status: OneViewXpClaimStatus.alreadyClaimed,
      );
    }

    final won = claim.won;
    final xp =
        existing?.xpToAward ??
        OneViewXpClaim.xpForClaim(
          won: won,
          isFirstWin: won && profile.totalWins == 0,
          playerCount: claim.playerCount,
        );
    if (xp <= 0) {
      return const OneViewXpClaimResult(status: OneViewXpClaimStatus.failed);
    }

    var journal =
        existing ??
        OneViewClaimRedeemJournal(
          claimKey: claim.claimKey,
          stage: OneViewClaimRedeemStage.started,
          xpToAward: xp,
          commanderName: claim.commanderName,
          won: won,
          hasWinner: claim.hasWinner,
        );
    await _claimRepo.saveJournal(journal);

    try {
      await _checkpoint(OneViewClaimRedeemStage.started);
      if (journal.stage.index <= OneViewClaimRedeemStage.started.index) {
        if (!_matchRepo.hasMatch(claim.matchId)) {
          await _matchRepo.saveMatch(
            MatchRecord(
              matchId: claim.matchId,
              date: DateTime.now(),
              commanderName:
                  (claim.commanderName != null &&
                          claim.commanderName!.isNotEmpty)
                      ? claim.commanderName!
                      : 'Unknown',
              opponentNames: claim.opponentNames,
              result:
                  !claim.hasWinner
                      ? 'unresolved'
                      : won
                      ? 'win'
                      : 'loss',
              eliminationReason: 'survived',
              format: claim.format,
              durationMinutes: claim.durationSeconds ~/ 60,
              startingLifeTotal: claim.startingLife,
              playerCount: claim.playerCount,
              durationSeconds: claim.durationSeconds,
            ),
          );
        }
        journal = journal.copyWith(stage: OneViewClaimRedeemStage.matchSaved);
        await _claimRepo.saveJournal(journal);
        await _checkpoint(OneViewClaimRedeemStage.matchSaved);
      }

      if (journal.stage.index <= OneViewClaimRedeemStage.matchSaved.index) {
        final current = _profileRepo.getProfile()!;
        final oldLevel = current.level;
        await _profileRepo.applyOneViewReward(
          claim.claimKey,
          claim.playerId,
          journal.xpToAward,
          journal.commanderName?.isNotEmpty == true
              ? journal.commanderName!
              : 'Unknown',
          journal.hasWinner ? journal.won : null,
        );
        journal = journal.copyWith(stage: OneViewClaimRedeemStage.xpApplied);
        await _claimRepo.saveJournal(journal);
        await _checkpoint(OneViewClaimRedeemStage.xpApplied);
        await _claimRepo.markClaimed(claim.claimKey);
        final updated = _profileRepo.getProfile();
        return OneViewXpClaimResult(
          status: OneViewXpClaimStatus.applied,
          xpGained: journal.xpToAward,
          leveledUp: (updated?.level ?? oldLevel) > oldLevel,
          newLevel: updated?.level,
        );
      }

      await _claimRepo.markClaimed(claim.claimKey);
      final updated = _profileRepo.getProfile();
      return OneViewXpClaimResult(
        status: OneViewXpClaimStatus.applied,
        xpGained: journal.xpToAward,
        leveledUp: false,
        newLevel: updated?.level,
      );
    } catch (_) {
      return const OneViewXpClaimResult(status: OneViewXpClaimStatus.failed);
    }
  }
}
