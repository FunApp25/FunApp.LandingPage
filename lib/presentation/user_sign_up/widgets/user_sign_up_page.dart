import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:fun_app_landing_page/presentation/core/extensions/build_context_localizations_extension.dart';
import 'package:fun_app_landing_page/presentation/core/routing/app_router.dart';
import 'package:fun_app_landing_page/presentation/core/theme/app_colors.dart';
import 'package:fun_app_landing_page/presentation/core/theme/app_sizes.dart';
import 'package:fun_app_landing_page/presentation/core/widgets/viewport_footer_scroll_view.dart';
import 'package:fun_app_landing_page/presentation/landing/navigation/landing_section_target.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/footer/landing_footer.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/header/landing_header.dart';
import 'package:fun_app_landing_page/presentation/landing/theme/landing_text_styles.dart';
import 'package:fun_app_landing_page/presentation/user_sign_up/models/user_sign_up.dart';
import 'package:fun_app_landing_page/presentation/user_sign_up/utils/open_user_sign_up_experience.dart';
import 'package:fun_app_landing_page/presentation/user_sign_up/widgets/user_sign_up_form_region.dart';
import 'package:fun_app_landing_page/presentation/user_sign_up/widgets/user_sign_up_success.dart';

/// Shared branded page shell for the two prospective-user forms.
final class UserSignUpPage extends StatelessWidget {
  /// Creates a presentation-only sign-up page.
  const UserSignUpPage({
    required this.experience,
    this.showConfirmedSuccess = false,
    this.contentOverride,
    super.key,
  });

  /// Determines the approved copy and field surface.
  final UserSignUpExperience experience;

  /// Confirmed success from the selected application workflow.
  final bool showConfirmedSuccess;

  /// Optional workflow-specific content rendered inside the branded card.
  final Widget? contentOverride;

  void _openLandingSection(
    BuildContext context,
    LandingSectionTarget target,
  ) {
    unawaited(context.router.push(LandingRoute(initialSection: target)));
  }

