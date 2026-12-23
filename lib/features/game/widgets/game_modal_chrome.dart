import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../ui/tokens/font_tokens.dart';
import '../../../ui/tokens/layout_tokens.dart';
import '../../../ui/tokens/motion_tokens.dart';
import '../../../ui/tokens/radius_tokens.dart';
import 'game_colors.dart';
import 'game_ui_tokens.dart';

/// Shared dialog and bottom-sheet chrome for in-game modals.
abstract final class GameModalChrome {
  static double horizontalInset(BuildContext context) =>
      MediaQuery.sizeOf(context).width < 360
          ? LayoutTokens.gr2
          : LayoutTokens.shellPageInset;

  /// Dialog margin that stays outside the notch and the gesture edge.
  ///
  /// [Dialog] already adds [MediaQuery.viewInsets] for the keyboard. This
  /// adds [MediaQuery.viewPadding] so a landscape menu does not slide under
  /// the camera cutout.
  static EdgeInsets dialogInset(
    BuildContext context, {
    double minHorizontal = LayoutTokens.gr4,
    double minVertical = LayoutTokens.gr3,
  }) {
    final safe = MediaQuery.viewPaddingOf(context);
    return EdgeInsets.fromLTRB(
      math.max(minHorizontal, safe.left),
      math.max(minVertical, safe.top),
      math.max(minHorizontal, safe.right),
      math.max(minVertical, safe.bottom),
    );
  }

  /// Matches [DialogThemeData.titleTextStyle]: Lato 24, heavy.
  static TextStyle dialogTitleStyle(BuildContext context) {
    final colors = context.gameColors;
    final base = Theme.of(context).textTheme.headlineMedium;
    return (base ?? const TextStyle(fontSize: 24)).copyWith(
      color: colors.textPrimary,
      fontWeight: FontWeight.w700,
      height: 1.15,
    );
  }

  /// Matches dialog content: Lato 16.
  static TextStyle dialogBodyStyle(BuildContext context) {
    final colors = context.gameColors;
    final base = Theme.of(context).textTheme.bodyLarge;
    return (base ?? const TextStyle(fontSize: FontTokens.body)).copyWith(
      color: colors.textSecondary,
      height: 1.5,
    );
  }

  /// Menu row label. Lato 20, the app's headlineSmall.
  static TextStyle menuLabelStyle(BuildContext context, {Color? color}) {
    final colors = context.gameColors;
    final base = Theme.of(context).textTheme.headlineSmall;
    return (base ?? const TextStyle(fontSize: FontTokens.headline)).copyWith(
      color: color ?? colors.textPrimary,
      fontWeight: FontWeight.w600,
      height: 1.2,
    );
  }

  /// Quiet label above a group of menu rows.
  static TextStyle menuSectionStyle(BuildContext context) {
    final colors = context.gameColors;
    final base = Theme.of(context).textTheme.titleMedium;
    return (base ?? const TextStyle(fontSize: FontTokens.body)).copyWith(
      color: colors.textSecondary,
      fontWeight: FontWeight.w600,
      height: 1.2,
    );
  }

  static TextStyle sheetTitleStyle(BuildContext context) {
    final colors = context.gameColors;
    return TextStyle(
      color: colors.textPrimary,
      fontSize: FontTokens.title,
      fontWeight: FontWeight.w700,
    );
  }

  static EdgeInsets sheetPadding(BuildContext context) {
    final h = horizontalInset(context);
    // Bottom system inset is applied by [GameSheetBody]'s SafeArea — do not
    // add MediaQuery.padding.bottom here or sheets get a double dead band.
    return EdgeInsets.fromLTRB(h, LayoutTokens.gr2, h, LayoutTokens.gr3);
  }
}

/// Rounded X for game [AlertDialog] title rows.
class GameDialogCloseButton extends StatelessWidget {
  const GameDialogCloseButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.gameColors;
    final closeLabel = AppLocalizations.of(context).commonClose;
    return Semantics(
      button: true,
      label: closeLabel,
      child: Material(
        color: colors.backgroundSecondary.withValues(alpha: 0.92),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: IconButton(
          onPressed: onPressed,
          icon: Icon(
            Icons.close_rounded,
            size: 20,
            color: colors.textSecondary.withValues(alpha: 0.9),
          ),
          tooltip: closeLabel,
          padding: EdgeInsets.zero,
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints(
            minWidth: LayoutTokens.minTapTarget,
            minHeight: LayoutTokens.minTapTarget,
          ),
        ),
      ),
    );
  }
}

