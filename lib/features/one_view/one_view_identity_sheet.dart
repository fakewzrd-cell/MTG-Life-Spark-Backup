import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/one_view/one_view_layout.dart';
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
              actions: [
                TextButton(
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
  late final TextEditingController _primary;
  late final TextEditingController _partner;

  @override
  void initState() {
    super.initState();
    final seat = ref.read(oneViewProvider).seats[widget.seatIndex];
    _primary = TextEditingController(text: seat.commanderName ?? '');
    _partner = TextEditingController(text: seat.partnerCommanderName ?? '');
  }

  @override
  void dispose() {
    _primary.dispose();
    _partner.dispose();
    super.dispose();
  }

  void _save() {
    final seat = ref.read(oneViewProvider).seats[widget.seatIndex];
    final ok = ref
        .read(oneViewProvider.notifier)
        .setCommanderIdentity(
          seatIndex: widget.seatIndex,
          commanderName: _primary.text,
          commanderImageUrl: seat.commanderImageUrl,
          partnerCommanderName: _partner.text,
          partnerCommanderImageUrl: seat.partnerCommanderImageUrl,
          colorIdentity: seat.commanderColorIdentity,
          correction: widget.correction,
        );
    if (!ok && mounted) {
      final l10n = AppLocalizations.of(context);
      final partnerCleared = _partner.text.trim().isEmpty;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            partnerCleared && seat.hasPartner
                ? l10n.oneViewIdentityPartnerLocked
                : l10n.oneViewIdentityLocked,
          ),
        ),
      );
      return;
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final seat = ref.watch(oneViewProvider).seats[widget.seatIndex];
    return GameSheetBody(
      scrollable: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GameSheetHeader(title: l10n.oneViewIdentityTitle, showHandle: false),
          SizedBox(height: LayoutTokens.gr2),
          Text(
            l10n.oneViewIdentityBody,
            style: OneViewChrome.dialogBodyStyle(context),
          ),
          SizedBox(height: LayoutTokens.gr3),
          TextField(
            controller: _primary,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(labelText: l10n.oneViewIdentityPrimary),
          ),
          SizedBox(height: LayoutTokens.gr2),
          TextField(
            controller: _partner,
            decoration: InputDecoration(labelText: l10n.oneViewIdentityPartner),
          ),
          SizedBox(height: LayoutTokens.gr3),
          OneViewMenuAction(
            icon: Icons.image_outlined,
            label: l10n.oneViewIdentityArtPrimary,
            onTap: () async {
              await showOneViewArtPicker(context, ref, widget.seatIndex);
            },
          ),
          OneViewMenuAction(
            icon: Icons.clear_rounded,
            label: l10n.oneViewIdentityClear,
            onTap: () {
              final ok = ref
                  .read(oneViewProvider.notifier)
                  .clearCommanderIdentity(
                    widget.seatIndex,
                    correction: widget.correction,
                  );
              if (!ok) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(l10n.oneViewIdentityPartnerLocked)),
                );
                return;
              }
              Navigator.pop(context);
            },
          ),
          SizedBox(height: LayoutTokens.gr2),
          FilledButton(onPressed: _save, child: Text(l10n.oneViewIdentitySave)),
          if (seat.commanderIdentity != null)
            Padding(
              padding: const EdgeInsets.only(top: LayoutTokens.gr2),
              child: Text(
                seat.commanderIdentity!,
                textAlign: TextAlign.center,
                style: OneViewChrome.dialogBodyStyle(context),
              ),
            ),
        ],
      ),
    );
  }
}
