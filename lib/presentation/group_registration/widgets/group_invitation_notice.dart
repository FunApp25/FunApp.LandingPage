import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fun_app_landing_page/application/group_registration/group_invitation_cubit/group_invitation_cubit.dart';
import 'package:fun_app_landing_page/presentation/core/extensions/build_context_localizations_extension.dart';
import 'package:fun_app_landing_page/presentation/core/theme/app_colors.dart';
import 'package:fun_app_landing_page/presentation/core/theme/app_text_styles.dart';

/// Compact group invitation status for the Here & Now form.
///
/// An unapproved group name is never available to this widget: a pending name
/// is shown as a generic invitation.
final class GroupInvitationNotice extends StatelessWidget {
  /// Creates the notice; [enabled] is false while a submission is in flight.
  const GroupInvitationNotice({this.enabled = true, super.key});

  /// Whether the member may change the invitation right now.
  final bool enabled;

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<GroupInvitationCubit, GroupInvitationState>(
        builder: (context, state) {
          final l10n = context.l10n;
          final cubit = context.read<GroupInvitationCubit>();

          return switch (state) {
            GroupInvitationAbsent() => const SizedBox.shrink(),
            GroupInvitationResolving() => _Notice(
              message: l10n.groupInvitationChecking,
            ),
            GroupInvitationSelected() => _Notice(
              message: state.displayName.fold(
                () => l10n.groupInvitationGeneric,
                l10n.groupInvitationNamed,
              ),
              actionLabel: l10n.groupInvitationRemove,
              actionSemanticsLabel: l10n.groupInvitationRemoveSemantics,
              onAction: enabled ? cubit.remove : null,
            ),
            GroupInvitationInvalid() => _Notice(
              message: l10n.groupInvitationInvalid,
            ),
            GroupInvitationUnavailable() => _Notice(
              message: l10n.groupInvitationUnavailable,
              actionLabel: l10n.groupInvitationRetry,
              actionSemanticsLabel: l10n.groupInvitationRetry,
              onAction: enabled ? cubit.retry : null,
            ),
            GroupInvitationRemoved() => _Notice(
              message: l10n.groupInvitationRemoved,
            ),
          };
        },
      );
}

final class _Notice extends StatelessWidget {
  const _Notice({
    required this.message,
    this.actionLabel,
    this.actionSemanticsLabel,
    this.onAction,
  });

  final String message;
  final String? actionLabel;
  final String? actionSemanticsLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final style = AppTextStyles.bodyFontStyle(
      fontSize: 16,
      fontWeight: FontWeight.w500,
      height: 24 / 16,
      color: AppColors.warmCharcoal,
    );

    return Semantics(
      key: const Key('groupInvitationNotice'),
      container: true,
      explicitChildNodes: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.lightForeground,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: 4,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      message,
                      key: const Key('groupInvitationNoticeMessage'),
                      style: style,
                    ),
                  ),
                ),
              ),
              if (actionLabel != null)
                Semantics(
                  label: actionSemanticsLabel,
                  button: true,
                  enabled: onAction != null,
                  onTap: onAction,
                  excludeSemantics: true,
                  child: TextButton(
                    key: const Key('groupInvitationNoticeAction'),
                    onPressed: onAction,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.blueMain,
                      minimumSize: const Size(44, 44),
                      textStyle: style,
                    ),
                    child: Text(actionLabel!),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