/// Title row: [title] or [titleWidget] + close button.
class GameDialogTitleRow extends StatelessWidget {
  const GameDialogTitleRow({
    super.key,
    this.title,
    this.titleWidget,
    required this.onClose,
  }) : assert(title != null || titleWidget != null);

  final String? title;
  final Widget? titleWidget;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child:
              titleWidget ??
              Text(title!, style: GameModalChrome.dialogTitleStyle(context)),
        ),
        GameDialogCloseButton(onPressed: onClose),
      ],
    );
  }
}

/// Drag pill used at the top of game bottom sheets.
class GameSheetHandle extends StatelessWidget {
  const GameSheetHandle({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.gameColors;
    return Center(
      child: Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: colors.textSecondary.withValues(alpha: 0.22),
          borderRadius: RadiusTokens.radiusPill,
        ),
      ),
    );
  }
}

/// Standard sheet header: handle, title, optional subtitle.
class GameSheetHeader extends StatelessWidget {
  const GameSheetHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.showHandle = true,
  });

  final String title;
  final String? subtitle;
  final bool showHandle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showHandle) ...[
          const GameSheetHandle(),
          SizedBox(height: LayoutTokens.gr2),
        ],
        Text(title, style: GameModalChrome.sheetTitleStyle(context)),
        if (subtitle != null) ...[
          SizedBox(height: LayoutTokens.gr1),
          Text(subtitle!, style: GameModalChrome.dialogBodyStyle(context)),
        ],
      ],
    );
  }
}

/// Wraps sheet body with standard padding and optional scroll.
///
/// When [scrollable] is true, content **shrink-wraps** to its children and only
/// scrolls if taller than the modal’s max height. A plain
/// [SingleChildScrollView] would expand to the full screen under
/// `isScrollControlled` and leave a dead empty band.
class GameSheetBody extends StatelessWidget {
  const GameSheetBody({
    super.key,
    required this.child,
    this.scrollable = false,
    this.scrollController,
  });

  final Widget child;
  final bool scrollable;
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    final pad = GameModalChrome.sheetPadding(context);
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final size = MediaQuery.sizeOf(context);
    // Portrait bottom sheets sit under the status bar area of the *screen*,
    // but their own top edge is mid-screen — padding.top would double-gap.
    // Landscape / full-height sheets need top inset or titles hit the clock.
    final protectTop = size.width > size.height;
    if (!scrollable) {
      return SafeArea(
        top: protectTop,
        // Keyboard lifts the sheet; keep SafeArea off the bottom so dock
        // padding cannot overflow the remaining height.
        bottom: !keyboardOpen,
        child: Padding(padding: pad, child: child),
      );
    }

    return SafeArea(
      top: protectTop,
      bottom: !keyboardOpen,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxH =
              constraints.maxHeight.isFinite
                  ? constraints.maxHeight
                  : MediaQuery.sizeOf(context).height * 0.9;
          return ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxH),
            child: ListView(
              controller: scrollController,
              shrinkWrap: true,
              padding: pad,
              children: [child],
            ),
          );
        },
      ),
    );
  }
}

/// Game bottom sheets default to content-sized (`isScrollControlled: true`) so
/// short menus do not open at the Material half-screen empty band. Tall bodies
/// should use [GameSheetBody] (`scrollable: true`) or a
/// `ConstrainedBox(maxHeight: …)` + shrink-wrap list — never a fixed
/// `SizedBox(height: screen * …)`.
/// Dock clearance to inject into a root-navigator sheet.
///
/// The sheet overlay is not under [ShellDockScope] / [MainShell], so we read
/// the **caller** context. In-game routes (no shell) return 0.
@visibleForTesting
double shellDockPaddingForSheet(BuildContext callerContext) {
  if (!ShellDockScope.isPresent(callerContext)) return 0;
  return LayoutTokens.shellDockInset(callerContext);
}

/// Bottom [MediaQuery] padding for a game sheet.
///
/// When the keyboard is open it covers the floating shell dock, so injecting
/// dock padding on top of [viewInsets] overflowed New deck (~77px ≈ nav).
@visibleForTesting
double gameSheetPaddingBottom({
  required double viewInsetsBottom,
  required double paddingBottom,
  required double shellDock,
}) {
  if (viewInsetsBottom > 0) {
    // Home indicator sits behind the keyboard; don't keep either inset.
    return 0;
  }
  if (shellDock > 0 && shellDock > paddingBottom) return shellDock;
  return paddingBottom;
}

