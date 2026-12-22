import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/game/scryfall_service.dart';
import '../../core/one_view/one_view_layout.dart';
import '../../core/one_view/one_view_partners.dart';
import '../../core/one_view/one_view_state.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/tokens/layout_tokens.dart';
import '../game/widgets/game_modal_chrome.dart';
import 'one_view_art_picker.dart';
import 'one_view_chrome.dart';

/// Assign or correct primary/partner commander identity for any claimed seat.
Future<void> showOneViewIdentitySheet(
  BuildContext context,
  WidgetRef ref,
  int seatIndex,
) async {
  final table = ref.read(oneViewProvider);
  if (seatIndex < 0 || seatIndex >= table.seats.length) return;
  final seat = table.seats[seatIndex];
  if (seat.isEmpty) return;
  final turns =
      oneViewSeatFacesDown(
            layout: table.layout,
            seatCount: table.seats.length,
            seatIndex: seatIndex,
            flipped: seat.flipped,
          )
          ? 2
          : 0;
  final correction = table.playHasBegun;
  if (correction) {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showOneViewDialog<bool>(
      context: context,
      builder:
          (ctx) => RotatedBox(
            quarterTurns: turns,
            child: AlertDialog(
              scrollable: true,
              title: Text(l10n.oneViewIdentityCorrectTitle),
              content: Text(l10n.oneViewIdentityCorrectBody),
              actionsOverflowButtonSpacing: 8,
              actions: [
                OutlinedButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text(l10n.commonCancel),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(l10n.oneViewIdentityCorrectConfirm),
                ),
              ],
            ),
          ),
    );
    if (confirmed != true || !context.mounted) return;
  }

  await showGameBottomSheet<void>(
    context: context,
    builder:
        (ctx) => SafeArea(
          // Modal routes remove the top inset. Keep rotated actions below system UI.
          minimum: EdgeInsets.only(
            top: MediaQueryData.fromView(View.of(ctx)).padding.top,
          ),
          child: RotatedBox(
            quarterTurns: turns,
            child: _IdentitySheet(seatIndex: seatIndex, correction: correction),
          ),
        ),
  );
}

class _IdentitySheet extends ConsumerStatefulWidget {
  const _IdentitySheet({required this.seatIndex, required this.correction});

  final int seatIndex;
  final bool correction;

  @override
  ConsumerState<_IdentitySheet> createState() => _IdentitySheetState();
}

class _IdentitySheetState extends ConsumerState<_IdentitySheet> {
  final _query = TextEditingController();
  final _focus = FocusNode();
  late final OneViewSeat _original;
  ScryfallCard? _primary;
  ScryfallCard? _partner;
  bool _primaryVerified = false;
  bool _selectionEdited = false;
  bool _pickingPartner = false;
  Timer? _debounce;
  int _request = 0;
  bool _loading = false;
  String? _message;
  List<ScryfallCard> _results = const [];

