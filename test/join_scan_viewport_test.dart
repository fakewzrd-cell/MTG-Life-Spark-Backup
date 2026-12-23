import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mgt_life_spark/features/lobby/join_scan_screen.dart';
import 'package:mgt_life_spark/shared/theme/app_theme.dart';
import 'package:mgt_life_spark/ui/tokens/layout_tokens.dart';
import 'support/test_l10n.dart';

void main() {
  for (final size in [
    const Size(360, 780),
    const Size(780, 360),
    const Size(320, 568),
  ]) {
    testWidgets('Join QR guide centers above the dock at $size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const camera = ValueKey('preview');
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: testLocalizationDelegates,
          supportedLocales: testSupportedLocales,
          home: const ShellDockScope(
            child: Scaffold(
              extendBody: true,
              bottomNavigationBar: SizedBox(height: 120),
              body: Scaffold(
                appBar: PreferredSize(
                  preferredSize: Size.fromHeight(90),
                  child: SizedBox(height: 90),
                ),
                body: JoinScanViewport(
                  preview: ColoredBox(key: camera, color: Colors.black),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final rect = tester.getRect(find.byKey(camera));
      expect(rect, Rect.fromLTRB(0, 90, size.width, size.height - 120));
      final overlay =
          find
              .descendant(
                of: find.byType(JoinScanViewport),
                matching: find.byType(CustomPaint),
              )
              .first;
      final side =
          size.width == 360
              ? 240.0
              : size.width == 780
              ? 84.0
              : 200.0;
      final square = Rect.fromCenter(
        center: rect.center,
        width: side,
        height: side,
      );
      expect(
        overlay,
        paints
          ..line(p1: square.topLeft - rect.topLeft)
          ..line(p1: square.topLeft - rect.topLeft)
          ..line(p1: square.topRight - rect.topLeft),
      );
      final hint = tester.getRect(find.textContaining('Point the camera'));
      expect(hint.top, greaterThan(square.bottom));
      expect(hint.bottom, lessThanOrEqualTo(rect.bottom));
      expect(tester.takeException(), isNull);
    });
  }
}