Future<T?> showGameBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
  bool showDragHandle = false,
  bool reserveDock = false,
  bool enableDrag = true,
  Color? backgroundColor,
}) {
  final sheetColor = backgroundColor ?? context.gameColors.surface;
  final shellDock = reserveDock ? shellDockPaddingForSheet(context) : 0.0;
  return showModalBottomSheet<T>(
    context: context,
    // Root navigator so the floating [MainShell] bottom nav cannot paint over
    // the last rows of Format / Style / New deck (and other) sheets.
    useRootNavigator: true,
    useSafeArea: true,
    backgroundColor: sheetColor,
    isScrollControlled: isScrollControlled,
    showDragHandle: showDragHandle,
    enableDrag: enableDrag,
    sheetAnimationStyle:
        MediaQuery.disableAnimationsOf(context)
            ? AnimationStyle.noAnimation
            : AnimationStyle(
              duration: MotionTokens.sheet,
              reverseDuration: MotionTokens.standard,
              curve: MotionTokens.easeOut,
              reverseCurve: MotionTokens.exit,
            ),
    shape: const RoundedRectangleBorder(
      borderRadius: RadiusTokens.radiusSheetTop,
    ),
    // Wrap so content-sized sheets don't stretch to the full route height
    // under isScrollControlled (that empty band under short menus).
    builder: (ctx) {
      final mq = MediaQuery.of(ctx);
      final keyboard = mq.viewInsets.bottom;
      final bottom = gameSheetPaddingBottom(
        viewInsetsBottom: keyboard,
        paddingBottom: mq.padding.bottom,
        shellDock: shellDock,
      );
      // Always the same parent. Inserting this MediaQuery only after the
      // keyboard opens recreates the sheet and drops the text field's focus.
      final inner = MediaQuery(
        data: mq.copyWith(
          padding: mq.padding.copyWith(bottom: bottom),
          // Chrome lifts the sheet by [keyboard]. Zero insets so child
          // sheets that also pad viewInsets cannot double the gap.
          viewInsets:
              keyboard > 0 ? mq.viewInsets.copyWith(bottom: 0) : mq.viewInsets,
        ),
        child: builder(ctx),
      );
      return Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1,
        child: Padding(
          padding: EdgeInsets.only(bottom: keyboard),
          child: enableDrag ? _SheetPullDownToDismiss(child: inner) : inner,
        ),
      );
    },
  );
}

/// A downward pull closes the sheet. Scrolling a list still wins until that
/// list is back at the top, then a further pull of 32px dismisses it.
class _SheetPullDownToDismiss extends StatefulWidget {
  const _SheetPullDownToDismiss({required this.child});

  final Widget child;

  @override
  State<_SheetPullDownToDismiss> createState() =>
      _SheetPullDownToDismissState();
}

class _SheetPullDownToDismissState extends State<_SheetPullDownToDismiss> {
  static const _closeDistance = LayoutTokens.gr5;

  final Map<int, double> _offsets = {};
  double _pull = 0;
  bool _closing = false;

  bool get _atTop => _offsets.values.every((offset) => offset <= 0.5);

  void _close() {
    if (_closing || !mounted) return;
    _closing = true;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.metrics.axis != Axis.vertical) return false;
        final key = identityHashCode(notification.context);
        _offsets[key] =
            notification.metrics.pixels - notification.metrics.minScrollExtent;
        return false;
      },
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => _pull = 0,
        onPointerUp: (_) => _pull = 0,
        onPointerCancel: (_) => _pull = 0,
        onPointerMove: (event) {
          if (_closing) return;
          if (!_atTop || event.delta.dy <= 0) {
            _pull = 0;
            return;
          }
          _pull += event.delta.dy;
          if (_pull >= _closeDistance) _close();
        },
        child: widget.child,
      ),
    );
  }
}

/// Confirm dialog: title, body, single primary action; dismiss via X.
Future<bool?> showGameConfirmDialog({
  required BuildContext context,
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
  bool barrierDismissible = true,
}) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: barrierDismissible,
    builder: (ctx) {
      final colors = ctx.gameColors;
      return AlertDialog(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: RadiusTokens.radiusXl,
          side: BorderSide(color: colors.backgroundSecondary),
        ),
        title: GameDialogTitleRow(
          title: title,
          onClose: () => Navigator.pop(ctx, false),
        ),
        content: Text(message, style: GameModalChrome.dialogBodyStyle(ctx)),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style:
                destructive
                    ? FilledButton.styleFrom(backgroundColor: colors.error)
                    : FilledButton.styleFrom(
                      backgroundColor: colors.primaryAccent,
                    ),
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  );
}