  @override
  Widget build(BuildContext context) {
    final showsConfirmedSuccess = showConfirmedSuccess;

    return Scaffold(
      key: Key('userSignUpPage-${experience.name}'),
      backgroundColor: AppColors.lightForeground,
      body: SafeArea(
        child: Column(
          children: [
            LandingHeader(
              onLogoSelected: () => _openLandingSection(
                context,
                LandingSectionTarget.ourBelief,
              ),
              onOurBeliefSelected: () => _openLandingSection(
                context,
                LandingSectionTarget.ourBelief,
              ),
              onMembershipSelected: () => _openLandingSection(
                context,
                LandingSectionTarget.membership,
              ),
              onFoundingFriendsSelected: () => _openLandingSection(
                context,
                LandingSectionTarget.foundingFriends,
              ),
              onVenuesSelected: () => _openLandingSection(
                context,
                LandingSectionTarget.venues,
              ),
              onGroupsSelected: () =>
                  unawaited(context.router.push(GroupsRoute())),
              onContactSelected: () => openUserSignUpExperience(
                context,
                UserSignUpExperience.hereAndNow,
              ),
            ),
            Expanded(
              child: ViewportFooterScrollView(
                scrollKey: Key(
                  'userSignUpScrollView-${experience.name}',
                ),
                content: _UserSignUpMain(
                  experience: experience,
                  showConfirmedSuccess: showsConfirmedSuccess,
                  contentOverride: contentOverride,
                ),
                footer: LandingFooter(
                  onLogoSelected: () => _openLandingSection(
                    context,
                    LandingSectionTarget.ourBelief,
                  ),
                  onOurBeliefSelected: () => _openLandingSection(
                    context,
                    LandingSectionTarget.ourBelief,
                  ),
                  onMembershipSelected: () => _openLandingSection(
                    context,
                    LandingSectionTarget.membership,
                  ),
                  onFoundingFriendsSelected: () => _openLandingSection(
                    context,
                    LandingSectionTarget.foundingFriends,
                  ),
                  onVenuesSelected: () => _openLandingSection(
                    context,
                    LandingSectionTarget.venues,
                  ),
                  onPrivacyNoticeSelected: () =>
                      unawaited(context.router.push(PrivacyNoticeRoute())),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final class _UserSignUpMain extends StatelessWidget {
  const _UserSignUpMain({
    required this.experience,
    required this.showConfirmedSuccess,
    required this.contentOverride,
  });

  final UserSignUpExperience experience;
  final bool showConfirmedSuccess;
  final Widget? contentOverride;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final availableWidth = constraints.hasBoundedWidth
          ? constraints.maxWidth
          : AppSizes.desktopPageWidth;
      final mobile = availableWidth < 600;
      final outerGutter = mobile
          ? AppSizes.mobileLandingPageGutter
          : AppSizes.pageGutterFor(availableWidth);

      return ColoredBox(
        color: AppColors.lightForeground,
        child: Padding(
          key: Key('userSignUpOuterWrapper-${experience.name}'),
          padding: EdgeInsets.only(
            left: outerGutter,
            top: mobile ? 16 : 20,
            right: outerGutter,
            bottom: mobile ? 16 : 40,
          ),
          child: DecoratedBox(
            key: Key('userSignUpCard-${experience.name}'),
            decoration: BoxDecoration(
              color: AppColors.beigeAccent,
              borderRadius: BorderRadius.circular(AppSizes.cardRadius),
            ),
            child:
                contentOverride ??
                (showConfirmedSuccess
                    ? UserSignUpSuccess(
                        experience: experience,
                        mobile: mobile,
                      )
                    : Padding(
                        padding: EdgeInsets.fromLTRB(
                          mobile ? 16 : 40,
                          mobile ? 80 : 128,
                          mobile ? 16 : 40,
                          mobile ? 80 : 128,
                        ),
                        child: Center(
                          child: ConstrainedBox(
                            key: Key('userSignUpContent-${experience.name}'),
                            constraints: const BoxConstraints(maxWidth: 1016),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _UserSignUpIntroduction(
                                  experience: experience,
                                  mobile: mobile,
                                ),
                                SizedBox(height: mobile ? 40 : 64),
                                UserSignUpFormRegion(
                                  experience: experience,
                                ),
                              ],
                            ),
                          ),
                        ),
                      )),
          ),
        ),
      );
    },
  );
}

final class _UserSignUpIntroduction extends StatelessWidget {
  const _UserSignUpIntroduction({
    required this.experience,
    required this.mobile,
  });

  final UserSignUpExperience experience;
  final bool mobile;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final heading = switch (experience) {
      UserSignUpExperience.hereAndNow => l10n.userSignUpHereAndNowIntroduction,
      UserSignUpExperience.foundingFriend =>
        l10n.userSignUpFoundingFriendIntroduction,
    };
    final body = switch (experience) {
      UserSignUpExperience.hereAndNow =>
        l10n.userSignUpHereAndNowIntroductionBody,
      UserSignUpExperience.foundingFriend =>
        l10n.userSignUpFoundingFriendIntroductionBody,
    };
    final emphasis = switch (experience) {
      UserSignUpExperience.hereAndNow =>
        l10n.userSignUpHereAndNowHeadingEmphasis,
      UserSignUpExperience.foundingFriend =>
        l10n.userSignUpFoundingFriendHeadingEmphasis,
    };
    final emphasisStart = heading.indexOf(emphasis);
    final headingStyle = LandingTextStyles.heroHeadline.copyWith(
      fontSize: mobile ? 36 : 60,
      height: mobile ? 46 / 36 : 70 / 60,
      letterSpacing: mobile ? -1.08 : -1.8,
    );
    final emphasisStyle = LandingTextStyles.heroHeadlineEmphasis.copyWith(
      fontSize: mobile ? 36 : 60,
      height: mobile ? 46 / 36 : 70 / 60,
      letterSpacing: mobile ? -1.08 : -1.8,
    );

    return Center(
      child: ConstrainedBox(
        key: Key('userSignUpIntroductionGroup-${experience.name}'),
        constraints: BoxConstraints(
          maxWidth: mobile
              ? double.infinity
              : experience == UserSignUpExperience.foundingFriend
              ? 742
              : 648,
        ),
        child: Column(
          children: [
            Semantics(
              key: Key('userSignUpIntroduction-${experience.name}'),
              header: true,
              headingLevel: 1,
              label: heading,
              excludeSemantics: true,
              child: Text.rich(
                TextSpan(
                  style: headingStyle,
                  children: [
                    if (emphasisStart >= 0) ...[
                      TextSpan(text: heading.substring(0, emphasisStart)),
                      TextSpan(text: emphasis, style: emphasisStyle),
                      TextSpan(
                        text: heading.substring(
                          emphasisStart + emphasis.length,
                        ),
                      ),
                    ] else
                      TextSpan(text: heading),
                  ],
                ),
                key: Key('userSignUpHeading-${experience.name}'),
                textAlign: TextAlign.center,
              ),
            ),
            SizedBox(height: mobile ? 14 : 16),
            Text(
              body,
              key: Key('userSignUpIntroductionBody-${experience.name}'),
              textAlign: TextAlign.center,
              style: LandingTextStyles.heroSupporting.copyWith(
                fontSize: mobile ? 16 : 18,
                height: mobile ? 24 / 16 : 26 / 18,
                letterSpacing: mobile ? 0.32 : 0.36,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
