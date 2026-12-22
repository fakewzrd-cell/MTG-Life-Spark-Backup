import 'package:mgt_life_spark/core/models/match_record.dart';
import 'package:mgt_life_spark/core/persistence/match_repository.dart';

class TestMatchRepository extends MatchRepository {
  final Map<String, MatchRecord> matches = {};

  @override
  Future<void> init() async {}

  @override
  bool hasMatch(String matchId) => matches.containsKey(matchId);

  @override
  Future<void> saveMatch(MatchRecord record) async {
    matches[record.matchId] = record;
  }
}
