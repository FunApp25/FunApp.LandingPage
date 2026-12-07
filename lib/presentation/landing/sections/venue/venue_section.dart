import 'package:flutter/material.dart';
import 'package:fun_app_landing_page/presentation/core/extensions/build_context_localizations_extension.dart';
import 'package:fun_app_landing_page/presentation/landing/shared/widgets/landing_promotion_section.dart';
import 'package:fun_app_landing_page/presentation/landing/shared/widgets/landing_promotional_card.dart';

/// Venue introduction and promotional card from Figma node `2190:1627`.
final class VenueSection extends StatelessWidget {
  /// Creates the venue section.
  const VenueSection({this.onCtaPressed, super.key});

  /// Opens the established venue-interest flow.
  final VoidCallback? onCtaPressed;

  @override
  Widget build(BuildContext context) => LandingPromotionSection(
    keyPrefix: 'venue',
    variant: LandingPromotionalCardVariant.venue,
    headingLeading: context.l10n.landingVenueHeadingLeading,
    headingEmphasis: context.l10n.landingVenueHeadingEmphasis,
    headingTrailing: context.l10n.landingVenueHeadingTrailing,
    introductionParagraphs: [
      context.l10n.landingVenueIntroductionFirst,
      context.l10n.landingVenueIntroductionSecond,
    ],
    cardHeading: context.l10n.landingVenueCardHeading,
    cardSupporting: context.l10n.landingVenueCardSupporting,
    ctaLabel: context.l10n.landingVenueCta,
    imageSemanticLabel: context.l10n.landingVenueImageDescription,
    revealFromLeading: true,
    onCtaPressed: onCtaPressed,
  );
}