/// Two-action dialog: X to cancel, [secondaryLabel] + [primaryLabel].
Future<bool?> showGameChoiceDialog({
  required BuildContext context,
  required String title,
  required Widget content,
  required String primaryLabel,
  String? secondaryLabel,
  bool primaryDestructive = false,
  bool barrierDismissible = true,

  /// Result when the title close control is tapped (default: secondary/`false`).
  bool? closeResult = false,
}) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: barrierDismissible,
    builder: (ctx) {
      final colors = ctx.gameColors;
      return AlertDialog(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: RadiusTokens.radiusXl,
          side: BorderSide(color: colors.backgroundSecondary),
        ),
        title: GameDialogTitleRow(
          title: title,
          onClose: () => Navigator.pop(ctx, closeResult),
        ),
        content: content,
        actionsPadding: EdgeInsets.zero,
        actions: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              LayoutTokens.gr3,
              LayoutTokens.gr2,
              LayoutTokens.gr3,
              LayoutTokens.gr3,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  style:
                      primaryDestructive
                          ? GameUiTokens.destructiveFilledButton(colors)
                          : GameUiTokens.sheetPrimaryButton(
                            colors.primaryAccent,
                          ),
                  child: Text(primaryLabel),
                ),
                if (secondaryLabel != null) ...[
                  SizedBox(height: LayoutTokens.gr2),
                  FilledButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, LayoutTokens.minTapTarget),
                      backgroundColor: colors.backgroundSecondary,
                      foregroundColor: colors.textPrimary,
                    ),
                    child: Text(secondaryLabel),
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    },
  );
}

/// Form dialog shell: title + close, [content], single primary submit.
class GameFormDialog extends StatelessWidget {
  const GameFormDialog({
    super.key,
    required this.title,
    required this.content,
    required this.submitLabel,
    required this.onSubmit,
    this.enabled = true,
  });

  final String title;
  final Widget content;
  final String submitLabel;
  final VoidCallback? onSubmit;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = context.gameColors;
    // The whole form scrolls in the space [Dialog] leaves above the keyboard.
    // A fixed content height plus a separate action button overflows that
    // space when the phone is horizontal.
    return Dialog(
      backgroundColor: colors.surface,
      insetPadding: GameModalChrome.dialogInset(context, minVertical: 12),
      shape: RoundedRectangleBorder(
        borderRadius: RadiusTokens.radiusXl,
        side: BorderSide(color: colors.backgroundSecondary),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          LayoutTokens.gr3,
          LayoutTokens.gr2,
          LayoutTokens.gr3,
          LayoutTokens.gr3,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GameDialogTitleRow(
              title: title,
              onClose: () => Navigator.pop(context),
            ),
            const SizedBox(height: LayoutTokens.gr2),
            content,
            const SizedBox(height: LayoutTokens.gr3),
            FilledButton(
              onPressed: enabled ? onSubmit : null,
              style: FilledButton.styleFrom(
                backgroundColor: colors.primaryAccent,
              ),
              child: Text(submitLabel),
            ),
          ],
        ),
      ),
    );
  }
}

/// Centered table menu. Same shell as the table hub: radius 28, Lato title,
/// and a scroll body that hugs its content instead of a bottom sheet.
class GameMenuDialog extends StatelessWidget {
  const GameMenuDialog({
    super.key,
    this.title,
    this.titleWidget,
    required this.child,
    this.maxWidth,
    this.expandBody = false,
    this.headerLeadingInset,
    this.maxHeight,
  }) : assert(title != null || titleWidget != null);

  final String? title;
  final Widget? titleWidget;
  final Widget child;

  /// Caps the dialog. Landscape defaults to 600, portrait to 480.
  final double? maxWidth;

  /// Gives [child] the leftover height so an inner list can scroll.
  final bool expandBody;

  /// Optional alignment override for flows with unindented menu actions.
  final double? headerLeadingInset;
  final double? maxHeight;

