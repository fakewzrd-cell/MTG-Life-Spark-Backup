import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/player_profile.dart';
import '../one_view/one_view_finalization.dart';
import '../one_view/one_view_issuer.dart';
import '../one_view/one_view_xp_claim_repository.dart';
import '../one_view/one_view_xp_claim_service.dart';
import 'profile_repository.dart';
import 'match_repository.dart';
import 'feedback_repository.dart';
import '../deck/edhrec_client.dart';
import '../deck/spellbook_client.dart';
import 'collection_repository.dart';
import 'deck_list_repository.dart';
import 'deck_repository.dart';
import 'settings_repository.dart';
import 'backup_service.dart';

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepository();
});

/// Bumped when [PlayerProfile] is mutated in place so [profileProvider] rebuilds.
/// (Same Hive object reference would otherwise satisfy `==` and skip Riverpod notify.)
final profileRevisionProvider = StateProvider<int>((ref) => 0);

/// Profile + revision. The revision field is required so Riverpod does not treat
/// consecutive reads as "unchanged" when [getProfile] returns the same Hive instance
/// after in-place mutation.
typedef ProfileWatch = ({PlayerProfile? profile, int revision});

final profileProvider = Provider<ProfileWatch>((ref) {
  final revision = ref.watch(profileRevisionProvider);
  final profile = ref.watch(profileRepositoryProvider).getProfile();
  return (profile: profile, revision: revision);
});

/// Call after any in-place [PlayerProfile] mutation (Hive save) so UI updates.
void bumpProfileRevision(WidgetRef ref) {
  ref.read(profileRevisionProvider.notifier).state++;
}

/// Same as [bumpProfileRevision] for `Ref` (e.g. [StateNotifier] / async providers).
void bumpProfileRevisionRef(Ref ref) {
  ref.read(profileRevisionProvider.notifier).state++;
}

final matchRepositoryProvider = Provider<MatchRepository>((ref) {
  return MatchRepository();
});

final feedbackRepositoryProvider = Provider<FeedbackRepository>((ref) {
  return FeedbackRepository();
});

final deckRepositoryProvider = Provider<DeckRepository>((ref) {
  return DeckRepository();
});

final deckListRepositoryProvider = Provider<DeckListRepository>((ref) {
  return DeckListRepository();
});

final collectionRepositoryProvider = Provider<CollectionRepository>((ref) {
  return CollectionRepository();
});

final spellbookClientProvider = Provider<SpellbookClient>((ref) {
  return SpellbookClient();
});

final edhrecClientProvider = Provider<EdhrecClient>((ref) {
  return EdhrecClient();
});

/// Bumped when deck list or deck Hive rows change so profile deck performance refreshes.
final deckListRevisionProvider = StateProvider<int>((ref) => 0);

void bumpDeckListRevision(WidgetRef ref) {
  ref.read(deckListRevisionProvider.notifier).state++;
}

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return SettingsRepository();
});

final oneViewXpClaimRepositoryProvider = Provider<OneViewXpClaimRepository>((
  ref,
) {
  return OneViewXpClaimRepository();
});

final oneViewPairingStoreProvider = Provider<OneViewPairingStore>((ref) {
  return OneViewPairingStore();
});

final oneViewIssuerStoreProvider = Provider<OneViewIssuerStore>((ref) {
  return OneViewIssuerStore();
});

final oneViewXpClaimServiceProvider = Provider<OneViewXpClaimService>((ref) {
  return OneViewXpClaimService(
    profileRepo: ref.read(profileRepositoryProvider),
    matchRepo: ref.read(matchRepositoryProvider),
    claimRepo: ref.read(oneViewXpClaimRepositoryProvider),
    pairingStore: ref.read(oneViewPairingStoreProvider),
  );
});

final oneViewFinalizationServiceProvider = Provider<OneViewFinalizationService>((
  ref,
) {
  return OneViewFinalizationService(
    profileRepo: ref.read(profileRepositoryProvider),
    matchRepo: ref.read(matchRepositoryProvider),
    deckRepo: ref.read(deckRepositoryProvider),
    issuerStore: ref.read(oneViewIssuerStoreProvider),
  );
});

final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService(
    profileRepo: ref.read(profileRepositoryProvider),
    settingsRepo: ref.read(settingsRepositoryProvider),
    deckRepo: ref.read(deckRepositoryProvider),
    matchRepo: ref.read(matchRepositoryProvider),
    feedbackRepo: ref.read(feedbackRepositoryProvider),
    deckListRepo: ref.read(deckListRepositoryProvider),
    collectionRepo: ref.read(collectionRepositoryProvider),
  );
});

/// Bumped when app settings change so router redirect and UI refresh.
final settingsRevisionProvider = StateProvider<int>((ref) => 0);

void bumpSettingsRevision(WidgetRef ref) {
  ref.read(settingsRevisionProvider.notifier).state++;
}

void bumpSettingsRevisionRef(Ref ref) {
  ref.read(settingsRevisionProvider.notifier).state++;
}
