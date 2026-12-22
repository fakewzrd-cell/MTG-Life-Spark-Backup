import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/one_view/one_view_state.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/utils/app_router.dart';
import '../../ui/theme/app_color_tokens.dart';
import '../../ui/tokens/font_tokens.dart';
import '../../ui/tokens/layout_tokens.dart';
import '../../ui/tokens/opacity_tokens.dart';
import '../../ui/tokens/radius_tokens.dart';
import '../../ui/tokens/typography_tokens.dart';

/// Game lobby hub — One View (shared phone) | Own View (separate phones).
class GameLobbyScreen extends ConsumerWidget {
  const GameLobbyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColorTokens.of(context);
    final l10n = AppLocalizations.of(context);
    // Sit on the nav's top edge so the last spacer is the Join↔nav gap.
    final navClearance =
        LayoutTokens.bottomNavHeight + MediaQuery.paddingOf(context).bottom;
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Spacer(flex: 1),
                    Expanded(
                      flex: 6,
                      child: _BigActionButton(
                        label: l10n.oneViewTitle,
                        subtitle: l10n.oneViewSubtitle,
                        icon: Icons.table_restaurant_rounded,
                        filled: true,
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
                                        onPressed:
                                            () => Navigator.pop(ctx, false),
                                        child: Text(l10n.commonCancel),
                                      ),
                                      FilledButton(
                                        onPressed:
                                            () => Navigator.pop(ctx, true),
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
                    ),
                    const Spacer(flex: 1),
                    Expanded(
                      flex: 6,
                      child: _BigActionButton(
                        label: l10n.ownViewTitle,
                        subtitle: l10n.ownViewSubtitle,
                        icon: Icons.phone_android_rounded,
                        onTap: () => context.push(AppRoutes.lobbyOwnView),
                      ),
                    ),
                    const Spacer(flex: 1),
                  ],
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

class _BigActionButton extends StatelessWidget {
  const _BigActionButton({
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.onTap,
    this.filled = false,
  });

  final String label;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  /// One View is the filled primary. Own View stays a quiet surface.
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final colors = AppColorTokens.of(context);
    final isCompact =
        MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.sizeOf(context).height < 600;
    final titleSize = FontTokens.headline;
    final titleColor = filled ? colors.onAccent : colors.textPrimary;
    final subtitleColor =
        filled ? colors.onAccent.withValues(alpha: 0.82) : colors.textSecondary;
    final iconColor = filled ? colors.onAccent : colors.primaryAccent;
    final badgeColor =
        filled
            ? colors.onAccent.withValues(alpha: OpacityTokens.soft)
            : colors.primaryAccent.withValues(alpha: OpacityTokens.subtle);

    return Material(
      color: filled ? colors.primaryAccent : colors.surface,
      elevation: 0,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: RadiusTokens.radiusXl,
        side: filled ? BorderSide.none : BorderSide(color: colors.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        splashColor: (filled ? colors.onAccent : colors.primaryAccent)
            .withValues(alpha: OpacityTokens.subtle),
        highlightColor: (filled ? colors.onAccent : colors.primaryAccent)
            .withValues(alpha: OpacityTokens.faint),
        child: Padding(
          padding: const EdgeInsets.all(LayoutTokens.gr2),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _LobbyIconBadge(
                    icon: icon,
                    isCompact: isCompact,
                    iconColor: iconColor,
                    badgeColor: badgeColor,
                  ),
                  SizedBox(height: LayoutTokens.gr3),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontSize: titleSize,
                      fontWeight: FontWeight.w600,
                      color: titleColor,
                      height: 1.1,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  SizedBox(height: LayoutTokens.gr1),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: subtitleColor,
                      height: 1.35,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fixed-size circular badge so the Material icon is layout-centered.
class _LobbyIconBadge extends StatelessWidget {
  const _LobbyIconBadge({
    required this.icon,
    required this.isCompact,
    required this.iconColor,
    required this.badgeColor,
  });

  final IconData icon;
  final bool isCompact;
  final Color iconColor;
  final Color badgeColor;

  @override
  Widget build(BuildContext context) {
    final badgeSize = isCompact ? 52.0 : 56.0;
    final iconSize = isCompact ? 26.0 : 30.0;

    return SizedBox(
      width: badgeSize,
      height: badgeSize,
      child: DecoratedBox(
        decoration: BoxDecoration(color: badgeColor, shape: BoxShape.circle),
        child: Center(child: Icon(icon, size: iconSize, color: iconColor)),
      ),
    );
  }
}
