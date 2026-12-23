import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:hive/hive.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/game/game_constants.dart';
import '../../core/game/lobby_state.dart';
import '../../core/game/game_session_events.dart';
import '../../core/one_view/one_view_keyboard.dart';
import '../../core/one_view/one_view_layout.dart';
import '../../core/one_view/one_view_orientation.dart';
import '../../core/one_view/one_view_finalization.dart';
import '../../core/one_view/one_view_sit_code.dart';
import '../../core/one_view/one_view_state.dart';
import '../../core/one_view/one_view_wear_sync.dart';
import '../../core/persistence/providers.dart';
import '../../features/game/widgets/game_modal_chrome.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/utils/app_router.dart';
import '../../shared/utils/game_haptics.dart';
import '../../ui/theme/app_color_tokens.dart';
import '../../ui/tokens/font_tokens.dart';
import '../../ui/tokens/color_tokens.dart';
import '../../ui/tokens/layout_tokens.dart';
import '../../ui/tokens/motion_tokens.dart';
import '../../ui/tokens/opacity_tokens.dart';
import '../../ui/tokens/radius_tokens.dart';
import '../game/widgets/life_counter_widget.dart';
import '../game/widgets/team_colors.dart';
import 'one_view_art_picker.dart';
import 'one_view_attack.dart';
import 'one_view_deck_picker.dart';
import 'one_view_identity_sheet.dart';
import 'one_view_layout_picker.dart';
import 'one_view_table_tools.dart';
import 'one_view_xp_claim_ui.dart';
import 'one_view_qr_scanner.dart';
import 'one_view_chrome.dart';

double _hubSize(int count) => switch (count) {
  2 => 64,
  3 || 4 => 56,
  _ => 48,
};

/// Only seats meeting the hub halfway along an edge need extra clearance.
/// Mirror the space so the life total stays centered even after a flip.
EdgeInsets _hubInsets(SeatSplit split, int count, int index) {
  if (count <= 1) return EdgeInsets.zero;
  final bounds = oneViewSeatBounds(split, index);
  if (bounds == null) return EdgeInsets.zero;
  final clearance = _hubSize(count) / 2 - LayoutTokens.gr0 + 4;
  return EdgeInsets.symmetric(
    horizontal: (bounds.center.dy - 0.5).abs() < 0.001 ? clearance : 0,
    vertical: (bounds.center.dx - 0.5).abs() < 0.001 ? clearance : 0,
  );
}

/// Shared-phone tabletop: life +/- , claim, center tools.
/// Far-side seats turn 180° so the player across the table can read them.
class OneViewTableScreen extends ConsumerStatefulWidget {
  const OneViewTableScreen({super.key});

  @override
  ConsumerState<OneViewTableScreen> createState() => _OneViewTableScreenState();
}