  @override
  Widget build(BuildContext context) {
    final colors = context.gameColors;
    final size = MediaQuery.sizeOf(context);
    final landscape = size.width > size.height;
    final inset = GameModalChrome.dialogInset(context);
    final available = math.max(0.0, size.width - inset.horizontal);
    final cap = maxWidth ?? (landscape ? 600.0 : 480.0);
    final boardW = math.min(available, cap);
    final safeH = math.max(0.0, size.height - inset.vertical);
    final maxH = landscape ? safeH : math.min(safeH, size.height * 0.88);
    const bodyPad = EdgeInsets.fromLTRB(24, 16, 24, 24);

    return Dialog(
      backgroundColor: colors.surface,
      insetPadding: inset,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: RadiusTokens.radiusXl,
        side: BorderSide(color: colors.borderSubtle),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = math.min(boardW, constraints.maxWidth);
          final height = math.min(
            maxHeight ?? maxH,
            math.min(maxH, constraints.maxHeight),
          );
          final body =
              expandBody
                  ? Expanded(child: Padding(padding: bodyPad, child: child))
                  : Flexible(
                    fit: FlexFit.loose,
                    child: GameMenuScrollBody(padding: bodyPad, child: child),
                  );
          return SizedBox(
            width: width,
            height: expandBody ? height : null,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: height),
              child: Column(
                mainAxisSize: expandBody ? MainAxisSize.max : MainAxisSize.min,
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      headerLeadingInset ??
                          (landscape ? LayoutTokens.gr5 : LayoutTokens.gr4),
                      landscape ? 12 : 20,
                      LayoutTokens.gr4,
                      0,
                    ),
                    child: GameDialogTitleRow(
                      title: titleWidget == null ? title : null,
                      titleWidget: titleWidget,
                      onClose: () => Navigator.pop(context),
                    ),
                  ),
                  body,
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Keep overflow discoverable even before the first swipe. This lives inside
/// the seat rotation so the hint always points down for the seated player.
class GameMenuScrollBody extends StatefulWidget {
  const GameMenuScrollBody({
    super.key,
    required this.padding,
    required this.child,
  });

  final EdgeInsets padding;
  final Widget child;

  @override
  State<GameMenuScrollBody> createState() => _MenuScrollBodyState();
}

class _MenuScrollBodyState extends State<GameMenuScrollBody> {
  final _controller = ScrollController();
  bool _more = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _updateHint(ScrollMetrics metrics, int depth) {
    if (depth != 0) return false;
    final more = metrics.extentAfter > 1;
    if (more != _more) setState(() => _more = more);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.gameColors;
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => _updateHint(n.metrics, n.depth),
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (n) => _updateHint(n.metrics, n.depth),
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: [
            RawScrollbar(
              controller: _controller,
              thumbVisibility: true,
              thumbColor: colors.textSecondary.withValues(alpha: 0.5),
              thickness: 4,
              crossAxisMargin: 7,
              mainAxisMargin: 18,
              radius: const Radius.circular(4),
              child: SingleChildScrollView(
                controller: _controller,
                padding: widget.padding,
                child: widget.child,
              ),
            ),
            if (_more)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        colors.surface.withValues(alpha: 0),
                        colors.surface,
                        colors.surface,
                      ],
                      stops: const [0, 0.6, 1],
                    ),
                  ),
                  child: Center(
                    child: IconButton(
                      tooltip:
                          MaterialLocalizations.of(context).moreButtonTooltip,
                      icon: const Icon(Icons.keyboard_arrow_down_rounded),
                      color: colors.primaryAccent,
                      onPressed: () {
                        final position = _controller.position;
                        final target = math.min(
                          position.maxScrollExtent,
                          position.pixels + position.viewportDimension * 0.75,
                        );
                        if (MediaQuery.disableAnimationsOf(context)) {
                          _controller.jumpTo(target);
                          return;
                        }
                        _controller.animateTo(
                          target,
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOut,
                        );
                      },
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

/// One row in a [GameMenuDialog]. Icon 24, Lato 20, 56px tall.
class GameMenuAction extends StatelessWidget {
  const GameMenuAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.subtitle,
    this.detail,
    this.color,
    this.enabled = true,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
  final String? detail;
  final Color? color;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.gameColors;
    final landscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;
    final ink = color ?? colors.textPrimary;
    final iconColor = color ?? colors.primaryAccent;
    final muted = !enabled;
    return InkWell(
      onTap: enabled ? onTap : null,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding:
              landscape
                  ? const EdgeInsets.symmetric(
                    horizontal: LayoutTokens.gr2,
                    vertical: LayoutTokens.gr1,
                  )
                  : const EdgeInsets.symmetric(vertical: LayoutTokens.gr2),
          child: Row(
            children: [
              Icon(icon, size: 24, color: muted ? colors.textMuted : iconColor),
              const SizedBox(width: LayoutTokens.gr2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GameModalChrome.menuLabelStyle(
                        context,
                        color: muted ? colors.textMuted : ink,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: LayoutTokens.gr0 / 2),
                      Text(
                        subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GameModalChrome.dialogBodyStyle(context),
                      ),
                    ],
                  ],
                ),
              ),
              if (detail != null) ...[
                const SizedBox(width: LayoutTokens.gr2),
                Flexible(
                  child: Text(
                    detail!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: GameModalChrome.dialogBodyStyle(
                      context,
                    ).copyWith(fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
