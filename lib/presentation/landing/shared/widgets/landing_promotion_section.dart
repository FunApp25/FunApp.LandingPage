import 'package:flutter/material.dart';
import 'package:fun_app_landing_page/presentation/core/theme/app_colors.dart';
import 'package:fun_app_landing_page/presentation/core/theme/app_sizes.dart';
import 'package:fun_app_landing_page/presentation/landing/shared/widgets/landing_promotional_card.dart';
import 'package:fun_app_landing_page/presentation/landing/shared/widgets/landing_scroll_reveal.dart';
import 'package:fun_app_landing_page/presentation/landing/theme/landing_motion.dart';
import 'package:fun_app_landing_page/presentation/landing/theme/landing_text_styles.dart';

/// Centered introduction and promotional card shared by the Venue and Groups
/// sections.
///
/// [keyPrefix] keeps each section's stable widget keys (`venue…`, `groups…`).
final class LandingPromotionSection extends StatelessWidget {
  /// Creates a promotion section.
  const LandingPromotionSection({
    required this.keyPrefix,
    required this.variant,
    required this.headingLeading,
    required this.headingEmphasis,
    required this.headingTrailing,
    required this.introductionParagraphs,
    required this.cardHeading,
    required this.cardSupporting,
    required this.ctaLabel,
    required this.imageSemanticLabel,
    required this.revealFromLeading,
    this.introductionEmphasis,
    this.onCtaPressed,
    super.key,
  });

  /// Prefix of every stable key in this section.
  final String keyPrefix;

  /// Established promotional-card treatment.
  final LandingPromotionalCardVariant variant;

  /// Regular leading portion of the heading.
  final String headingLeading;

  /// Italic orange emphasis in the heading.
  final String headingEmphasis;

  /// Optional regular trailing portion of the heading.
  final String headingTrailing;

  /// Introduction paragraphs in reading order.
  final List<String> introductionParagraphs;

  /// Heading in the promotional card.
  final String cardHeading;

  /// Supporting copy in the promotional card.
  final String cardSupporting;

  /// Promotional-card CTA label.
  final String ctaLabel;

  /// Concise description of the card photograph.
  final String imageSemanticLabel;

  /// Whether the card's scroll-entry reveal travels from the leading side.
  final bool revealFromLeading;

  /// Phrase rendered bold at its first occurrence in the introduction, if any.
  final String? introductionEmphasis;

  /// Opens the section's destination.
  final VoidCallback? onCtaPressed;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.lightForeground,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final usesMobileFidelity = MediaQuery.sizeOf(context).width < 600;
        final availableWidth = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : AppSizes.desktopPageWidth;
        final pageGutter = usesMobileFidelity
            ? AppSizes.mobileLandingPageGutter
            : AppSizes.pageGutterFor(availableWidth);
        final bottomPadding = usesMobileFidelity
            ? AppSizes.mobileLandingSectionVerticalPadding
            : AppSizes.sectionVerticalPaddingFor(availableWidth);
        final headingSize = usesMobileFidelity
            ? 32.0
            : AppSizes.statementHeadingSizeFor(availableWidth);
        final headingLineHeight = usesMobileFidelity
            ? 42.0
            : headingSize * (60 / 50);
        final contentWidth = (availableWidth - (pageGutter * 2)).clamp(
          0.0,
          AppSizes.maxContentWidth,
        );
        final initialDistance = contentWidth < 780 ? 12.0 : 20.0;
        final direction = revealFromLeading ? -1.0 : 1.0;

