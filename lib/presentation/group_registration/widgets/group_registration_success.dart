import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fun_app_landing_page/domain/group_registration/entities/group_registration_receipt.dart';
import 'package:fun_app_landing_page/presentation/core/extensions/build_context_localizations_extension.dart';
import 'package:fun_app_landing_page/presentation/core/theme/app_colors.dart';
import 'package:fun_app_landing_page/presentation/core/theme/app_text_styles.dart';
import 'package:fun_app_landing_page/presentation/core/utils/app_assets.dart';
import 'package:fun_app_landing_page/presentation/core/widgets/forms/branded_form_action_button.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/footer/footer_email.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/footer/landing_footer.dart';
import 'package:fun_app_landing_page/presentation/landing/shared/widgets/section_eyebrow.dart';
import 'package:fun_app_landing_page/presentation/landing/theme/landing_text_styles.dart';

/// Thank-you page with the shareable member invitation link.
///
/// A pending synchronization is described honestly and never as confirmed,
/// but the link is offered in both cases: the code is already valid.
final class GroupRegistrationSuccess extends StatefulWidget {
  /// Creates the success presentation for [receipt].
  const GroupRegistrationSuccess({
    required this.receipt,
    required this.mobile,
    required this.onRegisterAnother,
    super.key,
  });

  /// The stored registration, including its invitation link.
  final GroupRegistrationReceipt receipt;

  /// Whether the page uses its mobile composition.
  final bool mobile;

  /// Starts a new registration, forgetting this invitation.
  final VoidCallback onRegisterAnother;

  @override
  State<GroupRegistrationSuccess> createState() =>
      _GroupRegistrationSuccessState();
}

enum _CopyStatus { idle, copied, failed }