class _OneViewTableScreenState extends ConsumerState<OneViewTableScreen>
    with WidgetsBindingObserver {
  TableToolAnnouncement? _diceAnnouncement;
  final List<GlobalKey> _seatCardKeys = [];
  ({int from, List<int> targets, bool faceDown})? _attack;
  final _boardKey = GlobalKey();
  Offset? _tip;
  int? _dragPointer;
  int? _dragFrom;
  Offset? _dragOrigin;
  final List<int?> _dragSamples = [];
  int? _dragHover;
  final Set<int> _dragReached = <int>{};
  Size? _displaySize;
  var _restoring = true;
  OneViewResumeStatus? _resumeBlock;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WakelockPlus.enable();
    unawaited(OneViewKeyboardLayout.hold());
    ref.read(oneViewWearSyncProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _applyTableOrientation();
      unawaited(_restoreSession());
    });
  }

  Future<void> _restoreSession() async {
    try {
      final notifier = ref.read(oneViewProvider.notifier);
      await notifier.resumeOrPrepare();
      final status = notifier.lastResume;
      if (status.kind == OneViewResumeKind.corrupt ||
          status.kind == OneViewResumeKind.unavailable) {
        _resumeBlock = status;
      } else {
        _resumeBlock = null;
      }
    } finally {
      if (mounted) setState(() => _restoring = false);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      unawaited(_flushOrWarn());
    }
  }

  Future<void> _flushOrWarn() async {
    final notifier = ref.read(oneViewProvider.notifier);
    final ok = await notifier.flushSession();
    if (!ok && mounted) {
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.oneViewSessionSaveFailed),
          action: SnackBarAction(
            label: l10n.oneViewSessionRetry,
            onPressed: () => unawaited(notifier.retrySave()),
          ),
        ),
      );
    }
  }

  bool _facesDown(int index) {
    final table = ref.read(oneViewProvider);
    if (index < 0 || index >= table.seats.length) return false;
    return oneViewSeatFacesDown(
      layout: table.layout,
      seatCount: table.seats.length,
      seatIndex: index,
      flipped: table.seats[index].flipped,
    );
  }

  Widget _faceSeat(int index, Widget child) {
    return RotatedBox(quarterTurns: _facesDown(index) ? 2 : 0, child: child);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    WakelockPlus.disable();
    unawaited(OneViewKeyboardLayout.release());
    OneViewOrientation.restoreAppDefault();
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    if (!mounted) return;
    // The keyboard changes window insets, not the physical display.
    // Re-locking orientation on that callback shifts the seats.
    final display = View.of(context).display.size;
    final previous = _displaySize;
    _displaySize = display;
    if (previous != null &&
        previous.width == display.width &&
        previous.height == display.height) {
      return;
    }
    _applyTableOrientation();
  }

  void _applyTableOrientation() {
    if (!mounted) return;
    final size = MediaQuery.sizeOf(context);
    OneViewOrientation.lockForTable(size);
  }

  bool _ending = false;

  Future<void> _leave() async {
    if (_ending) return;
    _ending = true;
    try {
      await _finishTable();
    } finally {
      _ending = false;
    }
  }

  Future<void> _finishTable({bool rematch = false}) async {
    final l10n = AppLocalizations.of(context);
    bool? rematchKeepLayout;
    if (rematch) {
      rematchKeepLayout = await _confirmRematch();
      if (rematchKeepLayout == null || !mounted) return;
    }
    if (!rematch) {
      final leave = await showOneViewDialog<bool>(
        context: context,
        builder:
            (ctx) => AlertDialog(
              scrollable: true,
              title: Text(l10n.oneViewEndTableTitle),
              content: Text(l10n.oneViewEndTableBody),
              actionsOverflowButtonSpacing: 8,
              actions: [
                OutlinedButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text(l10n.commonCancel),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(l10n.oneViewEndTableConfirm),
                ),
              ],
            ),
      );
      if (leave != true || !mounted) return;
    }

    final oneView = ref.read(oneViewProvider);
    final profile = ref.read(profileRepositoryProvider).getProfile();
    final claimed = [
      ...oneView.seats.where((s) => s.isClaimed),
      for (final departed in oneView.departed)
        OneViewSeat(
          index: -1,
          playerId: departed.playerId,
          username: departed.username,
          isGuest: departed.isGuest,
          commanderName: departed.commanderName,
          partnerCommanderName: departed.partnerCommanderName,
          life: 0,
          seatColor: Colors.transparent,
        ),
    ];

    // An empty table has no match or rewards to finalize.
    if (!rematch && claimed.isEmpty) {
      await _closeTable();
      return;
    }

    OneViewFinalizationResult result;
    try {
      String? winnerPlayerId;
      final matchId = oneView.matchId ?? (throw StateError('Missing match ID'));
      final existing = await ref
          .read(oneViewFinalizationServiceProvider)
          .load(matchId);
      if (existing != null) {
        winnerPlayerId = existing.winnerPlayerId;
      } else if (claimed.length >= 2) {
        final pick = await _pickWinner(claimed, oneView);
        if (!mounted) return;
        if (pick == null) return;
        winnerPlayerId = pick.winnerPlayerId;
      }

      result = await ref
          .read(oneViewFinalizationServiceProvider)
          .finalize(
            table: oneView,
            winnerPlayerId: winnerPlayerId,
            localPlayerId: profile?.playerId,
          );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.oneViewSessionSaveFailed),
          action: SnackBarAction(
            label: l10n.oneViewSessionRetry,
            onPressed: () => unawaited(_finishTable(rematch: rematch)),
          ),
        ),
      );
      return;
    }
    bumpProfileRevision(ref);
    bumpDeckListRevision(ref);

    if (mounted && result.journal.claims.isNotEmpty) {
      try {
        final box = await Hive.openBox<String>('oneViewOutgoingXp');
        for (final claim in result.journal.claims) {
          await box.put(
            '${result.journal.matchId}:${claim.playerId}',
            claim.payload,
          );
        }
      } catch (error) {
        debugPrint('One View outgoing XP history unavailable: $error');
      }
      if (!mounted) return;
      await showOneViewXpClaimHandoffSheet(
        context: context,
        claims: [
          for (final claim in result.journal.claims)
            (
              seat: OneViewSeat(
                index: 0,
                playerId: claim.playerId,
                username: claim.username,
                life: oneView.config.startingLife,
                seatColor: Colors.transparent,
              ),
              payload: claim.payload,
            ),
        ],
      );
    }

    if (!mounted) return;
    if (result.recordedXp > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.oneViewMatchRecorded(result.recordedXp))),
      );
    } else if (result.journal.neutral) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.oneViewMatchRecordedNeutral)));
    }

    final notifier = ref.read(oneViewProvider.notifier);
    if (rematch) {
      notifier.rematch(keepLayout: rematchKeepLayout ?? true);
      await notifier.flushSession();
      return;
    }

    final keepLayout = await _confirmRematch(allowSkip: true);
    if (keepLayout != null && mounted) {
      notifier.rematch(keepLayout: keepLayout);
      await notifier.flushSession();
      return;
    }

    if (mounted) await _closeTable();
  }

  Future<void> _closeTable() async {
    final notifier = ref.read(oneViewProvider.notifier);
    notifier.reset();
    await notifier.flushSession();
    if (mounted) context.go(AppRoutes.lobby);
  }

  /// Returns whether to keep the sitting layout, or null when rematch is skipped.
  Future<bool?> _confirmRematch({bool allowSkip = false}) async {
    final l10n = AppLocalizations.of(context);
    var keepLayout = true;
    return showOneViewDialog<bool>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder: (dialogContext, setDialogState) {
              return AlertDialog(
                scrollable: true,
                title: Text(l10n.oneViewRematch),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(l10n.oneViewRematchBody),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: keepLayout,
                      onChanged:
                          (value) =>
                              setDialogState(() => keepLayout = value ?? true),
                      title: Text(l10n.oneViewRematchKeepLayout),
                    ),
                  ],
                ),
                actionsOverflowButtonSpacing: 8,
                actions: [
                  OutlinedButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: Text(
                      allowSkip
                          ? l10n.oneViewEndTableConfirm
                          : l10n.commonCancel,
                    ),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(dialogContext, keepLayout),
                    child: Text(l10n.oneViewRematch),
                  ),
                ],
              );
            },
          ),
    );
  }

  /// Picks a winner, or skip (no winner). Returns null when the user cancels
  /// (abort end-table).
  Future<({String? winnerPlayerId})?> _pickWinner(
    List<OneViewSeat> claimed,
    OneViewState table,
  ) async {
    final l10n = AppLocalizations.of(context);
    final suggested = table.suggestedWinner;
    return showOneViewDialog<({String? winnerPlayerId})>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        Future<void> choose(String? winnerId) async {
          if (suggested != null &&
              winnerId != null &&
              winnerId != suggested.playerId) {
            final confirmed = await showOneViewDialog<bool>(
              context: ctx,
              builder:
                  (confirmCtx) => AlertDialog(
                    scrollable: true,
                    title: Text(l10n.oneViewPickWinnerOverrideTitle),
                    content: Text(l10n.oneViewPickWinnerOverrideBody),
                    actionsOverflowButtonSpacing: 8,
                    actions: [
                      OutlinedButton(
                        onPressed: () => Navigator.pop(confirmCtx, false),
                        child: Text(l10n.commonCancel),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(confirmCtx, true),
                        child: Text(l10n.oneViewPickWinnerManual),
                      ),
                    ],
                  ),
            );
            if (confirmed != true) return;
          }
          if (ctx.mounted) {
            Navigator.pop(ctx, (winnerPlayerId: winnerId));
          }
        }

        return OneViewMenuDialog(
          title: l10n.oneViewPickWinnerTitle,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                suggested != null
                    ? l10n.oneViewPickWinnerSuggested(suggested.displayName)
                    : table.outcomeUnresolved
                    ? l10n.oneViewPickWinnerUnresolved
                    : l10n.oneViewPickWinnerBody,
                style: OneViewChrome.dialogBodyStyle(ctx),
              ),
              const SizedBox(height: 12),
              if (suggested != null)
                OneViewMenuAction(
                  icon: Icons.emoji_events_outlined,
                  leading: OneViewPortrait(url: suggested.cardArtUrl, size: 36),
                  label: suggested.displayName,
                  onTap: () => choose(suggested.playerId),
                ),
              for (final seat in claimed)
                if (suggested == null || seat.playerId != suggested.playerId)
                  OneViewMenuAction(
                    icon: Icons.person_outline_rounded,
                    leading: OneViewPortrait(url: seat.cardArtUrl, size: 36),
                    label: seat.displayName,
                    onTap: () => choose(seat.playerId),
                  ),
              const Divider(height: 24),
              OneViewMenuAction(
                icon: Icons.remove_rounded,
                label: l10n.oneViewPickWinnerSkip,
                onTap: () => choose(null),
              ),
              OutlinedButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(l10n.commonCancel),
              ),
            ],
          ),
        );
      },
    );
  }

  void _syncSeatKeys(int count) {
    while (_seatCardKeys.length < count) {
      _seatCardKeys.add(GlobalKey());
    }
    if (_seatCardKeys.length > count) {
      _seatCardKeys.removeRange(count, _seatCardKeys.length);
    }
  }

  void _clearAttackDrag() {
    _tip = null;
    _dragPointer = null;
    _dragFrom = null;
    _dragOrigin = null;
    _dragSamples.clear();
    _dragHover = null;
    _dragReached.clear();
  }

  void _onTablePointerDown(PointerDownEvent event) {
    // One finger owns the slide. A second finger on a shared phone must not
    // steal it or start a second attack.
    if (_dragPointer != null) return;
    final table = ref.read(oneViewProvider);
    if (!table.config.attackSwipeEnabled ||
        _attack != null ||
        _diceAnnouncement != null) {
      return;
    }
    final from = _seatAt(event.position, centerOnly: true);
    if (from == null ||
        table.seats[from].eliminationReason(table.config) != null) {
      return;
    }
    _dragPointer = event.pointer;
    _dragOrigin = event.position;
    _dragFrom = from;
  }

  void _armAttack(int index, Offset start) {
    if (_dragFrom != index || _dragOrigin != start || _tip != null) return;
    context.gameHapticMedium();
    setState(() => _tip = start);
  }

  Widget _attackArrow(Color color) {
    final board = _boardKey.currentContext!.findRenderObject()! as RenderBox;
    return IgnorePointer(
      child: CustomPaint(
        key: const ValueKey('attack-arrow'),
        painter: _AttackArrowPainter(
          board.globalToLocal(_dragOrigin!),
          board.globalToLocal(_tip!),
          color,
        ),
      ),
    );
  }

  void _onTablePointerMove(PointerMoveEvent event) {
    if (event.pointer != _dragPointer) return;
    final from = _dragFrom;
    final origin = _dragOrigin;
    if (_tip == null || from == null || origin == null || _attack != null) {
      return;
    }
    setState(() => _tip = event.position);
    final traveled =
        (event.position - origin).distance >= oneViewAttackMinTravel;
    if (!traveled && _dragSamples.isEmpty) return;
    final seat = _seatAt(event.position, centerOnly: false);
    if (traveled) _dragSamples.add(seat);
    final hover = _opponentSeat(seat, from);
    final entered = hover != null && !_dragReached.contains(hover);
    if (hover == _dragHover && !entered) return;
    setState(() {
      _dragHover = hover;
      if (hover != null) _dragReached.add(hover);
    });
    if (entered) context.gameHapticSelection();
  }

  /// A claimed opponent. The attacker's own card and empty seats stay plain.
  int? _opponentSeat(int? seat, int from) {
    if (seat == null || seat == from) return null;
    final table = ref.read(oneViewProvider);
    final seats = table.seats;
    if (seat < 0 ||
        seat >= seats.length ||
        !seats[seat].isClaimed ||
        seats[seat].eliminationReason(table.config) != null) {
      return null;
    }
    return seat;
  }

  void _onTablePointerUp(PointerUpEvent event) {
    if (event.pointer != _dragPointer) return;
    final from = _dragFrom;
    final origin = _dragOrigin;
    final samples = List<int?>.of(_dragSamples);
    final marked = _tip != null;
    _clearAttackDrag();
    void settle() {
      if (marked && mounted) setState(() {});
    }

    if (!marked || from == null || origin == null || _attack != null) {
      settle();
      return;
    }
    final table = ref.read(oneViewProvider);
    final seats = table.seats;
    if (from >= seats.length ||
        !seats[from].isClaimed ||
        seats[from].eliminationReason(table.config) != null) {
      settle();
      return;
    }
    final traveled =
        (event.position - origin).distance >= oneViewAttackMinTravel;
    final release = _seatAt(
      event.position,
      centerOnly: false,
      includeEmpty: true,
    );
    bool claimed(int index) =>
        seats[index].isClaimed &&
        seats[index].eliminationReason(table.config) == null;
    // Returning to the source cancels the entire selection.
    if (release == from || (!traveled && samples.isEmpty)) {
      settle();
      return;
    }
    final targets = oneViewAttackTargets(
      from: from,
      samples: [...samples, release],
      seatCount: seats.length,
      isClaimed: claimed,
    );
    if (targets.isEmpty) {
      if (release != null && seats[release].isEmpty) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.of(context).oneViewAttackNeedsPlayer,
              ),
              duration: const Duration(seconds: 2),
            ),
          );
      }
      settle();
      return;
    }
    final layout =
        table.layout.fits(seats.length)
            ? table.layout
            : OneViewSeatLayout.defaultFor(seats.length);
    setState(
      () =>
          _attack = (
            from: from,
            targets: targets,
            faceDown:
                oneViewSeatUpsideDown(layout.split, from) !=
                seats[from].flipped,
          ),
    );
  }

  void _onTablePointerCancel(PointerCancelEvent event) {
    if (event.pointer != _dragPointer) return;
    final marked = _tip != null;
    _clearAttackDrag();
    if (marked && mounted) setState(() {});
  }

  /// [centerOnly] keeps the drag off the − / + bands. The release can land
  /// anywhere on the other card.
  int? _seatAt(
    Offset global, {
    required bool centerOnly,
    bool includeEmpty = false,
  }) {
    final table = ref.read(oneViewProvider);
    final seats = table.seats;
    final count = math.min(seats.length, _seatCardKeys.length);
    for (var i = 0; i < count; i++) {
      if (!includeEmpty && !seats[i].isClaimed) continue;
      final render = _seatCardKeys[i].currentContext?.findRenderObject();
      if (render is! RenderBox || !render.attached || !render.hasSize) {
        continue;
      }
      final local = render.globalToLocal(global);
      final rect =
          centerOnly
              ? oneViewAttackCenter(
                render.size,
                hub: _hubInsets(table.layout.split, seats.length, i),
              )
              : Offset.zero & render.size;
      if (rect.contains(local)) return i;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColorTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(oneViewProvider);

    if (_resumeBlock != null) {
      return Scaffold(
        backgroundColor: colors.backgroundPrimary,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(LayoutTokens.gr4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.oneViewSessionCorrupt,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: colors.textPrimary),
                ),
                const SizedBox(height: LayoutTokens.gr3),
                FilledButton(
                  onPressed: () async {
                    setState(() {
                      _restoring = true;
                      _resumeBlock = null;
                    });
                    await ref.read(oneViewProvider.notifier).retryResume();
                    await _restoreSession();
                  },
                  child: Text(l10n.oneViewSessionRetry),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_restoring || !state.started || state.seats.isEmpty) {
      if (!_restoring) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          context.go(AppRoutes.oneViewSetup);
        });
      }
      return Scaffold(
        backgroundColor: colors.backgroundPrimary,
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    _syncSeatKeys(state.seats.length);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_attack != null) {
          setState(() => _attack = null);
        } else if (_diceAnnouncement != null) {
          setState(() => _diceAnnouncement = null);
        } else {
          unawaited(_leave());
        }
      },
      child: Scaffold(
        backgroundColor: colors.backgroundPrimary,
        // The activity keeps its size while this route is open. Menus lift
        // themselves. The table must not reflow when the keyboard appears.
        resizeToAvoidBottomInset: false,
        // Inset seats from status / nav / cutout so +/- and life never sit
        // under system chrome. No reserved tool bar — only system SafeArea.
        body: MediaQuery.removeViewInsets(
          context: context,
          removeBottom: true,
          child: SafeArea(
            maintainBottomViewPadding: true,
            child: Stack(
              key: _boardKey,
              fit: StackFit.expand,
              children: [
                Listener(
                  onPointerDown: _onTablePointerDown,
                  onPointerMove: _onTablePointerMove,
                  onPointerUp: _onTablePointerUp,
                  onPointerCancel: _onTablePointerCancel,
                  child: _SeatLayout(
                    seats: state.seats,
                    layout: state.layout,
                    teamsEnabled: state.config.teamsEnabled,
                    config: state.config,
                    activePlayerId:
                        state.trackTurns ? state.activePlayerId : null,
                    turnStartedAt:
                        state.trackTurns ? state.turnStartedAt : null,
                    cardKeys: _seatCardKeys,
                    attackHover: _dragHover,
                    attackReached: _dragReached,
                    onSeatTap: (i) => _onSeatTap(i, state.seats[i]),
                    onLifeDelta: (i, d) {
                      ref.read(oneViewProvider.notifier).adjustLife(i, d);
                    },
                  ),
                ),
                // With no seam, keep the menu clear of both the footer
                // and the lower life button regardless of seat rotation.
                Padding(
                  padding: EdgeInsets.all(state.seats.length == 1 ? 20 : 0),
                  child: Align(
                    alignment:
                        state.seats.length == 1
                            ? Alignment.bottomRight
                            : Alignment.center,
                    child: _CenterHub(
                      size: _hubSize(state.seats.length),
                      onOpen: () => _showHubMenu(l10n),
                    ),
                  ),
                ),
                if (_tip != null) _attackArrow(colors.primaryAccent),
                if (_diceAnnouncement != null)
                  Positioned.fill(
                    child: OneViewDiceOverlay(
                      announcement: _diceAnnouncement!,
                      onDismiss: () => setState(() => _diceAnnouncement = null),
                    ),
                  ),
                if (_attack != null)
                  Positioned.fill(
                    child: OneViewAttackOverlay(
                      attackerIndex: _attack!.from,
                      defenderIndexes: _attack!.targets,
                      faceAttackerUpsideDown: _attack!.faceDown,
                      onDismiss: () {
                        if (!mounted) return;
                        setState(() => _attack = null);
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _onSeatTap(int index, OneViewSeat seat) async {
    if (seat.isEmpty) {
      await _showClaimSheet(index);
      return;
    }
    await _showSeatTools(index, seat);
  }

  Future<void> _showClaimSheet(int seatIndex) async {
    final l10n = AppLocalizations.of(context);
    await showOneViewDialog<void>(
      context: context,
      builder: (ctx) {
        return _faceSeat(
          seatIndex,
          OneViewMenuDialog(
            title: l10n.oneViewClaimSeatTitle,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OneViewMenuAction(
                  icon: Icons.person_rounded,
                  label: l10n.oneViewSitAsMe,
                  subtitle:
                      ref.read(profileRepositoryProvider).getProfile() == null
                          ? l10n.oneViewSitAsMeSubtitle
                          : l10n.oneViewUseProfile(
                            ref
                                .read(profileRepositoryProvider)
                                .getProfile()!
                                .username,
                          ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final ok = ref
                        .read(oneViewProvider.notifier)
                        .claimAsMe(seatIndex);
                    if (!ok && mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(l10n.oneViewSitBlocked)),
                      );
                      return;
                    }
                    if (!mounted) return;
                    await showOneViewDeckPicker(context, ref, seatIndex);
                  },
                ),
                OneViewMenuAction(
                  icon: Icons.qr_code_scanner_rounded,
                  label: l10n.oneViewLoadViaQr,
                  subtitle: l10n.oneViewLoadViaQrSubtitle,
                  onTap: () async {
                    Navigator.pop(ctx);
                    await _scanSitCode(seatIndex);
                  },
                ),
                OneViewMenuAction(
                  icon: Icons.person_outline_rounded,
                  label: l10n.oneViewSitAsGuest,
                  subtitle: l10n.oneViewSitAsGuestSubtitle,
                  onTap: () async {
                    Navigator.pop(ctx);
                    await _guestNameThenClaim(seatIndex);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _guestNameThenClaim(int seatIndex) async {
    final l10n = AppLocalizations.of(context);
    final controller = TextEditingController();
    final name = await showOneViewDialog<String>(
      context: context,
      builder: (ctx) {
        return _faceSeat(
          seatIndex,
          OneViewFormDialog(
            title: l10n.oneViewGuestNameTitle,
            submitLabel: l10n.oneViewSitAsGuest,
            onSubmit: () => Navigator.pop(ctx, controller.text),
            content: TextField(
              controller: controller,
              autofocus: true,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(hintText: l10n.oneViewGuestNameHint),
              onSubmitted: (v) => Navigator.pop(ctx, v),
            ),
          ),
        );
      },
    );
    // Dispose after the dialog route finishes tearing down — disposing
    // immediately races the exit animation and red-screens the table.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      controller.dispose();
    });
    // Cancel / dismiss must not claim a seat.
    if (!mounted || name == null) return;
    final guestName =
        name.trim().isEmpty ? l10n.oneViewSitAsGuest : name.trim();
    ref.read(oneViewProvider.notifier).claimAsGuest(seatIndex, name: guestName);
  }

  Future<void> _renameSeat(int seatIndex, {required bool faceDown}) async {
    final l10n = AppLocalizations.of(context);
    final seat = ref.read(oneViewProvider).seats[seatIndex];
    if (seat.isEmpty) return;
    final controller = TextEditingController(text: seat.displayName);
    final name = await showOneViewDialog<String>(
      context: context,
      builder: (ctx) {
        return RotatedBox(
          quarterTurns: faceDown ? 2 : 0,
          child: OneViewFormDialog(
            title: l10n.oneViewRename,
            submitLabel: l10n.commonSave,
            onSubmit: () => Navigator.pop(ctx, controller.text),
            content: TextField(
              controller: controller,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(hintText: l10n.oneViewRenameHint),
              onSubmitted: (value) => Navigator.pop(ctx, value),
            ),
          ),
        );
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      controller.dispose();
    });
    if (!mounted || name == null) return;
    await ref.read(oneViewProvider.notifier).renameSeat(seatIndex, name);
  }

  Future<void> _scanSitCode(int seatIndex) async {
    final l10n = AppLocalizations.of(context);
    final parsed = await Navigator.of(
      context,
    ).push<({String playerId, String username, String? avatarUrl})>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder:
            (_) => OneViewQrScanner<
              ({String playerId, String username, String? avatarUrl})
            >(
              title: l10n.oneViewScanSitCode,
              hint: l10n.oneViewScanProfileHint,
              invalidMessage: l10n.oneViewInvalidProfileQr,
              parse: OneViewSitCode.parse,
            ),
      ),
    );
    if (parsed == null || !mounted) return;
    final ok = ref
        .read(oneViewProvider.notifier)
        .claimFromSitCode(
          seatIndex: seatIndex,
          playerId: parsed.playerId,
          username: parsed.username,
          avatarUrl: parsed.avatarUrl,
        );
    if (!ok) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.oneViewSitBlocked)));
      return;
    }
    // Local decks belong to this phone's profile. Another player's code
    // already brought their photo.
    final localId = ref.read(profileRepositoryProvider).getProfile()?.playerId;
    final seatedId = ref.read(oneViewProvider).seats[seatIndex].playerId;
    if (localId != null && seatedId == localId && mounted) {
      await showOneViewDeckPicker(context, ref, seatIndex);
    }
  }

  Future<void> _showSeatTools(int index, OneViewSeat seat) async {
    final l10n = AppLocalizations.of(context);
    final table = ref.read(oneViewProvider);
    final faceDown = oneViewSeatFacesDown(
      layout: table.layout,
      seatCount: table.seats.length,
      seatIndex: index,
      flipped: seat.flipped,
    );
    var tab = 0;
    // Open follow-up routes from the table, never from a closing dialog.
    final next = await showOneViewDialog<Future<void> Function()>(
      context: context,
      builder: (ctx) {
        return RotatedBox(
          quarterTurns: faceDown ? 2 : 0,
          child: StatefulBuilder(
            builder:
                (_, changeTab) => Consumer(
                  builder: (context, ref, _) {
                    final table = ref.watch(oneViewProvider);
                    final allSeats = table.seats;
                    final live = allSeats[index];
                    final colors = AppColorTokens.of(context);
                    final notifier = ref.read(oneViewProvider.notifier);
                    final others = allSeats.where(
                      (s) => s.index != index && s.isClaimed,
                    );
                    final commanderEnabled = table.commanderDamageEnabled;
                    return OneViewMenuDialog(
                      expandBody: true,
                      maxHeight:
                          commanderEnabled && others.length >= 3 ? 632 : 560,
                      maxWidth: 560,
                      titleWidget: Text(
                        live.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: OneViewChrome.dialogTitleStyle(context),
                      ),
                      child: _SeatPanel(
                        selected: tab,
                        tabs: _SeatTabs(
                          selected: tab,
                          onSelect: (value) => changeTab(() => tab = value),
                        ),
                        children: [
                          if (tab == 0) ...[
                            _SeatCounterRow(
                              label: l10n.oneViewPoisonLabel,
                              value: live.poison,
                              lethal: live.poison >= GameConstants.poisonKo,
                              minusLabel: l10n.oneViewPoisonMinus,
                              plusLabel: l10n.oneViewPoisonPlus,
                              onMinus: () => notifier.adjustPoison(index, -1),
                              onPlus: () => notifier.adjustPoison(index, 1),
                            ),
                            if (commanderEnabled) ...[
                              const SizedBox(height: LayoutTokens.gr4),
                              _SeatMenuLabel(l10n.oneViewCommanderDamageLabel),
                              if (others.isEmpty && table.departed.isEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    top: LayoutTokens.gr1,
                                    bottom: LayoutTokens.gr2,
                                  ),
                                  child: Text(
                                    l10n.oneViewCommanderDamageEmpty,
                                    style: OneViewChrome.dialogBodyStyle(
                                      context,
                                    ),
                                  ),
                                )
                              else
                                Column(
                                  children: [
                                    for (final from in others) ...[
                                      _SeatCounterRow(
                                        label: from.displayName,
                                        portraitUrl: from.cardArtUrl,
                                        showPortrait: true,
                                        value:
                                            live.commanderDamageFrom[from
                                                .index] ??
                                            0,
                                        lethal:
                                            (live.commanderDamageFrom[from
                                                    .index] ??
                                                0) >=
                                            GameConstants.commanderDamageKo,
                                        minusLabel: l10n.lifeA11yDecrease,
                                        plusLabel: l10n.lifeA11yIncrease,
                                        onMinus:
                                            () =>
                                                notifier.adjustCommanderDamage(
                                                  targetSeatIndex: index,
                                                  fromSeatIndex: from.index,
                                                  delta: -1,
                                                ),
                                        onPlus:
                                            () =>
                                                notifier.adjustCommanderDamage(
                                                  targetSeatIndex: index,
                                                  fromSeatIndex: from.index,
                                                  delta: 1,
                                                ),
                                      ),
                                      if (from.hasPartner ||
                                          (live.partnerDamageFrom[from.index] ??
                                                  0) >
                                              0)
                                        _SeatCounterRow(
                                          label:
                                              from.partnerCommanderName ??
                                              l10n.oneViewAttackPartner,
                                          portraitUrl:
                                              from.partnerCommanderImageUrl,
                                          showPortrait: true,
                                          value:
                                              live.partnerDamageFrom[from
                                                  .index] ??
                                              0,
                                          lethal:
                                              (live.partnerDamageFrom[from
                                                      .index] ??
                                                  0) >=
                                              GameConstants.commanderDamageKo,
                                          minusLabel: l10n.lifeA11yDecrease,
                                          plusLabel: l10n.lifeA11yIncrease,
                                          onMinus:
                                              () => notifier
                                                  .adjustCommanderDamage(
                                                    targetSeatIndex: index,
                                                    fromSeatIndex: from.index,
                                                    delta: -1,
                                                    fromPartner: true,
                                                  ),
                                          onPlus:
                                              () => notifier
                                                  .adjustCommanderDamage(
                                                    targetSeatIndex: index,
                                                    fromSeatIndex: from.index,
                                                    delta: 1,
                                                    fromPartner: true,
                                                  ),
                                        ),
                                    ],
                                    for (final departed in table.departed) ...[
                                      _SeatCounterRow(
                                        label: l10n.oneViewDepartedDamage(
                                          departed.username,
                                        ),
                                        value:
                                            live.departedCommanderDamageFrom[departed
                                                .playerId] ??
                                            0,
                                        lethal:
                                            (live.departedCommanderDamageFrom[departed
                                                    .playerId] ??
                                                0) >=
                                            GameConstants.commanderDamageKo,
                                        minusLabel: l10n.lifeA11yDecrease,
                                        plusLabel: l10n.lifeA11yIncrease,
                                        onMinus:
                                            () => notifier
                                                .adjustDepartedCommanderDamage(
                                                  targetSeatIndex: index,
                                                  fromPlayerId:
                                                      departed.playerId,
                                                  delta: -1,
                                                ),
                                        onPlus:
                                            () => notifier
                                                .adjustDepartedCommanderDamage(
                                                  targetSeatIndex: index,
                                                  fromPlayerId:
                                                      departed.playerId,
                                                  delta: 1,
                                                ),
                                      ),
                                      if (departed.hasPartner ||
                                          live.sourceHasPartnerDamage(
                                            departed.playerId,
                                          ))
                                        _SeatCounterRow(
                                          label:
                                              departed.partnerCommanderName ??
                                              l10n.oneViewAttackPartner,
                                          value:
                                              live.departedPartnerDamageFrom[departed
                                                  .playerId] ??
                                              0,
                                          lethal:
                                              (live.departedPartnerDamageFrom[departed
                                                      .playerId] ??
                                                  0) >=
                                              GameConstants.commanderDamageKo,
                                          minusLabel: l10n.lifeA11yDecrease,
                                          plusLabel: l10n.lifeA11yIncrease,
                                          onMinus:
                                              () => notifier
                                                  .adjustDepartedCommanderDamage(
                                                    targetSeatIndex: index,
                                                    fromPlayerId:
                                                        departed.playerId,
                                                    delta: -1,
                                                    fromPartner: true,
                                                  ),
                                          onPlus:
                                              () => notifier
                                                  .adjustDepartedCommanderDamage(
                                                    targetSeatIndex: index,
                                                    fromPlayerId:
                                                        departed.playerId,
                                                    delta: 1,
                                                    fromPartner: true,
                                                  ),
                                        ),
                                    ],
                                  ],
                                ),
                            ],
                            for (final item in [
                              ('energy', l10n.dialsLabelEnergy),
                              ('experience', l10n.dialsLabelExp),
                              ('rad', l10n.dialsLabelRad),
                              ('treasure', l10n.dialsLabelTreasure),
                              ('blood', l10n.dialsLabelBlood),
                              ('clue', l10n.dialsLabelClue),
                            ])
                              if ((live.extraCounters[item.$1] ?? 0) != 0)
                                _SeatCounterRow(
                                  label: item.$2,
                                  value: live.extraCounters[item.$1] ?? 0,
                                  lethal: false,
                                  minusLabel: l10n.lifeA11yDecrease,
                                  plusLabel: l10n.lifeA11yIncrease,
                                  onMinus:
                                      () => notifier.adjustExtraCounter(
                                        index,
                                        item.$1,
                                        -1,
                                      ),
                                  onPlus:
                                      () => notifier.adjustExtraCounter(
                                        index,
                                        item.$1,
                                        1,
                                      ),
                                ),
                            OneViewMenuAction(
                              icon: Icons.add_circle_outline_rounded,
                              label: l10n.dialsAddCounterTitle,
                              onTap:
                                  () => Navigator.pop(
                                    ctx,
                                    () => _showExtraCounters(index, faceDown),
                                  ),
                            ),
                          ] else if (tab == 1) ...[
                            OneViewMenuAction(
                              icon: Icons.shield_outlined,
                              label: l10n.oneViewIdentityTitle,
                              detail: live.commanderIdentity,
                              onTap:
                                  () => Navigator.pop(
                                    ctx,
                                    () => showOneViewIdentitySheet(
                                      this.context,
                                      this.ref,
                                      index,
                                    ),
                                  ),
                            ),
                            if (!live.isGuest &&
                                live.playerId ==
                                    ref
                                        .read(profileRepositoryProvider)
                                        .getProfile()
                                        ?.playerId &&
                                !table.playHasBegun)
                              OneViewMenuAction(
                                icon: Icons.style_outlined,
                                label: l10n.oneViewChangeDeck,
                                onTap:
                                    () => Navigator.pop(
                                      ctx,
                                      () => showOneViewDeckPicker(
                                        this.context,
                                        this.ref,
                                        index,
                                      ),
                                    ),
                              ),
                            OneViewMenuAction(
                              icon: Icons.image_outlined,
                              label: l10n.oneViewCardArt,
                              detail: live.artOverrideName,
                              onTap:
                                  () => Navigator.pop(
                                    ctx,
                                    () => showOneViewArtPicker(
                                      this.context,
                                      this.ref,
                                      index,
                                    ),
                                  ),
                            ),

                            _SeatAppearance(seat: live, notifier: notifier),
                          ] else ...[
                            OneViewMenuAction(
                              icon: Icons.edit_outlined,
                              label: l10n.oneViewRename,
                              onTap:
                                  () => Navigator.pop(
                                    ctx,
                                    () =>
                                        _renameSeat(index, faceDown: faceDown),
                                  ),
                            ),
                            OneViewMenuAction(
                              icon: Icons.rotate_right_rounded,
                              label: l10n.cardViewerFlip,
                              onTap: () {
                                notifier.rotateSeat(index);
                                Navigator.pop(ctx);
                              },
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: LayoutTokens.gr2,
                              ),
                              child: Divider(
                                height: 1,
                                color: colors.borderSubtle,
                              ),
                            ),
                            if (table.playHasBegun)
                              OneViewMenuAction(
                                icon: Icons.logout_rounded,
                                label: l10n.oneViewLeaveSeat,
                                color: colors.error,
                                onTap: () async {
                                  final confirmed = await showOneViewDialog<
                                    bool
                                  >(
                                    context: context,
                                    builder:
                                        (dialogContext) => _faceSeat(
                                          index,
                                          AlertDialog(
                                            scrollable: true,
                                            title: Text(l10n.oneViewLeaveSeat),
                                            content: Text(
                                              l10n.oneViewLeaveSeatBody(
                                                live.displayName,
                                              ),
                                            ),
                                            actionsOverflowButtonSpacing: 8,
                                            actions: [
                                              OutlinedButton(
                                                onPressed:
                                                    () => Navigator.pop(
                                                      dialogContext,
                                                      false,
                                                    ),
                                                child: Text(l10n.commonCancel),
                                              ),
                                              FilledButton(
                                                style:
                                                    OneViewChrome.destructiveAction(
                                                      context,
                                                    ),
                                                onPressed:
                                                    () => Navigator.pop(
                                                      dialogContext,
                                                      true,
                                                    ),
                                                child: Text(
                                                  l10n.oneViewLeaveSeat,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                  );
                                  if (confirmed == true && ctx.mounted) {
                                    notifier.leaveSeat(index);
                                    Navigator.pop(ctx);
                                  }
                                },
                              ),
                            OneViewMenuAction(
                              icon: Icons.person_off_outlined,
                              label: l10n.oneViewClearSeat,
                              color: colors.error,
                              onTap: () async {
                                final confirmed = await showOneViewDialog<bool>(
                                  context: context,
                                  builder:
                                      (dialogContext) => _faceSeat(
                                        index,
                                        AlertDialog(
                                          scrollable: true,
                                          title: Text(l10n.oneViewClearSeat),
                                          content: Text(
                                            table.playHasBegun
                                                ? l10n
                                                    .oneViewClearSeatMistakeBody
                                                : l10n.oneViewRemoveSeatBody(
                                                  live.displayName,
                                                ),
                                          ),
                                          actionsOverflowButtonSpacing: 8,
                                          actions: [
                                            OutlinedButton(
                                              onPressed:
                                                  () => Navigator.pop(
                                                    dialogContext,
                                                    false,
                                                  ),
                                              child: Text(l10n.commonCancel),
                                            ),
                                            FilledButton(
                                              style:
                                                  OneViewChrome.destructiveAction(
                                                    context,
                                                  ),
                                              onPressed:
                                                  () => Navigator.pop(
                                                    dialogContext,
                                                    true,
                                                  ),
                                              child: Text(
                                                l10n.oneViewClearSeat,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                );
                                if (confirmed == true && ctx.mounted) {
                                  notifier.clearSeat(index);
                                  Navigator.pop(ctx);
                                }
                              },
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
          ),
        );
      },
    );
    if (mounted && next != null) await next();
  }

  Future<void> _showExtraCounters(int index, bool faceDown) async {
    await showOneViewDialog<void>(
      context: context,
      builder:
          (ctx) => RotatedBox(
            quarterTurns: faceDown ? 2 : 0,
            child: Consumer(
              builder: (context, ref, _) {
                final l10n = AppLocalizations.of(context);
                final seat = ref.watch(
                  oneViewProvider.select((s) => s.seats[index]),
                );
                final notifier = ref.read(oneViewProvider.notifier);
                return OneViewMenuDialog(
                  title: l10n.dialsAddCounterTitle,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final item in [
                        ('energy', l10n.dialsLabelEnergy),
                        ('experience', l10n.dialsLabelExp),
                        ('rad', l10n.dialsLabelRad),
                        ('treasure', l10n.dialsLabelTreasure),
                        ('blood', l10n.dialsLabelBlood),
                        ('clue', l10n.dialsLabelClue),
                      ])
                        _SeatCounterRow(
                          label: item.$2,
                          value: seat.extraCounters[item.$1] ?? 0,
                          lethal: false,
                          minusLabel: l10n.lifeA11yDecrease,
                          plusLabel: l10n.lifeA11yIncrease,
                          onMinus:
                              () => notifier.adjustExtraCounter(
                                index,
                                item.$1,
                                -1,
                              ),
                          onPlus:
                              () => notifier.adjustExtraCounter(
                                index,
                                item.$1,
                                1,
                              ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
    );
  }

  Future<void> _showHubMenu(AppLocalizations l10n) async {
    final colors = AppColorTokens.of(context);
    await showOneViewDialog<void>(
      context: context,
      builder: (ctx) {
        final landscape =
            MediaQuery.sizeOf(ctx).width > MediaQuery.sizeOf(ctx).height;
        Widget action({
          required IconData icon,
          required String label,
          required VoidCallback onTap,
          Color? color,
        }) {
          return OneViewMenuAction(
            icon: icon,
            label: label,
            onTap: onTap,
            color: color,
          );
        }

        final table = ref.read(oneViewProvider);
        final entries = <Widget>[
          if (table.trackTurns && table.activePlayerId != null)
            action(
              icon: Icons.skip_next_rounded,
              label: l10n.gameEndTurn,
              onTap: () {
                Navigator.pop(ctx);
                ref.read(oneViewProvider.notifier).nextTurn();
              },
            ),
          if (table.trackTurns &&
              table.seats.where((s) => s.isClaimed).length > 1)
            action(
              icon: Icons.shuffle_rounded,
              label: l10n.firstPlayerRollTitle,
              onTap: () {
                Navigator.pop(ctx);
                ref.read(oneViewProvider.notifier).randomStartingPlayer();
              },
            ),
          action(
            icon: Icons.casino_rounded,
            label: l10n.tableToolsTitle,
            onTap: () async {
              Navigator.pop(ctx);
              final profile = ref.read(profileRepositoryProvider).getProfile();
              final roll = await showOneViewDiceSheet(
                context,
                rollerName: profile?.username ?? 'Table',
              );
              if (roll != null && mounted) {
                setState(() => _diceAnnouncement = roll);
              }
            },
          ),
          if (ref.read(oneViewProvider).config.teamsEnabled)
            action(
              icon: Icons.palette_rounded,
              label: l10n.oneViewColorsTitle,
              onTap: () async {
                Navigator.pop(ctx);
                await showOneViewColorsSheet(context, ref);
              },
            ),
          action(
            icon: Icons.tune_rounded,
            label: l10n.oneViewMidGameSettings,
            onTap: () async {
              Navigator.pop(ctx);
              await showOneViewSettingsSheet(context, ref);
            },
          ),
          action(
            icon: Icons.groups_rounded,
            label: l10n.oneViewPlayerCountTitle,
            onTap: () async {
              Navigator.pop(ctx);
              await showOneViewPlayerCountSheet(context, ref);
            },
          ),
          action(
            icon: Icons.grid_view_rounded,
            label: l10n.oneViewLayoutTitle,
            onTap: () async {
              Navigator.pop(ctx);
              await showOneViewLayoutPicker(context, ref);
            },
          ),
        ];
        final resetLife = action(
          icon: Icons.restart_alt_rounded,
          label: l10n.oneViewResetLife,
          onTap: () async {
            Navigator.pop(ctx);
            final confirmed = await showOneViewDialog<bool>(
              context: context,
              builder:
                  (dialogContext) => OneViewFormDialog(
                    title: l10n.oneViewResetLife,
                    submitLabel: l10n.oneViewResetLife,
                    onSubmit: () => Navigator.pop(dialogContext, true),
                    content: Text(
                      l10n.oneViewResetLifeBody(
                        ref.read(oneViewProvider).config.startingLife,
                      ),
                      style: OneViewChrome.dialogBodyStyle(dialogContext),
                    ),
                  ),
            );
            if (confirmed == true && mounted) {
              ref.read(oneViewProvider.notifier).resetLifeTotals();
            }
          },
        );
        final pairing = action(
          icon: Icons.qr_code_2_rounded,
          label: l10n.oneViewShowPairing,
          onTap: () async {
            Navigator.pop(ctx);
            await showOneViewPairingSheet(context, ref);
          },
        );
        final rematch = action(
          icon: Icons.replay_rounded,
          label: l10n.oneViewRematch,
          onTap: () {
            Navigator.pop(ctx);
            unawaited(_finishTable(rematch: true));
          },
        );
        final endTable = action(
          icon: Icons.exit_to_app_rounded,
          label: l10n.oneViewEndTableConfirm,
          color: colors.error,
          onTap: () {
            Navigator.pop(ctx);
            _leave();
          },
        );

        const columnGap = SizedBox(width: LayoutTokens.gr3);
        const rowGap = SizedBox(height: LayoutTokens.gr2);
        final rule = Padding(
          padding: const EdgeInsets.symmetric(vertical: LayoutTokens.gr2),
          child: Divider(height: 1, color: colors.borderSubtle),
        );

        Widget body;
        if (landscape) {
          final rows = <Widget>[];
          for (var i = 0; i < entries.length; i += 2) {
            if (rows.isNotEmpty) rows.add(rowGap);
            final right = i + 1 < entries.length ? entries[i + 1] : null;
            rows.add(
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: entries[i]),
                    columnGap,
                    Expanded(child: right ?? const SizedBox.shrink()),
                  ],
                ),
              ),
            );
          }
          body = Column(
            mainAxisSize: MainAxisSize.min,
            children: [...rows, pairing, rule, resetLife, rematch, endTable],
          );
        } else {
          body = Column(
            mainAxisSize: MainAxisSize.min,
            children: [...entries, pairing, rule, resetLife, rematch, endTable],
          );
        }

        return OneViewMenuDialog(title: l10n.oneViewTableMenu, child: body);
      },
    );
  }
}

/// Reset scrolling only for the incoming controls, keeping
/// the heading and tabs still and avoiding duplicate outgoing tap targets.
class _SeatPanel extends StatelessWidget {
  const _SeatPanel({
    required this.selected,
    required this.tabs,
    required this.children,
  });
  final int selected;
  final Widget tabs;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final panel = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        tabs,
        Flexible(
          child: GameMenuScrollBody(
            key: ValueKey(selected),
            padding: const EdgeInsets.only(top: 12, bottom: 8),
            child:
                MediaQuery.disableAnimationsOf(context)
                    ? panel
                    : TweenAnimationBuilder<double>(
                      duration: MotionTokens.fast,
                      curve: Curves.easeOut,
                      tween: Tween(begin: 0.0, end: 1.0),
                      child: panel,
                      builder:
                          (_, t, child) => Transform.translate(
                            offset: Offset(0, 5 * (1 - t)),
                            child: Opacity(
                              opacity: 0.6 + 0.4 * t,
                              child: child,
                            ),
                          ),
                    ),
          ),
        ),
      ],
    );
  }
}

class _SeatTabs extends StatelessWidget {
  const _SeatTabs({required this.selected, required this.onSelect});
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColorTokens.of(context);
    final labels = [
      l10n.oneViewMenuCounters,
      l10n.settingsSectionAppearance,
      l10n.tableToolPlayerFallback,
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: RadiusTokens.radiusXl,
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            for (var i = 0; i < labels.length; i++)
              Expanded(
                flex: i == 1 ? 12 : 10,
                child: Semantics(
                  selected: selected == i,
                  button: true,
                  child: Material(
                    color: selected == i ? colors.surface : Colors.transparent,
                    borderRadius: RadiusTokens.radiusLgIncreased,
                    child: InkWell(
                      borderRadius: RadiusTokens.radiusLgIncreased,
                      onTap: () => onSelect(i),
                      child: Container(
                        alignment: Alignment.center,
                        constraints: const BoxConstraints(minHeight: 48),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 3,
                          vertical: 6,
                        ),
                        child: Text(
                          labels[i],
                          textAlign: TextAlign.center,
                          style: GoogleFonts.lato(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color:
                                selected == i
                                    ? colors.primaryAccent
                                    : colors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SeatAppearance extends StatefulWidget {
  const _SeatAppearance({required this.seat, required this.notifier});
  final OneViewSeat seat;
  final OneViewNotifier notifier;
  @override
  State<_SeatAppearance> createState() => _SeatAppearanceState();
}

class _SeatAppearanceState extends State<_SeatAppearance> {
  double? preview;
  @override
  Widget build(BuildContext context) {
    final seat = widget.seat;
    final l10n = AppLocalizations.of(context);
    final value = preview ?? seat.artVisibility;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        _SeatMenuLabel(l10n.oneViewSeatColor),
        LayoutBuilder(
          builder: (context, constraints) {
            const palette = ColorTokens.playerPalette;
            // Keep all six targets at least 48dp, without an orphan swatch.
            final columns =
                constraints.maxWidth >=
                        palette.length * kMinInteractiveDimension
                    ? palette.length
                    : 3;
            return Wrap(
              alignment: WrapAlignment.center,
              children: [
                for (final (index, color) in palette.indexed)
                  SizedBox(
                    width: (constraints.maxWidth / columns).floorToDouble(),
                    child: Center(
                      child: Semantics(
                        selected: color == seat.seatColor,
                        child: IconButton(
                          tooltip: l10n.oneViewColorNumber(index + 1),
                          onPressed:
                              () => widget.notifier.setSeatAppearance(
                                seat.index,
                                color: color,
                              ),
                          icon: CircleAvatar(
                            radius: 16,
                            backgroundColor: color,
                            child:
                                color == seat.seatColor
                                    ? const Icon(
                                      Icons.check_rounded,
                                      color: Colors.black,
                                      size: 20,
                                    )
                                    : null,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        _SeatMenuLabel(
          '${l10n.oneViewArtVisibility} · ${(value * 100).round()}%',
        ),
        ClipRRect(
          borderRadius: RadiusTokens.radiusLgIncreased,
          child: SizedBox(
            height: 80,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: seat.seatColor.withValues(alpha: 0.08)),
                OneViewSeatArtwork(seat: seat, visibility: value),
                Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${seat.life}',
                      style: GoogleFonts.barlowCondensed(
                        fontSize: 54,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Slider(
          value: value,
          max: 0.45,
          divisions: 45,
          semanticFormatterCallback: (v) => '${(v * 100).round()}%',
          onChanged: (v) => setState(() => preview = v),
          onChangeEnd: (v) {
            widget.notifier.setSeatAppearance(seat.index, visibility: v);
            setState(() => preview = null);
          },
        ),
      ],
    );
  }
}

class _SeatMenuLabel extends StatelessWidget {
  const _SeatMenuLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: LayoutTokens.gr1),
      child: Text(text, style: OneViewChrome.menuSectionStyle(context)),
    );
  }
}

/// One counter that can change or end the life total: a label and − / +.
class _SeatCounterRow extends StatelessWidget {
  const _SeatCounterRow({
    required this.label,
    required this.value,
    required this.lethal,
    required this.minusLabel,
    required this.plusLabel,
    required this.onMinus,
    required this.onPlus,
    this.portraitUrl,
    this.showPortrait = false,
  });

  final String? portraitUrl;
  final bool showPortrait;
  final String label;
  final int value;
  final bool lethal;
  final String minusLabel;
  final String plusLabel;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    final colors = AppColorTokens.of(context);
    final heading = Row(
      children: [
        if (showPortrait) ...[
          OneViewPortrait(url: portraitUrl, size: 28),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: OneViewChrome.menuLabelStyle(context),
          ),
        ),
      ],
    );
    final controls = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _SeatStepButton(
          icon: Icons.remove_rounded,
          tooltip: minusLabel,
          onPressed: onMinus,
        ),
        const SizedBox(width: LayoutTokens.gr1),
        SizedBox(
          width: 48,
          child: TweenAnimationBuilder<double>(
            key: ValueKey(value),
            tween: Tween(begin: 0.93, end: 1.0),
            duration:
                MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : MotionTokens.fast,
            builder:
                (_, scale, child) =>
                    Transform.scale(scale: scale, child: child),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '$value',
                textAlign: TextAlign.center,
                style: GoogleFonts.barlowCondensed(
                  color: lethal ? colors.error : colors.textPrimary,
                  fontSize: 32,
                  fontWeight: FontWeight.w600,
                  height: 1,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: LayoutTokens.gr1),
        _SeatStepButton(
          icon: Icons.add_rounded,
          tooltip: plusLabel,
          onPressed: onPlus,
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        // Leave room for names and portraits on small or rotated screens.
        final stack =
            constraints.maxWidth < 284 ||
            MediaQuery.textScalerOf(context).scale(16) > 20;
        if (stack) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading,
                const SizedBox(height: 4),
                Center(child: controls),
              ],
            ),
          );
        }
        return ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Row(
            children: [
              Expanded(child: heading),
              const SizedBox(width: 8),
              controls,
            ],
          ),
        );
      },
    );
  }
}

class _SeatStepButton extends StatelessWidget {
  const _SeatStepButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = AppColorTokens.of(context);
    return IconButton(
      tooltip: tooltip,
      padding: EdgeInsets.zero,
      style: IconButton.styleFrom(
        backgroundColor: colors.primaryAccent.withValues(
          alpha: OpacityTokens.subtle,
        ),
        foregroundColor: colors.primaryAccent,
        fixedSize: const Size(48, 48),
        shape: const CircleBorder(),
      ),
      onPressed: () {
        context.gameHapticLight();
        onPressed();
      },
      icon: Icon(icon, size: 28, color: colors.primaryAccent),
    );
  }
}

class _CenterHub extends StatelessWidget {
  const _CenterHub({required this.size, required this.onOpen});

  final double size;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = AppColorTokens.of(context);
    final l10n = AppLocalizations.of(context);
    // Avoid Tooltip here — long-press/tap races on the center hub crash
    // RawTooltipState (SingleTickerProvider) in debug on this screen.
    return Semantics(
      button: true,
      label: l10n.oneViewTableMenu,
      child: Material(
        color: colors.surfaceElevated,
        elevation: 2,
        shadowColor: const Color(0x66000000),
        shape: CircleBorder(
          side: BorderSide(
            color: colors.primaryAccent.withValues(
              alpha: OpacityTokens.moderate,
            ),
            width: 1.5,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onOpen,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(
              Icons.tune_rounded,
              color: colors.primaryAccent,
              size: size * 0.44,
            ),
          ),
        ),
      ),
    );
  }
}

class _SeatLayout extends StatelessWidget {
  const _SeatLayout({
    required this.seats,
    required this.layout,
    required this.teamsEnabled,
    required this.config,
    required this.activePlayerId,
    required this.turnStartedAt,
    required this.cardKeys,
    required this.attackHover,
    required this.attackReached,
    required this.onSeatTap,
    required this.onLifeDelta,
  });

  final List<OneViewSeat> seats;
  final OneViewSeatLayout layout;
  final bool teamsEnabled;
  final LobbyConfig config;
  final String? activePlayerId;
  final DateTime? turnStartedAt;
  final List<GlobalKey> cardKeys;
  final int? attackHover;
  final Set<int> attackReached;
  final ValueChanged<int> onSeatTap;
  final void Function(int index, int delta) onLifeDelta;

  @override
  Widget build(BuildContext context) {
    final split =
        layout.fits(seats.length)
            ? layout.split
            : OneViewSeatLayout.defaultFor(seats.length).split;
    return buildOneViewSeatSplit(
      split: split,
      tile:
          (i, upsideDown) => _SeatTile(
            seat: seats[i],
            hub: _hubInsets(split, seats.length, i),
            cardKey: cardKeys[i],
            upsideDown: upsideDown != seats[i].flipped,
            faceDown: upsideDown != seats[i].flipped,
            teamsEnabled: teamsEnabled,
            eliminated: seats[i].eliminationReason(config) != null,
            active: seats[i].isClaimed && seats[i].playerId == activePlayerId,
            turnStartedAt: config.trackTurnDuration ? turnStartedAt : null,
            attackHover: attackHover == i,
            attackReached: attackReached.contains(i),
            onTap: () => onSeatTap(i),
            onLifeDelta: (d) => onLifeDelta(i, d),
          ),
    );
  }
}

class _SeatTile extends StatelessWidget {
  const _SeatTile({
    required this.seat,
    required this.hub,
    required this.cardKey,
    required this.upsideDown,
    required this.faceDown,
    required this.teamsEnabled,
    required this.eliminated,
    required this.active,
    required this.turnStartedAt,
    required this.attackHover,
    required this.attackReached,
    required this.onTap,
    required this.onLifeDelta,
  });

  final OneViewSeat seat;
  final EdgeInsets hub;
  final GlobalKey cardKey;
  final bool upsideDown;
  final bool faceDown;
  final bool teamsEnabled;
  final bool eliminated;
  final bool active;
  final DateTime? turnStartedAt;
  final bool attackHover;
  final bool attackReached;
  final VoidCallback onTap;
  final ValueChanged<int> onLifeDelta;

  @override
  Widget build(BuildContext context) {
    final colors = AppColorTokens.of(context);
    final l10n = AppLocalizations.of(context);

    final hover = attackHover && seat.isClaimed;
    final reached = attackReached && seat.isClaimed;
    final marked = hover || reached;
    final card = Padding(
      padding: const EdgeInsets.all(LayoutTokens.gr0),
      child: Material(
        key: cardKey,
        color:
            seat.isClaimed
                ? Color.alphaBlend(
                  seat.seatColor.withValues(alpha: 0.07),
                  colors.surface,
                )
                : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: RadiusTokens.radiusBento,
          side: BorderSide(
            color:
                hover
                    ? colors.primaryAccent
                    : reached
                    ? colors.primaryAccent.withValues(alpha: 0.7)
                    : active
                    ? colors.primaryAccent
                    : colors.borderSubtle,
            width:
                hover
                    ? 3
                    : reached
                    ? 2
                    : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Stack(
              fit: StackFit.expand,
              children: [
                if (seat.isClaimed) OneViewSeatArtwork(seat: seat),
                if (marked)
                  IgnorePointer(
                    child: ColoredBox(
                      color: colors.primaryAccent.withValues(
                        alpha:
                            hover
                                ? OpacityTokens.subtle
                                : OpacityTokens.subtle * 0.45,
                      ),
                    ),
                  ),
                if (seat.isEmpty)
                  InkWell(
                    onTap: onTap,
                    child: _EmptySeat(
                      label: l10n.oneViewEmptySeat,
                      maxWidth: constraints.maxWidth,
                      maxHeight: constraints.maxHeight,
                    ),
                  )
                else
                  Opacity(
                    opacity: eliminated ? 0.62 : 1,
                    child: _ClaimedSeat(
                      seat: seat,
                      hub: hub,
                      teamsEnabled: teamsEnabled,
                      eliminated: eliminated,
                      active: active,
                      turnStartedAt: turnStartedAt,
                      maxWidth: constraints.maxWidth,
                      maxHeight: constraints.maxHeight,
                      onLifeDelta: onLifeDelta,
                      onOpenTools: onTap,
                      faceDown: faceDown,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
    final facing = upsideDown ? RotatedBox(quarterTurns: 2, child: card) : card;
    // Scale is paint-only. Hit testing stays on the card's real rect, so a
    // lifted card does not steal the next player's + or −.
    return TweenAnimationBuilder<double>(
      tween: Tween(
        end: hover && !MediaQuery.disableAnimationsOf(context) ? 1.04 : 1,
      ),
      duration:
          MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : MotionTokens.standard,
      curve: Curves.easeOutCubic,
      builder: (context, scale, child) {
        return Transform.scale(
          key: ValueKey('one-view-attack-scale-${seat.index}'),
          scale: scale,
          alignment: Alignment.center,
          transformHitTests: false,
          child: child,
        );
      },
      child: facing,
    );
  }
}

/// Commander or card art, with a light veil so the name, life total,
/// and − / + edges stay readable without hiding the picture.
/// Quiet sit prompt: a small brand badge and a two-line label, centered.
class _EmptySeat extends StatelessWidget {
  const _EmptySeat({
    required this.label,
    required this.maxWidth,
    required this.maxHeight,
  });

  final String label;
  final double maxWidth;
  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    final colors = AppColorTokens.of(context);
    final compact = maxWidth < 150 || maxHeight < 150;
    final badge = compact ? 36.0 : 48.0;
    final title = label;
    final titleStyle = GoogleFonts.lato(
      color: colors.textSecondary,
      fontSize: compact ? 14 : 16,
      fontWeight: FontWeight.w600,
      height: 1.2,
    );
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: LayoutTokens.gr2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.primaryAccent.withValues(
                  alpha: OpacityTokens.faint,
                ),
                shape: BoxShape.circle,
              ),
              child: SizedBox(
                width: badge,
                height: badge,
                child: Icon(
                  Icons.person_add_alt_1_rounded,
                  color: colors.primaryAccent,
                  size: badge * 0.46,
                ),
              ),
            ),
            SizedBox(height: compact ? LayoutTokens.gr0 : LayoutTokens.gr2),
            Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: titleStyle,
            ),
          ],
        ),
      ),
    );
  }
}

/// Competes with the life pan in Flutter's gesture arena. Once the hold
/// wins, neither the pan nor the seat menu can consume the same pointer.
class _AttackHold extends ConsumerWidget {
  const _AttackHold({required this.index, required this.child});
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(
      oneViewProvider.select((s) => s.config.attackSwipeEnabled),
    );
    if (!enabled) return child;
    return RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: {
        LongPressGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
              () => LongPressGestureRecognizer(
                duration: const Duration(milliseconds: 300),
              ),
              (gesture) {
                gesture.onLongPressStart = (details) {
                  context
                      .findAncestorStateOfType<_OneViewTableScreenState>()
                      ?._armAttack(index, details.globalPosition);
                };
              },
            ),
      },
      child: child,
    );
  }
}

class _AttackArrowPainter extends CustomPainter {
  const _AttackArrowPainter(this.start, this.tip, this.color);
  final Offset start;
  final Offset tip;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final delta = tip - start;
    final length = delta.distance;
    canvas.save();
    canvas.translate(start.dx, start.dy);
    canvas.rotate(delta.direction);
    final paint =
        Paint()
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
    final path =
        Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 18));
    if (length > 30) {
      final head = math.min(19.0, length / 3);
      path
        ..moveTo(18, 0)
        ..lineTo(length, 0)
        ..moveTo(length - head, -head * 0.7)
        ..lineTo(length, 0)
        ..lineTo(length - head, head * 0.7);
    }
    paint.style = PaintingStyle.stroke;
    canvas.drawPath(
      path,
      paint
        ..color = Colors.white
        ..strokeWidth = 9,
    );
    canvas.drawPath(
      path,
      paint
        ..color = color
        ..strokeWidth = 5,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_AttackArrowPainter old) =>
      old.start != start || old.tip != tip || old.color != color;
}

/// Name, life total, and steppers. The card stays still; only the number moves.
class _ClaimedSeat extends StatefulWidget {
  const _ClaimedSeat({
    required this.seat,
    required this.hub,
    required this.teamsEnabled,
    required this.eliminated,
    required this.active,
    required this.turnStartedAt,
    required this.maxWidth,
    required this.maxHeight,
    required this.onLifeDelta,
    required this.onOpenTools,
    required this.faceDown,
  });

  final OneViewSeat seat;
  final EdgeInsets hub;
  final bool teamsEnabled;
  final bool eliminated;
  final bool active;
  final DateTime? turnStartedAt;
  final double maxWidth;
  final double maxHeight;
  final ValueChanged<int> onLifeDelta;
  final VoidCallback onOpenTools;
  final bool faceDown;

  @override
  State<_ClaimedSeat> createState() => _ClaimedSeatState();
}

class _ClaimedSeatState extends State<_ClaimedSeat>
    with TickerProviderStateMixin {
  static const _bumpPeak = 1.06;
  late final AnimationController _deltaAnim;
  late final Animation<double> _deltaFade;
  late final AnimationController _bump;
  late final Animation<double> _bumpScale;

  int? _lastDelta;
  Timer? _holdTimer;
  var _holding = false;

  @override
  void initState() {
    super.initState();
    _deltaAnim = AnimationController(
      vsync: this,
      duration: MotionTokens.lifeDelta,
      animationBehavior: AnimationBehavior.preserve,
    )..addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        setState(() => _lastDelta = null);
      }
    });
    const holdThenMove = Interval(0.5, 1.0, curve: Curves.easeOut);
    _deltaFade = _deltaAnim
        .drive(CurveTween(curve: holdThenMove))
        .drive(Tween<double>(begin: 1, end: 0));
    _bump = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    );
    _bumpScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(
          begin: 1.0,
          end: _bumpPeak,
        ).chain(CurveTween(curve: Curves.easeOut)),
        weight: 40,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: _bumpPeak,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.easeIn)),
        weight: 60,
      ),
    ]).animate(_bump);
  }

  @override
  void didUpdateWidget(covariant _ClaimedSeat oldWidget) {
    super.didUpdateWidget(oldWidget);
    final delta = widget.seat.life - oldWidget.seat.life;
    if (delta != 0) {
      _noteDelta(delta);
      _playBump();
    }
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _deltaAnim.dispose();
    _bump.dispose();
    super.dispose();
  }

  void _noteDelta(int delta) {
    final coalesce =
        _lastDelta != null &&
        (_holding ||
            (_deltaAnim.status != AnimationStatus.dismissed &&
                _deltaAnim.value < 1.0));
    // Already rebuilding from the life change. setState here is illegal.
    _lastDelta = coalesce ? _lastDelta! + delta : delta;
    if (_holding) {
      _deltaAnim.stop();
      _deltaAnim.value = 0;
    } else {
      _deltaAnim.forward(from: 0);
    }
  }

  void _playBump() {
    if (MediaQuery.disableAnimationsOf(context)) return;
    _bump.forward(from: 0);
  }

  void _startHold(int direction) {
    _holding = true;
    _holdTimer?.cancel();
    // Flutter already waited for the long press; count the first step now.
    widget.onLifeDelta(direction * 5);
    context.gameHapticLight();
    _holdTimer = Timer.periodic(MotionTokens.lifeHoldStep, (timer) {
      if (!_holding || !mounted) {
        timer.cancel();
        return;
      }
      widget.onLifeDelta(direction * 5);
      context.gameHapticLight();
    });
  }

  void _stopHold() {
    final wasHolding = _holding;
    _holding = false;
    _holdTimer?.cancel();
    _holdTimer = null;
    if (wasHolding && _lastDelta != null && mounted) {
      _deltaAnim.forward(from: 0);
    }
  }

  Future<void> _showNumberPad() async {
    final result = await showOneViewDialog<int>(
      context: context,
      builder:
          (_) => RotatedBox(
            quarterTurns: widget.faceDown ? 2 : 0,
            child: LifeInputDialog(currentLife: widget.seat.life),
          ),
    );
    if (result == null || !mounted) return;
    final delta = result - widget.seat.life;
    if (delta != 0) widget.onLifeDelta(delta);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColorTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final seat = widget.seat;
    final tall = oneViewSeatIsTall(widget.maxWidth, widget.maxHeight);
    final size = Size(widget.maxWidth, widget.maxHeight);
    final center = oneViewAttackCenter(size, hub: widget.hub);
    final band = tall ? center.top : center.left;
    final inset = oneViewSeatInset(size);
    final x = math.max(inset, widget.hub.left);
    final y = math.max(inset, widget.hub.top);
    final padding = EdgeInsets.symmetric(
      horizontal: tall ? x : 4,
      vertical: tall ? 4 : y,
    );
    final width = math.max(0.0, center.width - padding.horizontal);
    final height = math.max(0.0, center.height - padding.vertical);
    // Equal header and footer slots keep the number still as status changes.
    final slot = math.min(
      seat.commanderIdentity == null ? 48.0 : 56.0,
      height * 0.27,
    );
    final lifeSize = (width * 0.85).clamp(48.0, 120.0);
    final lifeColor =
        seat.life <= 5
            ? colors.error
            : seat.life <= 10
            ? colors.emphasis
            : colors.textPrimary;
    final lifeStyle = GoogleFonts.barlowCondensed(
      color: lifeColor,
      fontSize: lifeSize,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.5,
      height: 0.9,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final decrease = _LifeStepStrip(
      icon: Icons.remove_rounded,
      label: l10n.lifeA11yDecrease,
      vertical: tall,
      extent: band,
      alignment: tall ? Alignment.bottomCenter : Alignment.centerLeft,
      inset: tall ? y : x,
      onTap: () => widget.onLifeDelta(-1),
      onHoldStart: () => _startHold(-1),
      onHoldEnd: _stopHold,
    );
    final increase = _LifeStepStrip(
      icon: Icons.add_rounded,
      label: l10n.lifeA11yIncrease,
      vertical: tall,
      extent: band,
      alignment: tall ? Alignment.topCenter : Alignment.centerRight,
      inset: tall ? y : x,
      onTap: () => widget.onLifeDelta(1),
      onHoldStart: () => _startHold(1),
      onHoldEnd: _stopHold,
    );
    final cluster = _LifeGesture(
      tall: tall,
      onLifeDelta: widget.onLifeDelta,
      onOpenTools: widget.onOpenTools,
      onDoubleTap: _showNumberPad,
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: slot,
              child: _SeatHeading(
                seat: seat,
                showTeam: widget.teamsEnabled && seat.teamIndex > 0,
                width: width,
                height: slot,
                onTap: widget.onOpenTools,
              ),
            ),
            Expanded(
              child: _AttackHold(
                index: seat.index,
                // Reserve the peak of the 1.06x bump inside the life slot.
                child: FractionallySizedBox(
                  widthFactor: 1 / _bumpPeak,
                  heightFactor: 1 / _bumpPeak,
                  child: Center(
                    child: Semantics(
                      label: l10n.lifeA11yLifeTotal('${seat.life}'),
                      child: ScaleTransition(
                        scale: _bumpScale,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('${seat.life}', style: lifeStyle),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: slot,
              child: _SeatStatus(
                seat: seat,
                start: widget.active ? widget.turnStartedAt : null,
                active: widget.active,
                eliminated: widget.eliminated,
                compact: width < 160,
                delta: _lastDelta,
                fade:
                    MediaQuery.disableAnimationsOf(context)
                        ? const AlwaysStoppedAnimation<double>(1)
                        : _deltaFade,
              ),
            ),
          ],
        ),
      ),
    );

    if (tall) {
      return Column(children: [increase, Expanded(child: cluster), decrease]);
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [decrease, Expanded(child: cluster), increase],
    );
  }
}

class _SeatHeading extends StatelessWidget {
  const _SeatHeading({
    required this.seat,
    required this.showTeam,
    required this.width,
    required this.height,
    required this.onTap,
  });

  final OneViewSeat seat;
  final bool showTeam;
  final double width;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColorTokens.of(context);
    final nameSize = (width * 0.13).clamp(12.0, FontTokens.headline);
    final side = math.min(width / 5, 20.0);
    final commander = seat.commanderIdentity;
    final commanderSize = (nameSize - 2).clamp(11.0, 13.0);
    final lines = height >= 40 ? 2 : 1;
    final lineHeight =
        MediaQuery.textScalerOf(context).scale(commanderSize) * 1.1;
    return Semantics(
      button: true,
      label: AppLocalizations.of(context).oneViewPlayerMenu(seat.displayName),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: width,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: side,
                      child: Center(
                        child: Container(
                          width: showTeam ? 12 : 8,
                          height: showTeam ? 12 : 8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color:
                                showTeam
                                    ? teamColor(seat.teamIndex)
                                    : seat.seatColor,
                          ),
                        ),
                      ),
                    ),
                    Flexible(
                      child: Text(
                        seat.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.lato(
                          color: colors.textPrimary,
                          fontSize: nameSize,
                          fontWeight: FontWeight.w600,
                          height: 1.2,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: side,
                      child: Icon(
                        Icons.expand_more_rounded,
                        size: math.min(side, 18.0),
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
                if (commander != null)
                  // Keep adjacent player names level when only one wraps.
                  SizedBox(
                    height: lineHeight.ceilToDouble() * lines,
                    child: Text(
                      commander,
                      maxLines: lines,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.lato(
                        color: colors.textSecondary,
                        fontSize: commanderSize,
                        fontWeight: FontWeight.w500,
                        height: 1.1,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Separate rows keep the delta off the life total and the timer out of
/// the counters. Narrow seats use symbols with localized semantic labels.
class _SeatStatus extends StatelessWidget {
  const _SeatStatus({
    required this.seat,
    required this.start,
    required this.active,
    required this.eliminated,
    required this.compact,
    required this.delta,
    required this.fade,
  });

  final OneViewSeat seat;
  final DateTime? start;
  final bool active;
  final bool eliminated;
  final bool compact;
  final int? delta;
  final Animation<double> fade;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColorTokens.of(context);
    final style = GoogleFonts.lato(
      color: eliminated ? colors.error : colors.emphasis,
      fontSize: compact ? 12 : 14,
      fontWeight: FontWeight.w600,
      height: 1.1,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    Widget counter(IconData icon, int value, String label) {
      if (!compact) return Text(label, style: style);
      return Semantics(
        label: label,
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: style.color),
            const SizedBox(width: 2),
            Text('$value', style: style),
          ],
        ),
      );
    }

    final damage = seat.commanderDamageTotal;
    final change = delta;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (change != null && change != 0)
            FadeTransition(
              opacity: fade,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: (change > 0 ? colors.success : colors.error)
                      .withValues(alpha: 0.12),
                  borderRadius: RadiusTokens.radiusLgIncreased,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 1,
                  ),
                  child: Text(
                    change > 0 ? '+$change' : '$change',
                    style: GoogleFonts.barlowCondensed(
                      color: change > 0 ? colors.success : colors.error,
                      fontSize: compact ? 18 : 22,
                      fontWeight: FontWeight.w700,
                      height: 1,
                    ),
                  ),
                ),
              ),
            ),
          if (eliminated || active)
            _TurnStatus(
              start: start,
              label: eliminated ? l10n.cmdBarEliminated : l10n.gameActiveTurn,
              style: style,
              timerOnly: compact && !eliminated,
            ),
          if (seat.poison > 0 || damage > 0)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (seat.poison > 0)
                  counter(
                    Icons.science_outlined,
                    seat.poison,
                    l10n.oneViewPoisonCount(seat.poison),
                  ),
                if (seat.poison > 0 && damage > 0) const SizedBox(width: 8),
                if (damage > 0)
                  counter(
                    Icons.shield_outlined,
                    damage,
                    l10n.oneViewCommanderDamageCount(damage),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Timer updates only the active player's status label.
class _TurnStatus extends StatelessWidget {
  const _TurnStatus({
    required this.start,
    required this.label,
    required this.style,
    required this.timerOnly,
  });
  final DateTime? start;
  final String label;
  final TextStyle style;
  final bool timerOnly;

  @override
  Widget build(BuildContext context) {
    final started = start;
    if (started == null) return Text(label, style: style);
    return StreamBuilder<int>(
      stream: Stream.periodic(
        const Duration(seconds: 1),
        (_) => DateTime.now().difference(started).inSeconds,
      ),
      initialData: DateTime.now().difference(started).inSeconds,
      builder: (context, snapshot) {
        final seconds = (snapshot.data ?? 0).clamp(0, 1 << 30);
        final time =
            '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
        return Text(
          timerOnly ? time : '$label · $time',
          semanticsLabel: '$label $time',
          style: style,
        );
      },
    );
  }
}

/// Swipe up/down to change life in either orientation. Sideways swipes
/// remain available too. Crossing onto another seat is an attack.
/// A long-press opens seat tools. A double-tap opens the keypad.
class _LifeGesture extends StatefulWidget {
  const _LifeGesture({
    required this.tall,
    required this.onLifeDelta,
    required this.onOpenTools,
    required this.onDoubleTap,
    required this.child,
  });

  final bool tall;
  final ValueChanged<int> onLifeDelta;
  final VoidCallback onOpenTools;
  final VoidCallback onDoubleTap;
  final Widget child;

  @override
  State<_LifeGesture> createState() => _LifeGestureState();
}

class _LifeGestureState extends State<_LifeGesture> {
  static const double _stride = 36;

  double _accum = 0;
  Offset? _lastGlobal;
  var _leftCard = false;
  Offset? _originLocal;
  Offset? _lastLocal;
  Axis? _axis;

  void _start(Offset local) {
    _cancel();
    _originLocal = local;
    _lastLocal = local;
  }

  void _cancel() {
    _accum = 0;
    _lastGlobal = null;
    _leftCard = false;
    _originLocal = null;
    _lastLocal = null;
    _axis = null;
  }

  void _drag(DragUpdateDetails details) {
    _lastGlobal = details.globalPosition;
    if (!_onCard(details.globalPosition)) _leftCard = true;
    final travel =
        details.localPosition - (_originLocal ?? details.localPosition);
    _axis ??=
        travel.dy.abs() >= travel.dx.abs() ? Axis.vertical : Axis.horizontal;
    final delta = details.localPosition - (_lastLocal ?? details.localPosition);
    _lastLocal = details.localPosition;
    _accum += _axis == Axis.vertical ? -delta.dy : delta.dx;
    // An attack slide crosses this card on the way out. Hold the steps until
    // the finger lifts, so life does not tick and then jump back.
    if (_attackSwipeEnabled()) return;
    _applyStride();
  }

  void _applyStride() {
    while (_accum >= _stride) {
      _accum -= _stride;
      widget.onLifeDelta(1);
      context.gameHapticLight();
    }
    while (_accum <= -_stride) {
      _accum += _stride;
      widget.onLifeDelta(-1);
      context.gameHapticLight();
    }
  }

  /// A drag that leaves the card is an attack. The − / + edges only count
  /// when the finger starts on them, so this center swipe changes life only
  /// if it ends on the same card.
  void _end() {
    final accum = _accum;
    final global = _lastGlobal;
    final leftCard = _leftCard;
    _cancel();
    if (!mounted || global == null || !_attackSwipeEnabled()) return;
    // Leaving the card, even if the finger comes back, is an attack slide.
    if (leftCard || !_onCard(global)) return;
    var steps = 0;
    var left = accum;
    while (left >= _stride) {
      left -= _stride;
      steps += 1;
    }
    while (left <= -_stride) {
      left += _stride;
      steps -= 1;
    }
    if (steps == 0) return;
    widget.onLifeDelta(steps);
    context.gameHapticLight();
  }

  bool _attackSwipeEnabled() {
    try {
      return ProviderScope.containerOf(
        context,
        listen: false,
      ).read(oneViewProvider).config.attackSwipeEnabled;
    } on StateError {
      return false;
    }
  }

  bool _onCard(Offset global) {
    RenderBox? box;
    context.visitAncestorElements((ancestor) {
      if (ancestor.widget is Material) {
        final render = ancestor.renderObject;
        if (render is RenderBox && render.hasSize) box = render;
        return false;
      }
      return true;
    });
    final card = box;
    if (card == null || !card.attached) return false;
    final local = card.globalToLocal(global);
    return (Offset.zero & card.size).inflate(LayoutTokens.gr0).contains(local);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      hint: l10n.oneViewSeatTools,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onLongPress: widget.onOpenTools,
        onDoubleTap: widget.onDoubleTap,
        onPanDown: (details) => _start(details.localPosition),
        onPanUpdate: _drag,
        onPanEnd: (_) => _end(),
        onPanCancel: _cancel,
        child: widget.child,
      ),
    );
  }
}

/// Keep the whole touch band active, including the visual safe edge.
/// A tap steps by 1. A hold steps by 5.
class _LifeStepStrip extends StatefulWidget {
  const _LifeStepStrip({
    required this.icon,
    required this.label,
    required this.vertical,
    required this.extent,
    required this.alignment,
    required this.inset,
    required this.onTap,
    required this.onHoldStart,
    required this.onHoldEnd,
  });

  final IconData icon;
  final String label;
  final bool vertical;
  final double extent;
  final Alignment alignment;
  final double inset;
  final VoidCallback onTap;
  final VoidCallback onHoldStart;
  final VoidCallback onHoldEnd;

  @override
  State<_LifeStepStrip> createState() => _LifeStepStripState();
}

class _LifeStepStripState extends State<_LifeStepStrip> {
  var _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColorTokens.of(context);
    return Semantics(
      button: true,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: () {
          context.gameHapticLight();
          widget.onTap();
        },
        onLongPressStart: (_) {
          _setPressed(true);
          widget.onHoldStart();
        },
        onLongPressEnd: (_) {
          _setPressed(false);
          widget.onHoldEnd();
        },
        onLongPressCancel: () {
          _setPressed(false);
          widget.onHoldEnd();
        },
        child: SizedBox(
          width: widget.vertical ? double.infinity : widget.extent,
          height: widget.vertical ? widget.extent : null,
          child: Align(
            alignment: widget.alignment,
            child: Padding(
              padding: EdgeInsets.only(
                left: widget.alignment.x < 0 ? widget.inset : 0,
                right: widget.alignment.x > 0 ? widget.inset : 0,
                top: widget.alignment.y < 0 ? widget.inset : 0,
                bottom: widget.alignment.y > 0 ? widget.inset : 0,
              ),
              child: AnimatedScale(
                scale: _pressed ? 0.90 : 1,
                duration:
                    MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : MotionTokens.fast,
                child: Container(
                  width: LayoutTokens.minTapTarget,
                  height: LayoutTokens.minTapTarget,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color.alphaBlend(
                      colors.primaryAccent.withValues(
                        alpha: _pressed ? 0.23 : 0.10,
                      ),
                      colors.surface,
                    ),
                  ),
                  child: Icon(
                    widget.icon,
                    size: 26,
                    color: colors.primaryAccent,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows the local profile sit code QR (Profile → Show sit code).
Future<void> showOneViewSitCodeSheet(
  BuildContext context,
  WidgetRef ref,
) async {
  final profile = ref.read(profileRepositoryProvider).getProfile();
  final l10n = AppLocalizations.of(context);
  final colors = AppColorTokens.of(context);
  if (profile == null) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.hostCreateProfileFirst)));
    return;
  }
  final payload = OneViewSitCode.build(
    playerId: profile.playerId,
    username: profile.username,
    avatarUrl: profile.profileAvatarImageUrl,
  );
  await showGameBottomSheet<void>(
    context: context,
    builder: (ctx) {
      return GameSheetBody(
        scrollable: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GameSheetHeader(title: l10n.oneViewShowSitCode),
            SizedBox(height: LayoutTokens.gr2),
            Text(
              l10n.oneViewShowSitCodeBody,
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.textSecondary),
            ),
            SizedBox(height: LayoutTokens.gr3),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: RadiusTokens.radiusXl,
              ),
              child: QrImageView(
                data: payload,
                size: oneViewQrSize(ctx),
                backgroundColor: Colors.white,
              ),
            ),
            SizedBox(height: LayoutTokens.gr2),
            Text(
              profile.username,
              style: TextStyle(
                color: colors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    },
  );
}

Future<void> showOneViewPairingSheet(
  BuildContext context,
  WidgetRef ref,
) async {
  final l10n = AppLocalizations.of(context);
  final colors = AppColorTokens.of(context);
  final String payload;
  try {
    payload = await ref.read(oneViewIssuerStoreProvider).pairingPayload();
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.oneViewClaimXpFailed)));
    }
    return;
  }
  if (!context.mounted) return;
  await showGameBottomSheet<void>(
    context: context,
    builder: (ctx) {
      return GameSheetBody(
        scrollable: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GameSheetHeader(title: l10n.oneViewShowPairing),
            SizedBox(height: LayoutTokens.gr2),
            Text(
              l10n.oneViewShowPairingBody,
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.textSecondary),
            ),
            SizedBox(height: LayoutTokens.gr3),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: RadiusTokens.radiusXl,
              ),
              child: QrImageView(
                data: payload,
                size: oneViewQrSize(ctx),
                backgroundColor: Colors.white,
              ),
            ),
            SizedBox(height: LayoutTokens.gr2),
            Text(
              l10n.oneViewXpTrustNote,
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.textSecondary, fontSize: 12),
            ),
          ],
        ),
      );
    },
  );
}
