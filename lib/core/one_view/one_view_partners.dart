import '../game/scryfall_service.dart';

// Scryfall's isPartner flag also covers Friends forever. Compare the actual
// ability lines (without reminder text) before using that flag as a fallback.
Iterable<String> _abilities(ScryfallCard card) => (card.oracleText ?? '')
    .toLowerCase()
    .split('\n')
    .map((line) => line.split(' (').first.trim().replaceAll('’', "'"));

String _name(ScryfallCard card) =>
    scryfallFrontName(card.name).toLowerCase().replaceAll('’', "'");

String? _partnerAbility(ScryfallCard card) {
  for (final line in _abilities(card)) {
    if (line == 'friends forever' ||
        line == 'partner' ||
        line.startsWith('partner with ') ||
        line.startsWith('partner—') ||
        line.startsWith('partner — ')) {
      return line;
    }
  }
  return card.isPartner ? 'partner' : null;
}

bool oneViewChoosesBackground(ScryfallCard card) =>
    _abilities(card).contains('choose a background');

bool _isDoctor(ScryfallCard card) {
  final type = (card.typeLine ?? '').split(' // ').first;
  return type.contains('Legendary Creature') &&
      type.split('—').last.trim() == 'Time Lord Doctor';
}

bool oneViewCanHavePartner(ScryfallCard card) =>
    _partnerAbility(card) != null ||
    oneViewChoosesBackground(card) ||
    _isDoctor(card) ||
    _abilities(card).contains("doctor's companion");

bool oneViewCompatiblePartners(ScryfallCard primary, ScryfallCard partner) {
  if (_name(primary) == _name(partner) ||
      (primary.id != null && primary.id == partner.id)) {
    return false;
  }
  if (oneViewChoosesBackground(primary)) {
    final type = partner.typeLine ?? '';
    return type.contains('Legendary') && type.contains('Background');
  }
  if (_isDoctor(primary) || _isDoctor(partner)) {
    return _abilities(
      _isDoctor(primary) ? partner : primary,
    ).contains("doctor's companion");
  }
  final a = _partnerAbility(primary);
  final b = _partnerAbility(partner);
  if (a == null || b == null) return false;
  if (a.startsWith('partner with ')) {
    return a == 'partner with ${_name(partner)}' &&
        b == 'partner with ${_name(primary)}';
  }
  return a == b;
}
