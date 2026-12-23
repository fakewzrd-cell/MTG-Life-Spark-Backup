import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../ui/theme/app_color_tokens.dart';
import '../../ui/tokens/font_tokens.dart';
import '../../ui/tokens/motion_tokens.dart';
import '../../ui/tokens/opacity_tokens.dart';
import '../../ui/tokens/radius_tokens.dart';

enum LobbyIllustration { table, phones, host, join }

class LobbyChoices extends StatelessWidget {
  const LobbyChoices({super.key, required this.first, required this.second});
  final Widget first, second;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final wide = bounds.maxWidth >= 600 && bounds.maxWidth > bounds.maxHeight;
      return SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: bounds.maxHeight),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: wide ? 820 : 440),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child:
                    wide
                        ? IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(child: first),
                              const SizedBox(width: 20),
                              Expanded(child: second),
                            ],
                          ),
                        )
                        : Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [first, const SizedBox(height: 20), second],
                        ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class LobbyChoice extends StatefulWidget {
  const LobbyChoice({
    super.key,
    required this.label,
    required this.subtitle,
    required this.onTap,
    required this.art,
  });

  final String label;
  final String subtitle;
  final VoidCallback onTap;

  final LobbyIllustration art;

  @override
  State<LobbyChoice> createState() => _LobbyChoiceState();
}