        return Padding(
          padding: EdgeInsets.only(
            left: pageGutter,
            right: pageGutter,
            bottom: bottomPadding,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSizes.maxContentWidth,
              ),
              child: Column(
                children: [
                  _Introduction(
                    keyPrefix: keyPrefix,
                    headingLeading: headingLeading,
                    headingEmphasis: headingEmphasis,
                    headingTrailing: headingTrailing,
                    paragraphs: introductionParagraphs,
                    emphasis: introductionEmphasis,
                    headingSize: headingSize,
                    headingLineHeight: headingLineHeight,
                  ),
                  SizedBox(
                    height: switch (availableWidth) {
                      >= 1200 => 80,
                      >= 600 => 64,
                      _ => 40,
                    },
                  ),
                  LandingScrollReveal(
                    key: Key('${keyPrefix}CardReveal'),
                    duration: LandingMotion.revealDuration,
                    transitionBuilder: (context, progress, child) {
                      final easedProgress = LandingMotion.standardCurve
                          .transform(progress);

                      return Transform.translate(
                        key: Key('${keyPrefix}CardRevealTransform'),
                        offset: Offset(
                          direction * initialDistance * (1 - easedProgress),
                          0,
                        ),
                        child: Opacity(
                          key: Key('${keyPrefix}CardRevealOpacity'),
                          opacity: 0.2 + (0.8 * easedProgress),
                          alwaysIncludeSemantics: true,
                          child: child,
                        ),
                      );
                    },
                    child: LandingPromotionalCard(
                      variant: variant,
                      heading: cardHeading,
                      bodyParagraphs: [cardSupporting],
                      ctaLabel: ctaLabel,
                      imageSemanticLabel: imageSemanticLabel,
                      onCtaPressed: onCtaPressed,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

final class _Introduction extends StatelessWidget {
  const _Introduction({
    required this.keyPrefix,
    required this.headingLeading,
    required this.headingEmphasis,
    required this.headingTrailing,
    required this.paragraphs,
    required this.emphasis,
    required this.headingSize,
    required this.headingLineHeight,
  });

  final String keyPrefix;
  final String headingLeading;
  final String headingEmphasis;
  final String headingTrailing;
  final List<String> paragraphs;
  final String? emphasis;
  final double headingSize;
  final double headingLineHeight;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    key: Key('${keyPrefix}IntroductionBounds'),
    constraints: const BoxConstraints(maxWidth: 522),
    child: Column(
      children: [
        Semantics(
          key: Key('${keyPrefix}IntroductionHeadingSemantics'),
          label: '$headingLeading$headingEmphasis$headingTrailing',
          header: true,
          excludeSemantics: true,
          child: Text.rich(
            key: Key('${keyPrefix}IntroductionHeadingText'),
            TextSpan(
              text: headingLeading,
              style: LandingTextStyles.foundingOfferStatement.copyWith(
                fontSize: headingSize,
                height: headingLineHeight / headingSize,
                letterSpacing: headingSize * -0.01,
              ),
              children: [
                TextSpan(
                  text: headingEmphasis,
                  style: LandingTextStyles.foundingOfferStatementEmphasis
                      .copyWith(
                        fontSize: headingSize,
                        height: headingLineHeight / headingSize,
                        letterSpacing: headingSize * -0.01,
                        color: AppColors.warmOrange,
                      ),
                ),
                TextSpan(text: headingTrailing),
              ],
            ),
            textAlign: TextAlign.center,
          ),
        ),
        for (var index = 0; index < paragraphs.length; index++) ...[
          const SizedBox(height: 12),
          Text.rich(
            _paragraphSpan(paragraphs[index]),
            key: Key('${keyPrefix}IntroductionBody$index'),
            textAlign: TextAlign.center,
            style: LandingTextStyles.compactSectionBody,
          ),
        ],
      ],
    ),
  );

  TextSpan _paragraphSpan(String text) {
    final phrase = emphasis;
    final start = phrase == null || phrase.isEmpty ? -1 : text.indexOf(phrase);

    return start < 0
        ? TextSpan(text: text)
        : TextSpan(
            children: [
              TextSpan(text: text.substring(0, start)),
              TextSpan(
                text: phrase,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.warmCharcoal,
                ),
              ),
              TextSpan(text: text.substring(start + phrase!.length)),
            ],
          );
  }
}
