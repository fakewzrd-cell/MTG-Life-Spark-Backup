import 'package:flutter/material.dart';

import '../../core/game/game_format.dart';
import '../../core/models/deck_style.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/components/ui_button.dart';
import '../../ui/theme/app_color_tokens.dart';
import '../../ui/tokens/font_tokens.dart';
import '../../ui/tokens/layout_tokens.dart';
import '../game/widgets/game_modal_chrome.dart';
import 'deck_style_picker_sheet.dart';
import 'game_format_picker_sheet.dart';

/// Result of the new-deck builder (name + format + style).
typedef NewDeckSheetResult =
    ({String name, GameFormat format, String deckStyleId});

/// Bottom sheet for creating a deck — matches style/format picker chrome.
Future<NewDeckSheetResult?> showNewDeckSheet(BuildContext context) {
  return showGameBottomSheet<NewDeckSheetResult>(
    context: context,
    isScrollControlled: true,
    reserveDock: false,
    builder: (ctx) => const _NewDeckSheet(),
  );
}

class _NewDeckSheet extends StatefulWidget {
  const _NewDeckSheet();

  @override
  State<_NewDeckSheet> createState() => _NewDeckSheetState();
}

class _NewDeckSheetState extends State<_NewDeckSheet> {
  final _nameCtrl = TextEditingController();
  GameFormat _format = GameFormat.commander;
  DeckStyle? _style;
  var _attemptedSubmit = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  bool get _canNext => _nameCtrl.text.trim().isNotEmpty && _style != null;

  String? _styleError(AppLocalizations l10n) {
    if (!_attemptedSubmit || _style != null) return null;
    return l10n.newDeckChooseStyleError;
  }

  void _submit() {
    if (!_canNext) {
      setState(() => _attemptedSubmit = true);
      return;
    }
    final style = _style;
    if (style == null) return;
    Navigator.pop(context, (
      name: _nameCtrl.text.trim(),
      format: _format,
      deckStyleId: style.id,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColorTokens.of(context);
    final l10n = AppLocalizations.of(context);

    // Hug content under Next. [showGameBottomSheet] lifts for the keyboard;
    // cap height and scroll so format/style/name cannot overflow.
    return GameSheetBody(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxH =
              constraints.maxHeight.isFinite
                  ? constraints.maxHeight
                  : MediaQuery.sizeOf(context).height * 0.7;
          return ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxH > 120 ? maxH : 120),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  GameSheetHeader(
                    title: l10n.newDeckTitle,
                    subtitle: l10n.newDeckSubtitle,
                  ),
                  SizedBox(height: LayoutTokens.gr2),
                  Text(
                    l10n.newDeckIntro,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: colors.textSecondary,
                      fontSize: FontTokens.sm,
                      height: 1.45,
                    ),
                  ),
                  SizedBox(height: LayoutTokens.gr3),
                  TextField(
                    controller: _nameCtrl,
                    scrollPadding: const EdgeInsets.only(
                      bottom: LayoutTokens.gr5 + LayoutTokens.gr6,
                    ),
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: l10n.newDeckNameLabel,
                      hintText: l10n.newDeckNameHint,
                      hintStyle: TextStyle(color: colors.textSecondary),
                    ),
                    style: TextStyle(color: colors.textPrimary),
                  ),
                  SizedBox(height: LayoutTokens.gr3),
                  GameFormatPickerField(
                    selected: _format,
                    onPick: () async {
                      final picked = await showGameFormatPickerSheet(
                        context,
                        selected: _format,
                      );
                      if (picked == null || !mounted) return;
                      setState(() => _format = picked);
                    },
                  ),
                  SizedBox(height: LayoutTokens.gr3),
                  DeckStylePickerField(
                    selected: _style,
                    errorText: _styleError(l10n),
                    onPick: () async {
                      final picked = await showDeckStylePickerSheet(
                        context,
                        selected: _style,
                      );
                      if (picked == null || !mounted) return;
                      setState(() {
                        _style = picked;
                        _attemptedSubmit = false;
                      });
                    },
                  ),
                  SizedBox(height: LayoutTokens.gr3),
                  UiButton(
                    label: l10n.newDeckNext,
                    icon: const Icon(Icons.arrow_forward_rounded, size: 22),
                    enabled: _nameCtrl.text.trim().isNotEmpty,
                    onPressed:
                        _nameCtrl.text.trim().isNotEmpty ? _submit : null,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
