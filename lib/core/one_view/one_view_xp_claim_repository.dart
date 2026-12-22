import 'dart:convert';

import 'package:hive_flutter/hive_flutter.dart';

import 'one_view_issuer.dart';

enum OneViewClaimRedeemStage { started, matchSaved, xpApplied, done }

class OneViewClaimRedeemJournal {
  const OneViewClaimRedeemJournal({
    required this.claimKey,
    required this.stage,
    required this.xpToAward,
    this.commanderName,
    this.won = false,
    this.hasWinner = true,
  });

  final String claimKey;
  final OneViewClaimRedeemStage stage;
  final int xpToAward;
  final String? commanderName;
  final bool won;
  final bool hasWinner;

  bool get isDone => stage == OneViewClaimRedeemStage.done;

  Map<String, dynamic> toJson() => {
    'claimKey': claimKey,
    'stage': stage.name,
    'xpToAward': xpToAward,
    'commanderName': commanderName,
    'receiptVersion': 1,
    'won': won,
    'hasWinner': hasWinner,
  };

  factory OneViewClaimRedeemJournal.fromJson(Map<String, dynamic> json) {
    if (json['receiptVersion'] != 1 && json['stage'] == 'matchSaved') {
      // Older builds could have applied XP without checkpointing.
      throw const FormatException('Ambiguous legacy reward');
    }
    return OneViewClaimRedeemJournal(
      claimKey: json['claimKey'] as String,
      stage: OneViewClaimRedeemStage.values.firstWhere(
        (value) => value.name == json['stage'],
      ),
      xpToAward: json['xpToAward'] as int? ?? 0,
      commanderName: json['commanderName'] as String?,
      won: json['won'] as bool? ?? false,
      hasWinner: json['hasWinner'] as bool? ?? true,
    );
  }

  OneViewClaimRedeemJournal copyWith({OneViewClaimRedeemStage? stage}) {
    return OneViewClaimRedeemJournal(
      claimKey: claimKey,
      stage: stage ?? this.stage,
      xpToAward: xpToAward,
      commanderName: commanderName,
      won: won,
      hasWinner: hasWinner,
    );
  }
}

/// Dedupes claimed One View XP handoffs on this device (`matchId:playerId`).
class OneViewXpClaimRepository {
  static const _boxName = 'oneViewXpClaims';

  Future<void> init() async {
    if (!Hive.isBoxOpen(_boxName)) {
      if (!OneViewLocalStorage.hiveReady) {
        throw StateError('Claim storage unavailable');
      }
      await Hive.openBox<String>(_boxName);
    }
  }

  Box<String> get _box => Hive.box<String>(_boxName);
  String? _read(String key) => _box.get(key);
  Future<void> _write(String key, String value) => _box.put(key, value);

  OneViewClaimRedeemJournal? journalFor(String claimKey) {
    final raw = _read(claimKey);
    if (raw == null) return null;
    if (raw == claimKey) {
      return OneViewClaimRedeemJournal(
        claimKey: claimKey,
        stage: OneViewClaimRedeemStage.done,
        xpToAward: 0,
      );
    }
    final journal = OneViewClaimRedeemJournal.fromJson(
      Map<String, dynamic>.from(jsonDecode(raw) as Map),
    );
    if (journal.claimKey != claimKey) {
      throw FormatException('Invalid claim ledger');
    }
    return journal;
  }

  bool hasClaimed(String claimKey) => journalFor(claimKey)?.isDone ?? false;

  Future<void> saveJournal(OneViewClaimRedeemJournal journal) async {
    await _write(journal.claimKey, jsonEncode(journal.toJson()));
  }

  Future<void> markClaimed(String claimKey) async {
    final existing = journalFor(claimKey);
    await saveJournal(
      (existing ??
              OneViewClaimRedeemJournal(
                claimKey: claimKey,
                stage: OneViewClaimRedeemStage.done,
                xpToAward: 0,
              ))
          .copyWith(stage: OneViewClaimRedeemStage.done),
    );
  }
}
