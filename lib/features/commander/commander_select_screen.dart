import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../ui/components/ui_app_bar.dart';
import '../../ui/components/ui_button.dart';
import '../../ui/tokens/motion_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/deck/bracket_names.dart';
import '../../core/deck/commander_list_move.dart';
import '../../core/game/game_format.dart';
import '../../core/game/lobby_state.dart';
import '../../core/game/scryfall_service.dart';
import '../../core/models/deck_card_entry.dart';
import '../../core/models/player_deck.dart';
import '../../core/persistence/providers.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/mana/mana_symbol_assets.dart';
import '../../shared/widgets/block_system_app_exit.dart';
import '../../ui/theme/app_color_tokens.dart';
import '../../ui/tokens/font_tokens.dart';
import '../../ui/tokens/layout_tokens.dart';
import '../../ui/tokens/opacity_tokens.dart';
import '../../ui/tokens/radius_tokens.dart';
import '../game/widgets/game_modal_chrome.dart';

String? _hiveManaCost(String? raw) {
  final n = normalizeScryfallManaCost(raw);
  return n.isEmpty ? null : n;
}

class CommanderSelectScreen extends ConsumerStatefulWidget {
  final String playerId;

  /// When set with [newDeckDisplayName] or [editDeckId], saves a deck instead of the lobby.
  final String? newDeckDisplayName;
  final String? editDeckId;

  /// `GameFormat.name` when saving a new deck from My Decks.
  final String? deckFormat;

  /// [DeckStyle.id] when saving a new deck from My Decks.
  final String? deckStyleId;

  const CommanderSelectScreen({
    super.key,
    required this.playerId,
    this.newDeckDisplayName,
    this.editDeckId,
    this.deckFormat,
    this.deckStyleId,
  });

  bool get _deckMode =>
      (newDeckDisplayName != null && newDeckDisplayName!.isNotEmpty) ||
      (editDeckId != null && editDeckId!.isNotEmpty);

  @override
  ConsumerState<CommanderSelectScreen> createState() =>
      _CommanderSelectScreenState();
}

