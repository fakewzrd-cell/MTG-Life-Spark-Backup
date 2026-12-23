import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../ui/theme/app_color_tokens.dart';
import '../../../ui/tokens/motion_tokens.dart';

import '../../../core/game/commander_identity_colors.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/utils/game_haptics.dart';
import '../../../ui/tokens/font_tokens.dart';
import '../../../ui/tokens/layout_tokens.dart';
import '../../../ui/tokens/opacity_tokens.dart';
import '../../../ui/tokens/radius_tokens.dart';
import '../../../ui/tokens/spacing_tokens.dart';
import 'game_colors.dart';
import 'game_modal_chrome.dart';

/// The main life counter — occupies the center of the personal view.
///
/// Displays the current life total, flanked by tappable −/+ edge strips.
///
/// Interactions:
///   • Horizontal drag on the triplet → ±1 per 36px (4dp-aligned stride)
///   • Tap left / right edge → −1 / +1
///   • Hold left / right → one ±5 after 500 ms, then ±5 every 500 ms
///   • Double-tap → numeric input dialog
class LifeCounterWidget extends StatefulWidget {
  final int life;
  final Color playerColor;

  /// Optional WUBRG letters for the light surface wash.
  final List<String> commanderColorIdentity;
  final bool isEliminated;
  final void Function(int delta) onLifeChange;
  final VoidCallback? onHaptic;

  const LifeCounterWidget({
    super.key,
    required this.life,
    required this.playerColor,
    this.commanderColorIdentity = const [],
    required this.onLifeChange,
    this.onHaptic,
    this.isEliminated = false,
  });

  @override
  State<LifeCounterWidget> createState() => _LifeCounterWidgetState();
}

