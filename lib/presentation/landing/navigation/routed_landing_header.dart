import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/widgets.dart';
import 'package:fun_app_landing_page/presentation/core/routing/app_router.dart';
import 'package:fun_app_landing_page/presentation/landing/navigation/landing_section_target.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/header/landing_header.dart';
import 'package:fun_app_landing_page/presentation/user_sign_up/models/user_sign_up.dart';
import 'package:fun_app_landing_page/presentation/user_sign_up/utils/open_user_sign_up_experience.dart';

/// Shared header for every page other than the landing page.
///
/// Each section item opens the landing page at its [LandingSectionTarget], so
/// a new landing section needs wiring here once rather than on every page.
final class RoutedLandingHeader extends StatelessWidget {
  /// Creates the route-aware landing header.
  const RoutedLandingHeader({super.key});

  @override
  Widget build(BuildContext context) {
    void open(LandingSectionTarget target) {
      unawaited(context.router.push(LandingRoute(initialSection: target)));
    }

    return LandingHeader(
      onLogoSelected: () => open(LandingSectionTarget.ourBelief),
      onOurBeliefSelected: () => open(LandingSectionTarget.ourBelief),
      onMembershipSelected: () => open(LandingSectionTarget.membership),
      onFoundingFriendsSelected: () =>
          open(LandingSectionTarget.foundingFriends),
      onVenuesSelected: () => open(LandingSectionTarget.venues),
      onGroupsSelected: () => open(LandingSectionTarget.groups),
      onContactSelected: () => openUserSignUpExperience(
        context,
        UserSignUpExperience.hereAndNow,
      ),
    );
  }
}
