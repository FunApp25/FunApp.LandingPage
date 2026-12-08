import 'package:flutter/material.dart';
import 'package:fun_app_landing_page/presentation/core/extensions/build_context_localizations_extension.dart';
import 'package:fun_app_landing_page/presentation/landing/shared/widgets/landing_promotion_section.dart';
import 'package:fun_app_landing_page/presentation/landing/shared/widgets/landing_promotional_card.dart';

/// "I Run a Club, Group or Society" introduction and registration card.
final class GroupsSection extends StatelessWidget {
  /// Creates the groups section.
  const GroupsSection({this.onCtaPressed, super.key});

  /// Opens the group registration route.
  final VoidCallback? onCtaPressed;

  @override
  Widget build(BuildContext context) => LandingPromotionSection(
    keyPrefix: 'groups',
    variant: LandingPromotionalCardVariant.groups,
    headingLeading: context.l10n.landingGroupsHeadingLeading,
    headingEmphasis: context.l10n.landingGroupsHeadingEmphasis,
    headingTrailing: '',
    introductionParagraphs: [
      context.l10n.landingGroupsIntroductionFirst,
      context.l10n.landingGroupsIntroductionSecond,
    ],
    cardHeading: context.l10n.landingGroupsCardHeading,
    cardSupporting: context.l10n.landingGroupsCardSupporting,
    ctaLabel: context.l10n.landingGroupsCta,
    imageSemanticLabel: context.l10n.landingGroupsImageDescription,
    introductionEmphasis: context.l10n.groupPageIntroEmphasis,
    revealFromLeading: false,
    onCtaPressed: onCtaPressed,
  );
}
