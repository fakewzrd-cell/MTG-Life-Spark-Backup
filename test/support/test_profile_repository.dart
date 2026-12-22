import 'package:mgt_life_spark/core/models/commander_stats.dart';
import 'package:mgt_life_spark/core/models/player_identity.dart';
import 'package:mgt_life_spark/core/models/player_profile.dart';
import 'package:mgt_life_spark/core/persistence/profile_repository.dart';

/// Lightweight profile repo for unit tests (no Hive).
class TestProfileRepository extends ProfileRepository {
  TestProfileRepository({this.profile}) {
    final p = profile;
    if (p != null && p.playerId.isEmpty) {
      p.playerId = generatePlayerId();
    }
  }

  PlayerProfile? profile;
  int commanderKillIncrements = 0;
  final stats = <String, CommanderStats>{};
  @override
  CommanderStats? getCommanderStats(String name) => stats[name];
  @override
  Future<void> saveCommanderStats(CommanderStats value) async {
    stats[value.commanderName] = value;
  }

  int saveCount = 0;

  @override
  PlayerProfile? getProfile() {
    final p = profile;
    if (p != null && p.playerId.isEmpty) {
      p.playerId = generatePlayerId();
    }
    return p;
  }

  @override
  Future<void> incrementCommanderKills() async {
    commanderKillIncrements++;
  }

  @override
  Future<void> saveProfile(PlayerProfile profile) async {
    saveCount++;
    this.profile = profile;
  }

  @override
  Future<void> addXp(int amount) async {
    if (amount <= 0) return;
    final current = getProfile();
    if (current == null) return;
    current.xp += amount;
    current.level = 1 + (current.xp ~/ 100);
    await saveProfile(current);
  }

  @override
  Future<void> recordMatchResult({
    required String commanderName,
    required bool won,
    required int xpGained,
  }) async {
    final current = getProfile();
    if (current == null) return;
    current.xp += xpGained;
    current.totalGamesPlayed += 1;
    if (won) {
      current.totalWins += 1;
      current.currentWinStreak += 1;
    } else {
      current.totalLosses += 1;
      current.currentWinStreak = 0;
    }
    current.level = 1 + (current.xp ~/ 100);
    await saveProfile(current);
  }
}
