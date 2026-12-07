import 'package:flutter/material.dart';
import 'package:fun_app_landing_page/presentation/core/theme/app_sizes.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/header/header_logo.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/header/header_navigation_item_data.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/header/header_navigation_row.dart';
import 'package:fun_app_landing_page/presentation/landing/shared/widgets/landing_cta_button.dart';
import 'package:fun_app_landing_page/presentation/landing/shared/widgets/landing_navigation_item.dart';
import 'package:fun_app_landing_page/presentation/landing/theme/landing_text_styles.dart';

/// Wide horizontal composition for the landing header.
final class HorizontalHeader extends StatelessWidget {
  /// Creates the wide landing header composition.
  const HorizontalHeader({
    required this.onLogoSelected,
    required this.navigationItems,
    required this.contactLabel,
    required this.onContactSelected,
    super.key,
  });

  /// Returns to the top of the landing page.
  final VoidCallback onLogoSelected;

  /// Header navigation items in display order.
  final List<HeaderNavigationItemData> navigationItems;

  /// Localized queue-sign-up label.
  final String contactLabel;

  /// Opens the Here & Now queue-sign-up route.
  final VoidCallback? onContactSelected;

  static const _figmaItemSpacing = 16.0;
  static const _figmaCtaGap = 44.0;
  static const _ctaMaxWidth = 200.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      // The Figma spacing keeps every label on one line, so it needs the
      // natural width of the localized items (plus logo, gaps and CTA).
      final labelsWidth = navigationItems.fold<double>(0, (total, item) {
        final painter = TextPainter(
          text: TextSpan(
            text: item.label,
            style: LandingTextStyles.headerNavigation,
          ),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();
        final width =
            painter.width + (2 * LandingNavigationItem.horizontalPadding);
        painter.dispose();
        return total + width;
      });
      final figmaSpacingWidth =
          AppSizes.headerWordmarkWidth +
          labelsWidth +
          (_figmaItemSpacing * (navigationItems.length - 1)) +
          _figmaCtaGap +
          _ctaMaxWidth;
      final usesFigmaSpacing =
          constraints.maxWidth >= 1280 &&
          constraints.maxWidth >= figmaSpacingWidth;

      if (usesFigmaSpacing) {
        return Row(
          key: const Key('landingHeaderHorizontalLayout'),
          children: [
            HeaderLogo(onSelected: onLogoSelected),
            const Spacer(),
            HeaderNavigationRow(
              items: navigationItems,
              itemSpacing: _figmaItemSpacing,
            ),
            const SizedBox(width: _figmaCtaGap),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _ctaMaxWidth),
              child: LandingCtaButton(
                key: const Key('landingHeaderContactCta'),
                label: contactLabel,
                size: LandingCtaSize.compact,
                onPressed: onContactSelected,
              ),
            ),
          ],
        );
      } else {
        return Row(
          key: const Key('landingHeaderHorizontalLayout'),
          children: [
            HeaderLogo(onSelected: onLogoSelected),
            const SizedBox(width: 20),
            Expanded(
              child: HeaderNavigationRow(
                items: navigationItems,
                itemSpacing: 4,
                expandItems: true,
              ),
            ),
            const SizedBox(width: 20),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _ctaMaxWidth),
              child: LandingCtaButton(
                key: const Key('landingHeaderContactCta'),
                label: contactLabel,
                size: LandingCtaSize.compact,
                onPressed: onContactSelected,
              ),
            ),
          ],
        );
      }
    },
  );
}