class _LifeCounterWidgetState extends State<LifeCounterWidget>
    with TickerProviderStateMixin {
  late AnimationController _deltaAnim;
  late Animation<double> _deltaFade;
  late Animation<Offset> _deltaSlide;
  late AnimationController _pulse;
  late Animation<double> _pulseScale;

  int? _lastDelta;
  Timer? _holdTimer;
  bool _holding = false;
  DateTime? _lastHapticAt;

  /// Stride (px) of horizontal drag before committing ±1 life.
  static const double _kDragStride = 36;

  /// Width of − / + edge strips — [LayoutTokens.thumbTapTarget]+ for big thumbs.
  static const double _kStepStripWidth = 64;

  double _wheelDragAccum = 0;

  @override
  void initState() {
    super.initState();
    _deltaAnim = AnimationController(
      vsync: this,
      duration: MotionTokens.lifeDelta,
    );
    // Stay fully visible for the first half, then fade/float out.
    const holdThenMove = Interval(0.5, 1.0, curve: Curves.easeOut);
    _deltaFade = CurvedAnimation(parent: _deltaAnim, curve: holdThenMove);
    _deltaSlide = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(0, -1.5),
    ).animate(CurvedAnimation(parent: _deltaAnim, curve: holdThenMove));
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    );
    _pulseScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(
          begin: 1.0,
          end: 1.06,
        ).chain(CurveTween(curve: Curves.easeOut)),
        weight: 40,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: 1.06,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.easeIn)),
        weight: 60,
      ),
    ]).animate(_pulse);
  }

  @override
  void didUpdateWidget(LifeCounterWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.isEliminated && oldWidget.life != widget.life) {
      _pulse.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _deltaAnim.dispose();
    _pulse.dispose();
    _holdTimer?.cancel();
    super.dispose();
  }

  void _feedHorizontalDrag(double dx) {
    _wheelDragAccum -= dx;
    while (_wheelDragAccum.abs() >= _kDragStride) {
      _change(_wheelDragAccum > 0 ? 1 : -1);
      _wheelDragAccum += _wheelDragAccum > 0 ? -_kDragStride : _kDragStride;
    }
  }

  // ── Actions ────────────────────────────────────────────────────────────

  void _change(int delta) {
    if (widget.isEliminated) return;
    widget.onLifeChange(delta);
    final coalesce =
        _lastDelta != null &&
        (_holding ||
            (_deltaAnim.status != AnimationStatus.dismissed &&
                _deltaAnim.value < 1.0));
    setState(() => _lastDelta = coalesce ? _lastDelta! + delta : delta);
    if (_holding) {
      // Stay fully visible while the finger is down so the running total
      // can be read before the next step.
      _deltaAnim.stop();
      _deltaAnim.value = 0;
    } else {
      _deltaAnim.forward(from: 0);
    }
    _pulseHaptic();
  }

  void _pulseHaptic() {
    final now = DateTime.now();
    if (_lastHapticAt != null &&
        now.difference(_lastHapticAt!) < const Duration(milliseconds: 45)) {
      return;
    }
    _lastHapticAt = now;
    if (widget.onHaptic != null) {
      widget.onHaptic!();
    } else {
      HapticFeedback.lightImpact();
    }
  }

  void _startHold(int direction) {
    if (widget.isEliminated) return;
    _holding = true;
    // One ±5 after a short hold, then the same step on a slow repeat.
    _holdTimer = Timer(MotionTokens.lifeHoldStep, () {
      if (!_holding || !mounted) return;
      _change(direction * 5);
      _holdTimer = Timer.periodic(MotionTokens.lifeHoldStep, (_) {
        if (!_holding || !mounted) {
          _holdTimer?.cancel();
          return;
        }
        _change(direction * 5);
      });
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
    if (widget.isEliminated) return;
    final result = await showDialog<int>(
      context: context,
      builder: (_) => LifeInputDialog(currentLife: widget.life),
    );
    if (result != null && mounted) {
      final delta = result - widget.life;
      if (delta != 0) _change(delta);
    }
  }

  // ── Colors ─────────────────────────────────────────────────────────────

  Color _lifeColor(AppColorTokens colors) {
    if (widget.isEliminated) return colors.textSecondary;
    if (widget.life <= 5) return colors.error;
    if (widget.life <= 10) return colors.emphasis;
    return colors.textPrimary;
  }

  Color _deltaColor(AppColorTokens colors) =>
      (_lastDelta ?? 0) > 0 ? colors.success : colors.error;

  TextStyle _lifeTextStyle(double size, Color color) =>
      GoogleFonts.barlowCondensed(
        fontSize: size,
        fontWeight: FontWeight.w600,
        color: color,
        letterSpacing: -0.5,
        height: 0.9,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  // ── Build ──────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final colors = context.gameColors;
    final l10n = AppLocalizations.of(context);
    final wash =
        widget.isEliminated
            ? colors.surface
            : Color.alphaBlend(
              CommanderIdentityColors.gameChromeAccent(
                colors,
                widget.commanderColorIdentity,
              ).withValues(alpha: OpacityTokens.soft),
              colors.surface,
            );
    return LayoutBuilder(
      builder: (context, constraints) {
        final wBody = constraints.maxWidth;
        final hBody = constraints.maxHeight;
        final tapEdge = _kStepStripWidth;
        final Widget body;
        if (widget.isEliminated) {
          body = Semantics(
            label: l10n.lifeA11yEliminatedAt('${widget.life}'),
            child: Center(
              child: ExcludeSemantics(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.person_off_rounded,
                      size: (hBody * 0.28).clamp(36.0, 64.0),
                      color: colors.textSecondary,
                    ),
                    SizedBox(height: LayoutTokens.gr1),
                    Text(
                      '${widget.life}',
                      style: _lifeTextStyle(
                        (hBody * 0.28).clamp(28.0, 56.0),
                        colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        } else {
          final baseFontSize =
              (wBody < 200 || hBody < 120)
                  ? FontTokens.displayLife - 12
                  : (wBody < 280 || hBody < 150)
                  ? FontTokens.displayLife
                  : (widget.life.abs() >= 100 ? 72.0 : 80.0);
          final deltaFontSize = (baseFontSize * 0.27).clamp(18.0, 26.0);

          body = Semantics(
            label: l10n.lifeA11yLifeTotal('${widget.life}'),
            value: '${widget.life}',
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                SizedBox(
                  height: hBody,
                  width: double.infinity,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _LifeEdgeStepStrip(
                        width: tapEdge,
                        icon: Icons.remove_rounded,
                        semanticsLabel: l10n.lifeA11yDecrease,
                        onTap: () => _change(-1),
                        onLongPressStart: () => _startHold(-1),
                        onLongPressEnd: _stopHold,
                        onLongPressCancel: _stopHold,
                      ),
                      Expanded(
                        child: GestureDetector(
                          onDoubleTap:
                              widget.isEliminated ? null : _showNumberPad,
                          onHorizontalDragUpdate:
                              (d) => _feedHorizontalDrag(d.delta.dx),
                          onHorizontalDragEnd: (_) => _wheelDragAccum = 0,
                          onHorizontalDragCancel: () => _wheelDragAccum = 0,
                          behavior: HitTestBehavior.translucent,
                          child: Center(
                            child: ScaleTransition(
                              scale: _pulseScale,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.center,
                                child: Text(
                                  '${widget.life}',
                                  maxLines: 1,
                                  textAlign: TextAlign.center,
                                  style: _lifeTextStyle(
                                    baseFontSize,
                                    _lifeColor(colors),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      _LifeEdgeStepStrip(
                        width: tapEdge,
                        icon: Icons.add_rounded,
                        semanticsLabel: l10n.lifeA11yIncrease,
                        onTap: () => _change(1),
                        onLongPressStart: () => _startHold(1),
                        onLongPressEnd: _stopHold,
                        onLongPressCancel: _stopHold,
                      ),
                    ],
                  ),
                ),
                Center(
                  child: IgnorePointer(
                    child:
                        _lastDelta == null
                            ? const SizedBox.shrink()
                            : FadeTransition(
                              opacity: Tween(
                                begin: 1.0,
                                end: 0.0,
                              ).animate(_deltaFade),
                              child: SlideTransition(
                                position: _deltaSlide,
                                child: Transform.translate(
                                  offset: Offset(
                                    0,
                                    -(baseFontSize / 2 + deltaFontSize / 2 + 6),
                                  ),
                                  child: Text(
                                    _lastDelta! > 0
                                        ? '+$_lastDelta'
                                        : '$_lastDelta',
                                    style: _lifeTextStyle(
                                      deltaFontSize,
                                      _deltaColor(colors),
                                    ).copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ),
                            ),
                  ),
                ),
              ],
            ),
          );
        }

        return ClipRRect(
          borderRadius: RadiusTokens.radiusBento,
          child: ColoredBox(color: wash, child: body),
        );
      },
    );
  }
}

/// Flat ± step control — matches custom counter dial step rows (no circle).
class _LifeEdgeStepStrip extends StatefulWidget {
  const _LifeEdgeStepStrip({
    required this.width,
    required this.icon,
    required this.semanticsLabel,
    required this.onTap,
    required this.onLongPressStart,
    required this.onLongPressEnd,
    required this.onLongPressCancel,
  });

  final double width;
  final IconData icon;
  final String semanticsLabel;
  final VoidCallback onTap;
  final VoidCallback onLongPressStart;
  final VoidCallback onLongPressEnd;
  final VoidCallback onLongPressCancel;

  @override
  State<_LifeEdgeStepStrip> createState() => _LifeEdgeStepStripState();
}

class _LifeEdgeStepStripState extends State<_LifeEdgeStepStrip> {
  var _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gameColors;
    return SizedBox(
      width: widget.width,
      child: Semantics(
        button: true,
        label: widget.semanticsLabel,
        child: GestureDetector(
          onTapDown: (_) => _setPressed(true),
          onTapUp: (_) => _setPressed(false),
          onTapCancel: () => _setPressed(false),
          onTap: widget.onTap,
          onLongPressStart: (_) {
            _setPressed(true);
            widget.onLongPressStart();
          },
          onLongPressEnd: (_) {
            _setPressed(false);
            widget.onLongPressEnd();
          },
          onLongPressCancel: () {
            _setPressed(false);
            widget.onLongPressCancel();
          },
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration:
                MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : MotionTokens.fast,
            curve: Curves.easeOut,
            color:
                _pressed
                    ? colors.primaryAccent.withValues(alpha: OpacityTokens.soft)
                    : Colors.transparent,
            child: Center(
              child: Icon(widget.icon, size: 28, color: colors.primaryAccent),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Numeric input dialog ───────────────────────────────────────────────────

class LifeInputDialog extends StatefulWidget {
  final int currentLife;
  const LifeInputDialog({super.key, required this.currentLife});

  @override
  State<LifeInputDialog> createState() => _LifeInputDialogState();
}

class _LifeInputDialogState extends State<LifeInputDialog> {
  String _input = '';

  void _press(String digit) {
    if (_input.length >= 4) return;
    context.gameHapticLight();
    setState(() => _input += digit);
  }

  void _delete() {
    if (_input.isEmpty) return;
    context.gameHapticLight();
    setState(() => _input = _input.substring(0, _input.length - 1));
  }

  void _confirm() {
    final val = int.tryParse(_input);
    if (val != null) context.gameHapticMedium();
    Navigator.pop(context, val);
  }

  Widget _key(String label, {VoidCallback? onTap}) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(LayoutTokens.gr0),
        child: Builder(
          builder: (context) {
            final colors = context.gameColors;
            return ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.backgroundSecondary,
                foregroundColor: colors.textPrimary,
                minimumSize: const Size(0, LayoutTokens.gr6),
                shape: RoundedRectangleBorder(
                  borderRadius: RadiusTokens.radiusXl,
                ),
              ),
              onPressed: onTap ?? () => _press(label),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: LayoutTokens.gr4 - LayoutTokens.gr0 / 2,
                  fontWeight: FontWeight.bold,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gameColors;
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      scrollable: true,
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: RadiusTokens.radiusXl,
        side: BorderSide(color: colors.backgroundSecondary),
      ),
      title: GameDialogTitleRow(
        titleWidget: Text(
          _input.isEmpty ? l10n.lifeSetTotalTitle : _input,
          style: TextStyle(
            color: _input.isEmpty ? colors.textSecondary : colors.textPrimary,
            fontSize: _input.isEmpty ? LayoutTokens.gr3 : LayoutTokens.gr5,
            fontWeight: FontWeight.bold,
          ),
          textAlign: TextAlign.center,
        ),
        onClose: () => Navigator.pop(context),
      ),
      contentPadding: SpacingTokens.horizontalMd.copyWith(top: 0, bottom: 0),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final row in [
            ['1', '2', '3'],
            ['4', '5', '6'],
            ['7', '8', '9'],
            ['⌫', '0', '✓'],
          ])
            Row(
              children:
                  row.map((label) {
                    if (label == '⌫') {
                      return _key(label, onTap: _delete);
                    }
                    if (label == '✓') {
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(LayoutTokens.gr0),
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: colors.primaryAccent,
                              minimumSize: const Size(0, LayoutTokens.gr6),
                              shape: RoundedRectangleBorder(
                                borderRadius: RadiusTokens.radiusXl,
                              ),
                            ),
                            onPressed: _input.isNotEmpty ? _confirm : null,
                            child: Icon(
                              Icons.check,
                              color: colors.onAccent,
                              size: LayoutTokens.gr3,
                            ),
                          ),
                        ),
                      );
                    }
                    return _key(label);
                  }).toList(),
            ),
        ],
      ),
      actions: const [],
    );
  }
}