  @override
  void initState() {
    super.initState();
    _original = ref.read(oneViewProvider).seats[widget.seatIndex];
    // A restored choice is displayable without a lookup. Its saved colors
    // may be a union, so resolve the primary only when editing the pair.
    if (_original.commanderName != null) {
      _primary = ScryfallCard(
        name: _original.commanderName!,
        imageUrl: _original.commanderImageUrl,
        colorIdentity: _original.commanderColorIdentity,
      );
    }
    if (_original.hasPartner) {
      _partner = ScryfallCard(
        name: _original.partnerCommanderName!,
        imageUrl: _original.partnerCommanderImageUrl,
      );
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _resetSearch() {
    _debounce?.cancel();
    _request++;
    _results = const [];
    _loading = false;
    _message = null;
  }

  void _edit(bool partner) {
    setState(() {
      _resetSearch();
      _query.clear();
      _pickingPartner = partner;
    });
    _focus.requestFocus();
  }

  void _search(String input, {bool immediate = false}) {
    final text = input.trim();
    setState(() {
      _resetSearch();
      _loading = text.length >= 2;
    });
    if (!_loading) return;
    final request = _request;
    _debounce = Timer(
      immediate ? Duration.zero : const Duration(milliseconds: 350),
      () => _load(text, request),
    );
  }

  Future<ScryfallCard> _resolvePrimary(ScryfallService service) async {
    final primary = _primary!;
    if (_primaryVerified) return primary;
    final card = await service.fetchCardByName(primary.name);
    if (card == null ||
        scryfallFrontName(card.name).toLowerCase() !=
            scryfallFrontName(primary.name).toLowerCase()) {
      throw StateError('Could not verify saved commander');
    }
    return card;
  }

  Future<void> _load(String text, int request) async {
    final service = ref.read(scryfallServiceProvider);
    final l10n = AppLocalizations.of(context);
    try {
      final primary = _pickingPartner ? await _resolvePrimary(service) : null;
      if (!mounted || request != _request) return;
      final cards =
          primary != null && oneViewChoosesBackground(primary)
              ? await service.searchCards(text)
              : await service.searchCommanders(text);
      if (!mounted || request != _request) return;
      final matches = cards.where(
        (card) =>
            card.name.trim().isNotEmpty &&
            (primary == null || oneViewCompatiblePartners(primary, card)),
      );
      setState(() {
        if (primary != null) {
          _primary = primary;
          _primaryVerified = true;
        }
        _results = matches.toList();
        _loading = false;
        if (_results.isEmpty) {
          _message =
              cards.isEmpty
                  ? l10n.commanderSelectNoCommanders(text)
                  : l10n.oneViewIdentityIncompatible;
        }
      });
    } catch (_) {
      if (!mounted || request != _request) return;
      setState(() {
        _loading = false;
        _message = l10n.commanderSelectSearchFailed;
      });
    }
  }

  void _choose(ScryfallCard card) {
    _focus.unfocus();
    setState(() {
      _resetSearch();
      _query.clear();
      _selectionEdited = true;
      if (_pickingPartner) {
        _partner = card;
      } else {
        if (_primary?.name != card.name) _partner = null;
        _primary = card;
        _primaryVerified = true;
        _pickingPartner = oneViewCanHavePartner(card);
      }
    });
  }

  Future<void> _removePartner() async {
    setState(() {
      _resetSearch();
      _query.clear();
      _loading = true;
    });
    final request = _request;
    try {
      final primary = await _resolvePrimary(ref.read(scryfallServiceProvider));
      if (!mounted || request != _request) return;
      setState(() {
        _primary = primary;
        _primaryVerified = true;
        _partner = null;
        _selectionEdited = true;
        _loading = false;
        _pickingPartner = oneViewCanHavePartner(primary);
      });
    } catch (_) {
      if (!mounted || request != _request) return;
      setState(() {
        _message = AppLocalizations.of(context).commanderSelectSearchFailed;
        _loading = false;
      });
    }
  }

  void _save({bool clear = false}) {
    final notifier = ref.read(oneViewProvider.notifier);
    final table = ref.read(oneViewProvider);
    final index = widget.seatIndex;
    if (index >= table.seats.length ||
        table.seats[index].playerId != _original.playerId) {
      Navigator.pop(context);
      return;
    }
    final primary = _primary;
    final partner = _partner;
    final bool ok;
    if (clear) {
      ok = notifier.clearCommanderIdentity(
        index,
        correction: widget.correction,
      );
    } else {
      if (primary == null || _query.text.trim().isNotEmpty || _loading) return;
      if (!_selectionEdited) {
        Navigator.pop(context);
        return;
      }
      final samePrimary = primary.name == _original.commanderName;
      final samePair =
          samePrimary &&
          partner != null &&
          partner.name == _original.partnerCommanderName;
      ok = notifier.setCommanderIdentity(
        seatIndex: index,
        commanderName: primary.name,
        commanderImageUrl:
            (samePrimary ? _original.commanderImageUrl : null) ??
            primary.imageUrl ??
            primary.cardFaceUrl,
        partnerCommanderName: partner?.name,
        partnerCommanderImageUrl: partner?.imageUrl ?? partner?.cardFaceUrl,
        colorIdentity:
            samePair && _original.commanderColorIdentity.isNotEmpty
                ? _original.commanderColorIdentity
                : ScryfallCard.unionColorIdentity(primary, partner),
        correction: widget.correction,
      );
    }
    if (ok) {
      Navigator.pop(context);
    } else {
      final l10n = AppLocalizations.of(context);
      setState(
        () =>
            _message =
                table.playHasBegun && !widget.correction
                    ? l10n.oneViewIdentityLocked
                    : l10n.oneViewIdentityPartnerLocked,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final primary = _primary;
    final partner = _partner;
    final editing = _query.text.trim().isNotEmpty;
    return GameSheetBody(
      scrollable: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: GameSheetHeader(
                  title: l10n.oneViewIdentityTitle,
                  showHandle: false,
                ),
              ),
              IconButton(
                tooltip: l10n.commonClose,
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          if (!editing)
            Text(
              l10n.oneViewIdentityBody,
              style: OneViewChrome.dialogBodyStyle(context),
            ),
          if (primary != null)
            OneViewMenuAction(
              icon: Icons.shield_outlined,
              leading: OneViewPortrait(url: primary.imageUrl, size: 40),
              label: primary.name,
              detail: l10n.oneViewIdentityPrimary,
              selected: !_pickingPartner,
              onTap: () => _edit(false),
            ),
          if (primary != null &&
              (!_primaryVerified ||
                  oneViewCanHavePartner(primary) ||
                  partner != null))
            Row(
              children: [
                Expanded(
                  child: OneViewMenuAction(
                    icon: Icons.add_rounded,
                    leading:
                        partner == null
                            ? null
                            : OneViewPortrait(url: partner.imageUrl, size: 40),
                    label: partner?.name ?? l10n.oneViewIdentityPartner,
                    detail: partner == null ? null : l10n.oneViewAttackPartner,
                    selected: _pickingPartner,
                    onTap: () => _edit(true),
                  ),
                ),
                if (partner != null)
                  IconButton(
                    tooltip: l10n.commonRemove,
                    onPressed: _removePartner,
                    icon: const Icon(Icons.remove_circle_outline_rounded),
                  ),
              ],
            ),
          SizedBox(height: LayoutTokens.gr2),
          TextField(
            key: const ValueKey('one-view-commander-search'),
            controller: _query,
            focusNode: _focus,
            textInputAction: TextInputAction.search,
            autocorrect: false,
            decoration: InputDecoration(
              hintText:
                  _pickingPartner
                      ? l10n.commanderSelectSearchPartnerHint
                      : l10n.commanderSelectSearchCommanderHint,
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon:
                  editing
                      ? IconButton(
                        tooltip:
                            MaterialLocalizations.of(
                              context,
                            ).clearButtonTooltip,
                        onPressed: () => _edit(_pickingPartner),
                        icon: const Icon(Icons.close_rounded),
                      )
                      : null,
            ),
            onChanged: _search,
            onSubmitted: (text) => _search(text, immediate: true),
          ),
          if (_loading) const LinearProgressIndicator(),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: LayoutTokens.gr2),
              child: Text(
                _message!,
                style: OneViewChrome.dialogBodyStyle(context),
              ),
            ),
          if (_results.isNotEmpty)
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240),
              child: ListView.builder(
                primary: false,
                shrinkWrap: true,
                itemCount: _results.length,
                itemBuilder: (_, index) {
                  final card = _results[index];
                  return OneViewMenuAction(
                    icon: Icons.shield_outlined,
                    leading: OneViewPortrait(url: card.imageUrl, size: 40),
                    label: card.name,
                    detail: card.typeLine,
                    onTap: () => _choose(card),
                  );
                },
              ),
            ),
          SizedBox(height: LayoutTokens.gr3),
          FilledButton(
            onPressed:
                editing || _loading || primary == null ? null : () => _save(),
            child: Text(l10n.oneViewIdentitySave),
          ),
          OneViewMenuAction(
            icon: Icons.image_outlined,
            label: l10n.oneViewIdentityArtPrimary,
            onTap: () async {
              await showOneViewArtPicker(context, ref, widget.seatIndex);
              if (!mounted) return;
              // The art picker also offers local decks. Don't let a stale
              // commander draft silently undo that explicit deck choice.
              final live = ref.read(oneViewProvider).seats[widget.seatIndex];
              if (live.selectedDeckId != _original.selectedDeckId ||
                  live.commanderIdentity != _original.commanderIdentity) {
                if (context.mounted) Navigator.pop(context);
              }
            },
          ),
          if (_original.commanderIdentity != null)
            OneViewMenuAction(
              icon: Icons.clear_rounded,
              label: l10n.oneViewIdentityClear,
              onTap: () => _save(clear: true),
            ),
        ],
      ),
    );
  }
}
