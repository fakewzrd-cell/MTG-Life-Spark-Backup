import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';
import '../../shared/utils/app_router.dart';
import '../../ui/theme/app_color_tokens.dart';
import '../../ui/tokens/layout_tokens.dart';
import '../../ui/tokens/typography_tokens.dart';

import '../game_lobby/lobby_choices.dart';

/// Own View entry — Host / Join (unchanged Wi‑Fi flows), reached from the lobby hub.
class OwnViewLobbyScreen extends StatelessWidget {
  const OwnViewLobbyScreen({super.key});

  @override
  Widget build(BuildContext context) {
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
              Row(
                children: [
                  IconButton(
                    tooltip:
                        MaterialLocalizations.of(context).backButtonTooltip,
                    onPressed: () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go(AppRoutes.lobby);
                      }
                    },
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  Expanded(
                    child: Text(
                      l10n.ownViewTitle,
                      textAlign: TextAlign.center,
                      style: TypographyTokens.headline(context),
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
              Expanded(
                child: LobbyChoices(
                  first: LobbyChoice(
                    art: LobbyIllustration.host,
                    label: l10n.lobbyHostGame,
                    subtitle: l10n.lobbyHostGameSubtitle,
                    onTap: () => context.push(AppRoutes.lobbyHost),
                  ),
                  second: LobbyChoice(
                    art: LobbyIllustration.join,
                    label: l10n.lobbyJoinGame,
                    subtitle: l10n.lobbyJoinGameSubtitle,
                    onTap: () => context.push(AppRoutes.lobbyJoin),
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