final class _GroupRegistrationSuccessState
    extends State<GroupRegistrationSuccess> {
  final _headingFocusNode = FocusNode(debugLabel: 'groupSuccessHeading');
  var _headingHasFocus = false;
  _CopyStatus _copyStatus = _CopyStatus.idle;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _headingFocusNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _headingFocusNode.dispose();
    super.dispose();
  }

  Future<void> _copy() async {
    try {
      await Clipboard.setData(
        ClipboardData(text: widget.receipt.invitationLink.toString()),
      );
      if (mounted) {
        setState(() => _copyStatus = _CopyStatus.copied);
      }
    } on Object {
      if (mounted) {
        setState(() => _copyStatus = _CopyStatus.failed);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final mobile = widget.mobile;
    final isPending =
        widget.receipt.synchronization == GroupSynchronization.pending;
    final heading = isPending
        ? l10n.groupSuccessPendingHeading
        : l10n.groupSuccessHeading;
    final emphasis = isPending
        ? l10n.groupSuccessPendingHeadingEmphasis
        : l10n.groupSuccessHeadingEmphasis;
    final leading = heading.endsWith(emphasis)
        ? heading.substring(0, heading.length - emphasis.length)
        : heading;
    final headingStyle = LandingTextStyles.heroHeadline.copyWith(
      fontSize: mobile ? 36 : 60,
      height: mobile ? 46 / 36 : 70 / 60,
      letterSpacing: mobile ? -1.08 : -1.8,
    );
    final bodyStyle = AppTextStyles.bodyFontStyle(
      fontSize: 18,
      fontWeight: FontWeight.w500,
      height: 26 / 18,
      letterSpacing: 0.36,
      color: AppColors.bodyGray,
    );
    final link = widget.receipt.invitationLink.toString();

    return Padding(
      key: const Key('groupRegistrationSuccess'),
      padding: EdgeInsets.symmetric(
        horizontal: mobile ? 16 : 40,
        vertical: mobile ? 80 : 128,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionEyebrow(
                label: l10n.venueSuccessEyebrow.toUpperCase(),
                glyphAsset: mobile
                    ? AppAssets.venuePageEyebrowMobile
                    : AppAssets.heroEyebrowGlyph,
                foregroundColor: AppColors.blueMain,
                glyphSize: Size(18, mobile ? 16 : 12),
                alignment: MainAxisAlignment.center,
                crossAxisAlignment: mobile
                    ? CrossAxisAlignment.start
                    : CrossAxisAlignment.center,
                spacing: mobile ? 8 : 10,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 14),
              Focus(
                focusNode: _headingFocusNode,
                onFocusChange: (hasFocus) {
                  if (mounted && hasFocus != _headingHasFocus) {
                    setState(() => _headingHasFocus = hasFocus);
                  }
                },
                child: Semantics(
                  key: const Key('groupRegistrationSuccessHeadingSemantics'),
                  container: true,
                  header: true,
                  liveRegion: true,
                  focusable: true,
                  focused: _headingHasFocus,
                  label: heading,
                  excludeSemantics: true,
                  child: Text.rich(
                    TextSpan(
                      text: leading,
                      style: headingStyle,
                      children: [
                        TextSpan(
                          text: emphasis,
                          style: LandingTextStyles.heroHeadlineEmphasis
                              .copyWith(
                                fontSize: headingStyle.fontSize,
                                height: headingStyle.height,
                                letterSpacing: headingStyle.letterSpacing,
                              ),
                        ),
                      ],
                    ),
                    key: const Key('groupRegistrationSuccessHeading'),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              SizedBox(height: mobile ? 14 : 16),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: Text(
                    isPending
                        ? l10n.groupSuccessPendingBody
                        : l10n.groupSuccessBody,
                    key: const Key('groupRegistrationSuccessBody'),
                    textAlign: TextAlign.center,
                    style: bodyStyle,
                  ),
                ),
              ),
              SizedBox(height: mobile ? 24 : 32),
              _InvitationLinkCard(
                link: link,
                mobile: mobile,
                copyStatus: _copyStatus,
                onCopy: _copy,
              ),
              const SizedBox(height: 16),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: Text(
                    l10n.groupSuccessNamePending,
                    key: const Key('groupRegistrationNamePending'),
                    textAlign: TextAlign.center,
                    style: bodyStyle.copyWith(fontSize: 14, height: 22 / 14),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: TextButton(
                  key: const Key('groupRegistrationAnotherButton'),
                  onPressed: widget.onRegisterAnother,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.blueMain,
                    minimumSize: const Size(44, 44),
                    textStyle: bodyStyle.copyWith(
                      fontSize: 14,
                      height: 22 / 14,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                  child: Text(l10n.groupSuccessRegisterAnother),
                ),
              ),
              if (isPending) ...[
                SizedBox(height: mobile ? 16 : 24),
                const Center(
                  child: FooterEmail(
                    email: LandingFooter.contactEmail,
                    semanticKey: Key('groupRegistrationEmailSemantics'),
                    envelopeKey: Key('groupRegistrationEnvelope'),
                    textKey: Key('groupRegistrationEmailText'),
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

final class _InvitationLinkCard extends StatelessWidget {
  const _InvitationLinkCard({
    required this.link,
    required this.mobile,
    required this.copyStatus,
    required this.onCopy,
  });

  final String link;
  final bool mobile;
  final _CopyStatus copyStatus;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final linkPill = DecoratedBox(
      key: const Key('groupInvitationLinkPill'),
      decoration: BoxDecoration(
        color: AppColors.lightForeground,
        borderRadius: BorderRadius.circular(24),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Semantics(
              label: '${l10n.groupInvitationLinkLabel}: $link',
              excludeSemantics: true,
              child: SelectableText(
                link,
                key: const Key('groupInvitationLink'),
                style: AppTextStyles.bodyFontStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  height: 24 / 16,
                  color: AppColors.warmCharcoal,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final copyButton = BrandedFormActionButton(
      buttonKey: const Key('groupInvitationCopyButton'),
      arrowKey: const Key('groupInvitationCopyArrow'),
      label: l10n.groupInvitationCopy,
      // Fixed-width rather than text-measured: a measurement taken before the
      // brand font loads under-sizes the label and overflows after a reload.
      expand: true,
      onPressed: onCopy,
    );

    return Column(
      key: const Key('groupInvitationCard'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.groupInvitationLinkLabel,
          style: AppTextStyles.bodyFontStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            height: 16 / 12,
            color: AppColors.warmCharcoal,
          ),
        ),
        const SizedBox(height: 4),
        if (mobile) ...[
          linkPill,
          const SizedBox(height: 12),
          copyButton,
        ] else
          Row(
            key: const Key('groupInvitationLinkRow'),
            children: [
              Expanded(child: linkPill),
              const SizedBox(width: 16),
              SizedBox(width: 200, child: copyButton),
            ],
          ),
        if (copyStatus != _CopyStatus.idle) ...[
          const SizedBox(height: 12),
          Semantics(
            key: const Key('groupInvitationCopyStatus'),
            container: true,
            liveRegion: true,
            child: Text(
              copyStatus == _CopyStatus.copied
                  ? l10n.groupInvitationCopied
                  : l10n.groupInvitationCopyFailed,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyFontStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                height: 22 / 14,
                color: copyStatus == _CopyStatus.copied
                    ? AppColors.blueMain
                    : AppColors.cherryRed,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
