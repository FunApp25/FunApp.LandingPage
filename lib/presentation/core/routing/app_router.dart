import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:fun_app_landing_page/presentation/founding_friend_payment/pages/founding_friend_payment_cancelled_page.dart';
import 'package:fun_app_landing_page/presentation/founding_friend_payment/pages/founding_friend_payment_return_page.dart';
import 'package:fun_app_landing_page/presentation/founding_friend_payment/utils/checkout_redirect.dart';
import 'package:fun_app_landing_page/presentation/group_registration/pages/group_registration_page.dart';
import 'package:fun_app_landing_page/presentation/landing/navigation/landing_section_target.dart';
import 'package:fun_app_landing_page/presentation/landing/pages/landing_page.dart';
import 'package:fun_app_landing_page/presentation/legal/legal_routes.dart';
import 'package:fun_app_landing_page/presentation/legal/pages/legal_route_pages.dart';
import 'package:fun_app_landing_page/presentation/privacy/pages/privacy_notice_page.dart';
import 'package:fun_app_landing_page/presentation/user_sign_up/pages/founding_friend_page.dart';
import 'package:fun_app_landing_page/presentation/user_sign_up/pages/here_and_now_page.dart';
import 'package:fun_app_landing_page/presentation/venue/pages/venue_page.dart';

part 'app_router.gr.dart';

/// Generated, typed public-web route configuration.
@AutoRouterConfig(replaceInRouteName: 'Page,Route')
final class AppRouter extends RootStackRouter {
  /// Creates the public web route configuration.
  AppRouter();

  @override
  RouteType get defaultRouteType => const RouteType.material();

  @override
  List<AutoRoute> get routes => [
    AutoRoute(page: LandingRoute.page, path: '/', initial: true),
    AutoRoute(page: HereAndNowRoute.page, path: '/here-and-now'),
    AutoRoute(page: FoundingFriendRoute.page, path: '/founding-friend'),
    AutoRoute(
      page: FoundingFriendPaymentReturnRoute.page,
      path: '/founding-friend/payment',
    ),
    AutoRoute(
      page: FoundingFriendPaymentCancelledRoute.page,
      path: '/founding-friend/payment/cancelled',
    ),
    AutoRoute(page: GroupsRoute.page, path: GroupsPage.routeName),
    AutoRoute(page: SocietiesRoute.page, path: SocietiesPage.routeName),
    AutoRoute(page: VenueRoute.page, path: '/venues'),
    AutoRoute(page: PrivacyNoticeRoute.page, path: LegalRoutes.privacy),
    AutoRoute(page: TermsRoute.page, path: LegalRoutes.terms),
    AutoRoute(
      page: PurchaseTermsRoute.page,
      path: LegalRoutes.purchaseTerms,
    ),
    AutoRoute(page: UserAgreementRoute.page, path: LegalRoutes.userAgreement),
    AutoRoute(
      page: AcceptableUsePolicyRoute.page,
      path: LegalRoutes.acceptableUsePolicy,
    ),
    RedirectRoute(path: LegalRoutes.refunds, redirectTo: '/'),
    RedirectRoute(path: LegalRoutes.cookies, redirectTo: '/'),
    RedirectRoute(path: LegalRoutes.cookieBanner, redirectTo: '/'),
    RedirectRoute(path: '*', redirectTo: '/'),
  ];
}
