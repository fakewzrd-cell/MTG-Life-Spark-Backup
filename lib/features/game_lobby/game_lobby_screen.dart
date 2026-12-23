import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/one_view/one_view_state.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/utils/app_router.dart';
import '../../ui/theme/app_color_tokens.dart';
import '../../ui/tokens/layout_tokens.dart';
import '../../ui/tokens/typography_tokens.dart';

import 'lobby_choices.dart';

/// Game lobby hub — One View (shared phone) | Own View (separate phones).
class GameLobbyScreen extends ConsumerWidget {
  const GameLobbyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColorTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final navClearance = LayoutTokens.shellDockInset(context);
    return Scaffold(
      backgroundColor: colors.backgroundPrimary,
      body: SafeArea(
        top: true,
        bottom: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            LayoutTokens.shellPageInset,
            LayoutTokens.shellPageInset,
            LayoutTokens.shellPageInset,
            navClearance,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _LobbyHeader(title: l10n.lobbyTitle),
              Expanded(
                child: LobbyChoices(
                  first: LobbyChoice(
                    art: LobbyIllustration.table,
                    label: l10n.oneViewTitle,
                    subtitle: l10n.oneViewSubtitle,

                    onTap: () async {
                      final notifier = ref.read(oneViewProvider.notifier);
                      final resumed = await notifier.resumeOrPrepare();
                      if (!context.mounted) return;
                      final status = notifier.lastResume;
                      if (status.kind == OneViewResumeKind.corrupt ||
                          status.kind == OneViewResumeKind.unavailable) {
                        final retry = await showDialog<bool>(
                          context: context,
                          builder:
                              (ctx) => AlertDialog(
                                scrollable: true,
                                title: Text(l10n.oneViewSessionCorrupt),
                                content: Text(
                                  status.message ??
                                      l10n.oneViewSessionSaveFailed,
                                ),
                                actionsOverflowButtonSpacing: 8,
                                actions: [
                                  OutlinedButton(
                                    onPressed: () => Navigator.pop(ctx, false),
                                    child: Text(l10n.commonCancel),
                                  ),
                                  FilledButton(
                                    onPressed: () => Navigator.pop(ctx, true),
                                    child: Text(l10n.oneViewSessionRetry),
                                  ),
                                ],
                              ),
                        );
                        if (retry == true && context.mounted) {
                          await notifier.retryResume();
                        }
                        return;
                      }
                      context.push(
                        resumed
                            ? AppRoutes.oneViewTable
                            : AppRoutes.oneViewSetup,
                      );
                    },
                  ),
                  second: LobbyChoice(
                    art: LobbyIllustration.phones,
                    label: l10n.ownViewTitle,
                    subtitle: l10n.ownViewSubtitle,
                    onTap: () => context.push(AppRoutes.lobbyOwnView),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LobbyHeader extends StatelessWidget {
  const _LobbyHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      textAlign: TextAlign.center,
      style: TypographyTokens.headline(context),
    );
  }
}