class _CommanderSelectScreenState extends ConsumerState<CommanderSelectScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;

  List<ScryfallCard> _results = [];
  bool _loading = false;
  String? _error;
  int _searchRequestId = 0;

  // Selected cards
  ScryfallCard? _primary;
  ScryfallCard? _partner;
  bool _pickingPartner = false; // true when user is selecting the 2nd card
  var _seededFromLobby = false;
  List<ScryfallCard> _deckCommanders = const [];

  /// Dual-commander UI is available for commander-style picks; partner is optional.
  bool get _offersPartnerSlot => _isCommanderPick;

  bool get _isCommanderPick {
    if (!widget._deckMode) return true;
    return _deckGameFormat.isCommanderStyle;
  }

  GameFormat get _deckGameFormat {
    final fromRoute = GameFormatDetails.fromName(widget.deckFormat);
    if (fromRoute != null) return fromRoute;
    if (widget.editDeckId != null) {
      final deck = ref.read(deckRepositoryProvider).getById(widget.editDeckId!);
      if (deck != null) return deck.gameFormat;
    }
    return GameFormat.commander;
  }

  @override
  void initState() {
    super.initState();
    if (widget.editDeckId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadEditDeck();
        _loadDeckCommanders();
      });
    }
  }

  Future<void> _loadDeckCommanders() async {
    final deckId = widget.editDeckId;
    if (deckId == null || !_isCommanderPick) return;
    final listRepo = ref.read(deckListRepositoryProvider);
    await listRepo.init();
    final names = [
      for (final entry in listRepo.entriesFor(deckId))
        if (entry.deckBoard == DeckBoard.main) entry.name,
    ];
    if (!mounted || names.isEmpty) return;
    final fetched = await ref
        .read(scryfallServiceProvider)
        .fetchCardsByNames(names);
    if (!mounted) return;
    final cards = [
      for (final card in fetched)
        if (_canLead(card) || card.isPartner) card,
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    setState(() => _deckCommanders = cards);
  }

  bool _canLead(ScryfallCard card) {
    final type = card.typeLine?.toLowerCase() ?? '';
    final oracle = card.oracleText?.toLowerCase() ?? '';
    if (oracle.contains("can't be your commander") ||
        oracle.contains('cannot be your commander')) {
      return false;
    }
    final legendaryCreature =
        type.contains('legendary') && type.contains('creature');
    return legendaryCreature || oracle.contains('can be your commander');
  }

  List<ScryfallCard> get _inDeckChoices {
    if (!_isCommanderPick) return const [];
    final blocked = _pickingPartner ? _primary?.name : null;
    final blockedKey = blocked == null ? '' : bracketNameKey(blocked);
    return [
      for (final card in _deckCommanders)
        if (_pickingPartner ? card.isPartner : _canLead(card))
          if (blockedKey.isEmpty || bracketNameKey(card.name) != blockedKey)
            card,
    ];
  }

  void _loadEditDeck() {
    final deck = ref.read(deckRepositoryProvider).getById(widget.editDeckId!);
    if (deck == null || !mounted) return;
    setState(() {
      _primary = ScryfallCard(
        name: deck.commanderName,
        imageUrl: deck.commanderImageUrl,
        manaCost: deck.commanderManaCost,
        colorIdentity:
            deck.hasPartner
                ? const []
                : List<String>.from(deck.commanderColorIdentity),
      );
      if (deck.hasPartner && deck.partnerCommanderName != null) {
        _partner = ScryfallCard(
          name: deck.partnerCommanderName!,
          imageUrl: deck.partnerCommanderImageUrl,
          manaCost: deck.partnerManaCost,
        );
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget._deckMode || _seededFromLobby) return;
    final lobbySlots = ref.read(lobbyProvider).players;
    final slot = lobbySlots.where((p) => p.playerId == widget.playerId);
    if (slot.isEmpty) return;
    final s = slot.first;
    _seededFromLobby = true;
    if (s.commanderName == null || s.commanderName!.isEmpty) return;
    _primary = ScryfallCard(
      name: s.commanderName!,
      imageUrl: s.commanderImageUrl,
      colorIdentity: List<String>.from(s.commanderColorIdentity),
    );
    final partnerName = s.partnerCommanderName;
    if (partnerName != null && partnerName.isNotEmpty) {
      _partner = ScryfallCard(
        name: partnerName,
        imageUrl: s.partnerCommanderImageUrl,
      );
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  // ── Search ────────────────────────────────────────────────────────────────

  void _onSearchChanged(String query) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => _search(query));
  }

  Future<void> _search(String query) async {
    if (query.trim().isEmpty) {
      setState(() => _results = []);
      return;
    }
    final requestId = ++_searchRequestId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final service = ref.read(scryfallServiceProvider);
      final results =
          _isCommanderPick
              ? await service.searchCommanders(query)
              : await service.searchCards(query);
      if (!mounted || requestId != _searchRequestId) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _results = results;
        _loading = false;
        if (results.isEmpty) {
          _error =
              _isCommanderPick
                  ? l10n.commanderSelectNoCommanders(query)
                  : l10n.commanderSelectNoCards(query);
        }
      });
    } catch (e) {
      if (!mounted || requestId != _searchRequestId) return;
      setState(() {
        _results = [];
        _loading = false;
        _error = AppLocalizations.of(context).commanderSelectSearchFailed;
      });
    }
  }

  // ── Selection ─────────────────────────────────────────────────────────────

  void _onCardTap(ScryfallCard card) {
    if (!_isCommanderPick) {
      setState(() {
        _primary = card;
        _partner = null;
        _pickingPartner = false;
      });
      return;
    }
    if (_pickingPartner) {
      setState(() {
        _partner = card;
        _pickingPartner = false;
      });
    } else {
      setState(() {
        _primary = card;
        _partner = null; // reset partner when primary changes
      });
    }
  }

  bool get _canConfirm => _primary != null;

  Future<void> _confirm() async {
    if (!_canConfirm) return;
    final usePartner = _offersPartnerSlot && _partner != null;
    if (widget.newDeckDisplayName != null &&
        widget.newDeckDisplayName!.trim().isNotEmpty) {
      final fmt = _deckGameFormat;
      final ci = ScryfallCard.unionColorIdentity(
        _primary!,
        usePartner ? _partner : null,
      );
      final styleId = widget.deckStyleId?.trim() ?? '';
      final deck = PlayerDeck.create(
        displayName: widget.newDeckDisplayName!.trim(),
        format: fmt,
        deckStyleId: styleId,
        commanderName: _primary!.name,
        commanderImageUrl: _primary!.imageUrl,
        partnerCommanderName: usePartner ? _partner?.name : null,
        partnerCommanderImageUrl: usePartner ? _partner?.imageUrl : null,
        commanderManaCost: _hiveManaCost(_primary!.manaCost),
        partnerManaCost: usePartner ? _hiveManaCost(_partner?.manaCost) : null,
        commanderColorIdentity: ci,
      );
      await ref.read(deckRepositoryProvider).save(deck);
      bumpDeckListRevision(ref);
      if (mounted) context.pop();
      return;
    }
    if (widget.editDeckId != null) {
      final repo = ref.read(deckRepositoryProvider);
      final deck = repo.getById(widget.editDeckId!);
      if (deck == null) {
        if (mounted) context.pop();
        return;
      }
      final ci = ScryfallCard.unionColorIdentity(
        _primary!,
        usePartner ? _partner : null,
      );
      if (_isCommanderPick) {
        final move = planCommanderListMove(
          oldCommander: deck.commanderName,
          oldPartner: deck.partnerCommanderName,
          newCommander: _primary!.name,
          newPartner: usePartner ? _partner?.name : null,
        );
        final listRepo = ref.read(deckListRepositoryProvider);
        await listRepo.init();
        for (final name in move.removeFromMain) {
          await listRepo.changeCount(
            deck.id,
            name,
            board: DeckBoard.main,
            delta: -1,
          );
        }
        for (final name in move.addToMain) {
          await listRepo.addOneToMain(deck.id, name);
        }
      }
      deck.commanderName = _primary!.name;
      deck.commanderImageUrl = _primary!.imageUrl;
      deck.commanderManaCost = _hiveManaCost(_primary!.manaCost);
      deck.partnerCommanderName = usePartner ? _partner?.name : null;
      deck.partnerCommanderImageUrl = usePartner ? _partner?.imageUrl : null;
      deck.partnerManaCost =
          usePartner ? _hiveManaCost(_partner?.manaCost) : null;
      deck.commanderColorIdentity = ci;
      await repo.save(deck);
      bumpDeckListRevision(ref);
      if (mounted) context.pop();
      return;
    }
    ref
        .read(lobbyProvider.notifier)
        .setCommander(
          playerId: widget.playerId,
          commanderName: _primary!.name,
          commanderImageUrl: _primary!.imageUrl ?? '',
          partnerCommanderName: usePartner ? _partner?.name : null,
          partnerCommanderImageUrl:
              usePartner ? (_partner?.imageUrl ?? '') : null,
          commanderColorIdentity: ScryfallCard.unionColorIdentity(
            _primary!,
            usePartner ? _partner : null,
          ),
        );
    if (mounted) context.pop();
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  String _title(AppLocalizations l10n) {
    if (widget._deckMode) {
      if (widget.editDeckId != null) {
        return _isCommanderPick
            ? l10n.commanderSelectEditCommanders
            : l10n.commanderSelectEditCover;
      }
      return _isCommanderPick
          ? l10n.commanderSelectStep2Commander
          : l10n.commanderSelectStep2Cover;
    }
    return _pickingPartner
        ? l10n.commanderSelectPartnerTitle
        : l10n.commanderSelectCommanderTitle;
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColorTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final compactSearch =
        MediaQuery.viewInsetsOf(context).bottom > 0 ||
        MediaQuery.sizeOf(context).height < 500;
    return BlockSystemAppExit(
      child: Scaffold(
        backgroundColor: colors.backgroundPrimary,
        appBar: UiAppBar(
          actions: [
            if (_canConfirm && compactSearch)
              IconButton(
                tooltip: l10n.commanderSelectConfirm,
                onPressed: _confirm,
                icon: const Icon(Icons.check_rounded),
              ),
          ],
          title:
              _pickingPartner ? l10n.commanderSelectPartnerTitle : _title(l10n),
        ),
        body: SafeArea(
          top: false,
          bottom: compactSearch,
          child: Column(
            children: [
              if (_primary != null ||
                  (widget._deckMode && !_isCommanderPick) ||
                  _inDeckChoices.isNotEmpty)
                Flexible(
                  flex: compactSearch ? 2 : 5,
                  fit: FlexFit.loose,
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        // After primary is chosen, show it + optional partner slot.
                        if (_primary != null)
                          _SelectionPreview(
                            primary: _primary,
                            partner: _offersPartnerSlot ? _partner : null,
                            showPartnerSlot: _offersPartnerSlot,
                            onPickPartner:
                                _offersPartnerSlot
                                    ? () => setState(
                                      () => _pickingPartner = !_pickingPartner,
                                    )
                                    : null,
                            onClearPartner:
                                _offersPartnerSlot && _partner != null
                                    ? () => setState(() {
                                      _partner = null;
                                      _pickingPartner = false;
                                    })
                                    : null,
                            pickingPartner: _pickingPartner,
                          ),
                        if (widget._deckMode && !_isCommanderPick)
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              LayoutTokens.gr3,
                              LayoutTokens.gr1,
                              LayoutTokens.gr3,
                              0,
                            ),
                            child: Text(
                              l10n.commanderSelectCoverHint,
                              style: TextStyle(
                                color: colors.textSecondary,
                                fontSize: FontTokens.sm,
                              ),
                            ),
                          ),
                        if (_inDeckChoices.isNotEmpty)
                          _InDeckStrip(
                            cards: _inDeckChoices,
                            selectedName:
                                _pickingPartner
                                    ? _partner?.name
                                    : _primary?.name,
                            onTap: _onCardTap,
                          ),
                      ],
                    ),
                  ),
                ),
              // Search bar
              Padding(
                padding: EdgeInsets.fromLTRB(
                  LayoutTokens.gr3,
                  compactSearch ? LayoutTokens.gr1 : LayoutTokens.gr2,
                  LayoutTokens.gr3,
                  0,
                ),
                child: TextField(
                  controller: _searchController,
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText:
                        _pickingPartner
                            ? l10n.commanderSelectSearchPartnerHint
                            : _isCommanderPick
                            ? l10n.commanderSelectSearchCommanderHint
                            : l10n.commanderSelectSearchCardHint,
                    prefixIcon: Icon(Icons.search, color: colors.textSecondary),
                    suffixIcon:
                        _searchController.text.isNotEmpty
                            ? IconButton(
                              icon: Icon(
                                Icons.clear,
                                color: colors.textSecondary,
                              ),
                              onPressed: () {
                                _searchController.clear();
                                setState(() {
                                  _results = [];
                                  _error = null;
                                });
                              },
                            )
                            : null,
                  ),
                  onChanged: _onSearchChanged,
                ),
              ),
              SizedBox(
                height: compactSearch ? LayoutTokens.gr1 : LayoutTokens.gr2,
              ),

              // Results
              Expanded(flex: compactSearch ? 4 : 3, child: _buildResults()),
              if (_canConfirm && !compactSearch)
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      LayoutTokens.gr3,
                      LayoutTokens.gr2,
                      LayoutTokens.gr3,
                      LayoutTokens.gr3,
                    ),
                    child: UiButton(
                      label: l10n.commanderSelectConfirm,
                      onPressed: _confirm,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResults() {
    final colors = AppColorTokens.of(context);
    final l10n = AppLocalizations.of(context);
    if (_loading) {
      return Center(
        child: CircularProgressIndicator(color: colors.primaryAccent),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(LayoutTokens.gr4),
          child: Text(
            _error!,
            style: TextStyle(color: colors.textSecondary),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    if (_results.isEmpty && _searchController.text.isEmpty) {
      return Center(
        child: Text(
          _isCommanderPick
              ? l10n.commanderSelectScryfallCommanderHelp
              : l10n.commanderSelectScryfallCardHelp,
          style: TextStyle(color: colors.textSecondary),
          textAlign: TextAlign.center,
        ),
      );
    }
    return GridView.builder(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(
        LayoutTokens.gr3,
        0,
        LayoutTokens.gr3,
        LayoutTokens.gr4,
      ),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: (MediaQuery.sizeOf(context).width / 156).floor().clamp(
          2,
          5,
        ),
        childAspectRatio: 0.72,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
      ),
      itemCount: _results.length,
      itemBuilder: (_, i) {
        final card = _results[i];
        final isSelected =
            _pickingPartner
                ? card.name == _partner?.name
                : card.name == _primary?.name;
        return _CommanderCard(
          card: card,
          isSelected: isSelected,
          onTap: () => _onCardTap(card),
        );
      },
    );
  }
}

class _InDeckStrip extends StatelessWidget {
  const _InDeckStrip({
    required this.cards,
    required this.selectedName,
    required this.onTap,
  });

  final List<ScryfallCard> cards;
  final String? selectedName;
  final ValueChanged<ScryfallCard> onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColorTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final selectedKey =
        selectedName == null ? '' : bracketNameKey(selectedName!);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        LayoutTokens.gr3,
        LayoutTokens.gr2,
        0,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.commanderSelectInDeck,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: FontTokens.caption,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: LayoutTokens.gr1),
          SizedBox(
            height: 128,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(right: LayoutTokens.gr3),
              itemCount: cards.length,
              separatorBuilder: (_, __) => SizedBox(width: LayoutTokens.gr2),
              itemBuilder: (context, index) {
                final card = cards[index];
                final selected = bracketNameKey(card.name) == selectedKey;
                final image = card.cardFaceUrl ?? card.imageUrl;
                return GestureDetector(
                  onTap: () => onTap(card),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(RadiusTokens.md),
                      border: Border.all(
                        color:
                            selected
                                ? colors.primaryAccent
                                : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(RadiusTokens.md - 2),
                      child: SizedBox(
                        width: 92,
                        height: 128,
                        child:
                            image == null || image.isEmpty
                                ? ColoredBox(
                                  color: colors.surface,
                                  child: Icon(
                                    Icons.style,
                                    color: colors.textSecondary,
                                  ),
                                )
                                : CachedNetworkImage(
                                  imageUrl: image,
                                  fit: BoxFit.cover,
                                  errorWidget:
                                      (_, __, ___) => ColoredBox(
                                        color: colors.surface,
                                        child: Icon(
                                          Icons.style,
                                          color: colors.textSecondary,
                                        ),
                                      ),
                                ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ── Selection preview strip ───────────────────────────────────────────────

class _SelectionPreview extends StatelessWidget {
  final ScryfallCard? primary;
  final ScryfallCard? partner;
  final bool showPartnerSlot;
  final VoidCallback? onPickPartner;
  final VoidCallback? onClearPartner;
  final bool pickingPartner;

  const _SelectionPreview({
    required this.primary,
    required this.partner,
    required this.showPartnerSlot,
    this.onPickPartner,
    this.onClearPartner,
    required this.pickingPartner,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColorTokens.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: EdgeInsets.fromLTRB(
        LayoutTokens.gr3,
        LayoutTokens.gr2,
        LayoutTokens.gr3,
        LayoutTokens.gr1,
      ),
      color: colors.backgroundSecondary,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Row(
            children: [
              if (primary != null)
                _MiniCard(
                  card: primary!,
                  label: l10n.commanderSelectLabelCommander,
                ),
              if (showPartnerSlot) ...[
                const SizedBox(width: LayoutTokens.gr1),
                if (partner != null)
                  GestureDetector(
                    onTap: onPickPartner,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        _MiniCard(
                          card: partner!,
                          label: l10n.commanderSelectLabelPartner,
                        ),
                        if (onClearPartner != null)
                          Positioned(
                            top: -6,
                            right: -6,
                            child: Material(
                              color: colors.surface,
                              shape: const CircleBorder(),
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: onClearPartner,
                                child: Padding(
                                  padding: const EdgeInsets.all(
                                    LayoutTokens.gr0,
                                  ),
                                  child: Icon(
                                    Icons.close,
                                    size: 14,
                                    color: colors.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  )
                else
                  GestureDetector(
                    onTap: onPickPartner,
                    child: Container(
                      width: 56,
                      height: 78,
                      decoration: BoxDecoration(
                        color:
                            pickingPartner
                                ? colors.primaryAccent.withValues(alpha: 0.15)
                                : colors.surface,
                        borderRadius: RadiusTokens.radiusXl,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.add,
                            color:
                                pickingPartner
                                    ? colors.primaryAccent
                                    : colors.textSecondary,
                            size: 20,
                          ),
                          const SizedBox(height: LayoutTokens.gr0),
                          Text(
                            l10n.commanderSelectLabelPartner,
                            style: TextStyle(
                              color:
                                  pickingPartner
                                      ? colors.primaryAccent
                                      : colors.textSecondary,
                              fontSize: FontTokens.hudXs,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ],
          ),
          if (pickingPartner && onPickPartner != null)
            Positioned(
              top: -LayoutTokens.gr1,
              right: -LayoutTokens.gr0,
              child: GameDialogCloseButton(onPressed: onPickPartner!),
            ),
        ],
      ),
    );
  }
}

class _MiniCard extends StatelessWidget {
  final ScryfallCard card;
  final String label;
  const _MiniCard({required this.card, required this.label});

  @override
  Widget build(BuildContext context) {
    final colors = AppColorTokens.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: RadiusTokens.radiusXl,
          child:
              card.imageUrl != null
                  ? CachedNetworkImage(
                    imageUrl: card.imageUrl!,
                    width: 56,
                    height: 78,
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) => _placeholder(colors),
                  )
                  : _placeholder(colors),
        ),
        SizedBox(height: LayoutTokens.gr0),
        Text(
          label,
          style: TextStyle(
            color: colors.textSecondary,
            fontSize: FontTokens.hudXs,
          ),
        ),
      ],
    );
  }

  Widget _placeholder(AppColorTokens colors) => Container(
    width: 56,
    height: 78,
    color: colors.surface,
    child: Icon(Icons.style, color: colors.textSecondary),
  );
}

// ── Commander card grid item ──────────────────────────────────────────────

class _CommanderCard extends StatelessWidget {
  final ScryfallCard card;
  final bool isSelected;
  final VoidCallback onTap;

  const _CommanderCard({
    required this.card,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColorTokens.of(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: MotionTokens.fast,
        curve: MotionTokens.easeOut,
        decoration: BoxDecoration(
          color:
              isSelected
                  ? colors.primaryAccent.withValues(alpha: OpacityTokens.subtle)
                  : colors.surface,
          borderRadius: RadiusTokens.radiusXl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(RadiusTokens.xl),
                ),
                child:
                    card.imageUrl != null
                        ? CachedNetworkImage(
                          imageUrl: card.imageUrl!,
                          fit: BoxFit.cover,
                          placeholder:
                              (_, __) => Center(
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: colors.primaryAccent,
                                ),
                              ),
                          errorWidget:
                              (_, __, ___) => Image.asset(
                                ScryfallCard.offlineImageAsset,
                                fit: BoxFit.cover,
                              ),
                        )
                        : Image.asset(
                          ScryfallCard.offlineImageAsset,
                          fit: BoxFit.cover,
                        ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: LayoutTokens.gr1,
                vertical: LayoutTokens.gr1,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    card.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (card.isPartner)
                    Text(
                      AppLocalizations.of(context).commanderSelectLabelPartner,
                      style: TextStyle(
                        color: colors.emphasis,
                        fontSize: FontTokens.hudXs,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