class _LobbyChoiceState extends State<LobbyChoice> {
  bool pressed = false;
  @override
  Widget build(BuildContext context) {
    final colors = AppColorTokens.of(context);
    final l = AppLocalizations.of(context);
    final filled =
        widget.art == LobbyIllustration.table ||
        widget.art == LobbyIllustration.host;
    final hub =
        widget.art == LobbyIllustration.table ||
        widget.art == LobbyIllustration.phones;
    final ink = filled ? colors.onAccent : colors.textPrimary;
    final accent = filled ? colors.onAccent : colors.primaryAccent;
    final compact = MediaQuery.sizeOf(context).height < 670;
    final reduce = MediaQuery.disableAnimationsOf(context);
    Widget badge(IconData icon, String label) => DecoratedBox(
      decoration: BoxDecoration(
        color: accent.withValues(
          alpha: filled ? OpacityTokens.soft : OpacityTokens.subtle,
        ),
        borderRadius: RadiusTokens.radiusPill,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: accent),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return AnimatedScale(
      scale: pressed && !reduce ? .975 : 1,
      duration: reduce ? Duration.zero : MotionTokens.fast,
      curve: Curves.easeOut,
      child: Material(
        color: filled ? colors.primaryAccent : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: RadiusTokens.radiusXl,
          side:
              filled ? BorderSide.none : BorderSide(color: colors.borderSubtle),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          onHighlightChanged: (value) => setState(() => pressed = value),
          child: Padding(
            padding: EdgeInsets.symmetric(
              vertical: compact ? 12 : 20,
              horizontal: 12,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ExcludeSemantics(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: CustomPaint(
                      size: Size(compact ? 152 : 200, compact ? 76 : 100),
                      painter:
                          hub
                              ? _LobbyArt(filled, colors)
                              : _ConnectionArt(filled, accent),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  widget.label,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontSize: FontTokens.headline,
                    fontWeight: FontWeight.w600,
                    color: ink,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  widget.subtitle,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color:
                        filled
                            ? ink.withValues(alpha: .86)
                            : colors.textSecondary,
                    height: 1.35,
                  ),
                ),
                if (hub) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children:
                        filled
                            ? [
                              badge(
                                Icons.wifi_off_rounded,
                                l.lobbyBadgeOffline,
                              ),
                              badge(Icons.watch_outlined, l.lobbyBadgeWatch),
                            ]
                            : [
                              badge(Icons.sensors_rounded, l.lobbyBadgeHost),
                              badge(
                                Icons.qr_code_scanner_rounded,
                                l.lobbyBadgeJoin,
                              ),
                            ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LobbyArt extends CustomPainter {
  const _LobbyArt(this.shared, this.colors);
  final bool shared;
  final AppColorTokens colors;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 200);
    final ink = shared ? colors.onAccent : colors.primaryAccent;
    final line =
        Paint()
          ..color = ink
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 2.4;
    final total = TextPainter(
      text: TextSpan(
        text: '40',
        style: TextStyle(color: ink, fontSize: 20, fontWeight: FontWeight.w700),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final origin = Offset(-total.width / 2, -total.height / 2);

    // Clip the orbit behind each transparent device without filling its screen.
    canvas.save();
    void device(RRect frame) {
      canvas.drawRRect(frame, line);
      canvas.clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(canvas.getLocalClipBounds().inflate(2))
          ..addRRect(frame.inflate(2)),
      );
    }

    if (shared) {
      const hub = Offset(100, 50);
      canvas.drawCircle(hub, 8, line);
      for (var i = 0; i < 4; i++) {
        canvas.save();
        canvas.translate(i.isEven ? 66 : 134, i < 2 ? 29 : 71);
        if (i < 2) canvas.rotate(3.141592653589793);
        total.paint(canvas, origin);
        canvas.restore();
      }
      canvas.save();
      canvas.clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(canvas.getLocalClipBounds().inflate(2))
          ..addOval(Rect.fromCircle(center: hub, radius: 8)),
      );
      canvas.drawLine(const Offset(100, 4), const Offset(100, 96), line);
      canvas.drawLine(const Offset(29, 50), const Offset(171, 50), line);
      canvas.restore();
      device(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(29, 4, 142, 92),
          const Radius.circular(16),
        ),
      );
    } else {
      void phone(double x, double y, double angle, double scale) {
        canvas.translate(x, y);
        canvas.rotate(angle);
        canvas.scale(scale);
        total.paint(canvas, origin);
        canvas.drawLine(const Offset(-5, -32), const Offset(5, -32), line);
        canvas.drawLine(const Offset(-6, 32), const Offset(6, 32), line);
        device(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-21, -39, 42, 78),
            const Radius.circular(10),
          ),
        );
        canvas.scale(1 / scale);
        canvas.rotate(-angle);
        canvas.translate(-x, -y);
      }

      phone(39, 54, -.22, 1);
      phone(161, 54, .22, 1);
      phone(100, 45, 0, 1.1);
      for (final x in [70.0, 130.0]) {
        canvas.drawCircle(Offset(x, 52), 2, line..strokeWidth = 1.6);
      }
    }
    total.dispose();
    final orbit = Path()..addOval(const Rect.fromLTWH(5, 19, 190, 64));
    line
      ..color = ink.withValues(alpha: .48)
      ..strokeWidth = 1.4;
    for (final m in orbit.computeMetrics()) {
      for (double d = 0; d < m.length; d += 8) {
        canvas.drawPath(m.extractPath(d, d + 3), line);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LobbyArt old) =>
      old.shared != shared || old.colors != colors;
}

class _ConnectionArt extends CustomPainter {
  const _ConnectionArt(this.host, this.ink);
  final bool host;
  final Color ink;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 200);
    final pen =
        Paint()
          ..color = ink
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..style = PaintingStyle.stroke;
    canvas.translate(100, 50);
    if (host) {
      void person(double x, double y, double scale) {
        canvas.save();
        canvas.translate(x, y);
        canvas.scale(scale);
        canvas.drawCircle(const Offset(0, -10), 10, pen);
        canvas.drawPath(
          Path()
            ..moveTo(-20, 20)
            ..lineTo(-20, 15)
            ..cubicTo(-20, -4, 20, -4, 20, 15)
            ..lineTo(20, 20)
            ..close(),
          pen,
        );
        canvas.restore();
      }

      person(0, 17, 1.15);
      person(-49, 10, .8);
      person(49, 10, .8);
      for (final r in [12.0, 22.0, 32.0]) {
        canvas.drawArc(
          Rect.fromCircle(center: const Offset(0, -14), radius: r),
          -math.pi * .75,
          math.pi / 2,
          false,
          pen,
        );
      }
      canvas.drawCircle(const Offset(0, -15), 1.5, pen);
    } else {
      for (var i = 0; i < 4; i++) {
        canvas.drawPath(
          Path()
            ..moveTo(-42, -24)
            ..lineTo(-42, -33)
            ..quadraticBezierTo(-42, -42, -33, -42)
            ..lineTo(-24, -42),
          pen,
        );
        if (i != 2) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              const Rect.fromLTWH(-28, -28, 22, 22),
              const Radius.circular(4),
            ),
            pen,
          );
          canvas.drawRect(const Rect.fromLTWH(-20, -20, 6, 6), pen);
        }
        canvas.rotate(math.pi / 2);
      }
      canvas.drawPath(
        Path()
          ..moveTo(6, 15)
          ..lineTo(6, 6)
          ..lineTo(16, 6)
          ..moveTo(27, 6)
          ..lineTo(27, 17)
          ..lineTo(16, 17)
          ..lineTo(16, 27)
          ..lineTo(6, 27)
          ..moveTo(26, 27)
          ..lineTo(28, 27),
        pen,
      );
    }
    pen
      ..strokeWidth = 1.7
      ..color = ink.withValues(alpha: .56);
    for (final side in [-1, 1]) {
      canvas.save();
      canvas.scale(side.toDouble(), 1);
      final x = host ? 78.0 : 59.0;
      for (final dy in [-10.0, 0.0, 10.0]) {
        canvas.drawLine(Offset(x, dy), Offset(x + 10, dy * 1.5), pen);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConnectionArt old) => old.host != host || old.ink != ink;
}
