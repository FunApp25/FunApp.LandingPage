import 'package:auto_route/auto_route.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fun_app_landing_page/application/group_registration/group_registration_form_bloc/group_registration_form_bloc.dart';
import 'package:fun_app_landing_page/application/user_registration/founding_friend_registration_form_bloc/founding_friend_registration_form_bloc.dart';
import 'package:fun_app_landing_page/application/user_registration/here_and_now_registration_form_bloc/here_and_now_registration_form_bloc.dart';
import 'package:fun_app_landing_page/application/venue/venue_lead_form_bloc/venue_lead_form_bloc.dart';
import 'package:fun_app_landing_page/domain/core/failures/app_failure.dart';
import 'package:fun_app_landing_page/domain/user_registration/entities/founding_friend_registration.dart';
import 'package:fun_app_landing_page/domain/user_registration/entities/here_and_now_registration.dart';
import 'package:fun_app_landing_page/domain/user_registration/founding_friend_registration_repository_interface.dart';
import 'package:fun_app_landing_page/domain/user_registration/here_and_now_registration_repository_interface.dart';
import 'package:fun_app_landing_page/domain/venue/entities/venue_lead.dart';
import 'package:fun_app_landing_page/domain/venue/venue_lead_repository_interface.dart';
import 'package:fun_app_landing_page/l10n/app_localizations.dart';
import 'package:fun_app_landing_page/presentation/core/app_widget.dart';
import 'package:fun_app_landing_page/presentation/core/routing/app_router.dart';
import 'package:fun_app_landing_page/presentation/landing/navigation/landing_section_target.dart';
import 'package:fun_app_landing_page/presentation/landing/pages/landing_page.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/founding_friends/founding_friends_section.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/groups/groups_section.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/header/landing_header.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/hero/hero_section.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/membership/membership_section.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/venue/venue_section.dart';

import '../../../fixtures/group_registration/group_registration_test_support.dart';
import '../landing_test_helpers.dart';

/// Header item index, landing target, and rendered section for each item.
const _items = <(int, LandingSectionTarget, Type)>[
  (0, LandingSectionTarget.ourBelief, HeroSection),
  (1, LandingSectionTarget.membership, MembershipSection),
  (2, LandingSectionTarget.foundingFriends, FoundingFriendsSection),
  (3, LandingSectionTarget.venues, VenueSection),
  (4, LandingSectionTarget.groups, GroupsSection),
];

/// Every route that shows the shared header, with a key of its own page.
const _routes = <(String, String)>[
  ('/groups', 'groupRegistrationPage'),
  ('/societies', 'groupRegistrationPage'),
  ('/here-and-now', 'userSignUpPage-hereAndNow'),
  ('/founding-friend', 'userSignUpPage-foundingFriend'),
  ('/venues', 'venuePage'),
  ('/privacy', 'legalDocumentPage-privacy_notice'),
];

void main() {
  for (final (route, pageKey) in _routes) {
    group('header on $route', () {
      testWidgets('every section item opens its landing section', (
        tester,
      ) async {
        for (final (index, target, type) in _items) {
          await _pumpRoute(tester, route);
          expect(find.byKey(Key(pageKey)), findsOneWidget);

          await tester.tap(
            find.byKey(Key('landingHeaderNavigationItem$index')),
          );
          await tester.pumpAndSettle();

          expect(find.byKey(Key(pageKey)), findsNothing, reason: '$target');
          expect(find.byKey(const Key('groupRegistrationPage')), findsNothing);
          expect(find.byType(LandingPage), findsOneWidget);
          expect(_requestedSection(tester), target);
          _expectBelowHeader(tester, type);
          expect(tester.takeException(), isNull);
        }
      });

      testWidgets('For Groups never pushes a registration route', (
        tester,
      ) async {
        await _pumpRoute(tester, route);
        final router = _router(tester);
        final before = router.stack.length;

        await tester.tap(find.byKey(const Key('landingHeaderNavigationItem4')));
        await tester.pumpAndSettle();

        expect(router.stack.length, before + 1);
        expect(router.current.name, LandingRoute.name);
        expect(
          router.stackData.map((r) => r.name).skip(before),
          [LandingRoute.name],
        );
        expect(find.byType(GroupsSection), findsOneWidget);
      });

      testWidgets('Back returns to the page the header was used on', (
        tester,
      ) async {
        await _pumpRoute(tester, route);
        await tester.tap(find.byKey(const Key('landingHeaderNavigationItem4')));
        await tester.pumpAndSettle();

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();

        expect(find.byKey(Key(pageKey)), findsOneWidget);
      });

      testWidgets('mobile menu closes and opens the Groups section', (
        tester,
      ) async {
        setTestSurface(tester, const Size(390, 844));
        await _pumpRoute(tester, route);
        final l10n = lookupAppLocalizations(const Locale('en'));

        await tester.tap(find.byKey(const Key('landingMobileMenuButton')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(l10n.landingHeaderForGroups));
        await tester.pumpAndSettle();

        expect(find.byKey(Key(pageKey)), findsNothing);
        expect(_requestedSection(tester), LandingSectionTarget.groups);
        _expectBelowHeader(tester, GroupsSection);
        expect(
          find.byKey(const Key('landingMobileMenuButton')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('landingMobileMenu')), findsNothing);
      });
    });
  }

  group('landing page after arriving from a form', () {
    testWidgets('repeated and different selections stay on one landing entry', (
      tester,
    ) async {
      await _pumpRoute(tester, '/groups');
      final router = _router(tester);

      await tester.tap(find.byKey(const Key('landingHeaderNavigationItem4')));
      await tester.pumpAndSettle();
      final depth = router.stack.length;
      _expectBelowHeader(tester, GroupsSection);

      await tester.tap(find.byKey(const Key('landingHeaderNavigationItem4')));
      await tester.pumpAndSettle();
      expect(router.stack.length, depth);
      _expectBelowHeader(tester, GroupsSection);

      await tester.tap(find.byKey(const Key('landingHeaderNavigationItem1')));
      await tester.pumpAndSettle();
      expect(router.stack.length, depth);
      _expectBelowHeader(tester, MembershipSection);

      await tester.tap(find.byKey(const Key('landingHeaderNavigationItem4')));
      await tester.pumpAndSettle();
      _expectBelowHeader(tester, GroupsSection);
    });

    testWidgets('the Groups card CTA still opens /groups', (tester) async {
      await _pumpRoute(tester, '/venues');
      await tester.tap(find.byKey(const Key('landingHeaderNavigationItem4')));
      await tester.pumpAndSettle();

      final cta = find.byKey(const Key('groupsCardCta'));
      await tester.ensureVisible(cta);
      await tester.tap(cta);
      await tester.pumpAndSettle();

      expect(_router(tester).current.name, GroupsRoute.name);
      expect(find.byKey(const Key('groupRegistrationPage')), findsOneWidget);
    });

    testWidgets('reduced motion jumps straight to the Groups section', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await _pumpRoute(tester, '/groups');

      await tester.tap(find.byKey(const Key('landingHeaderNavigationItem4')));
      await tester.pumpAndSettle();

      _expectBelowHeader(tester, GroupsSection);
    });
  });

  testWidgets('keyboard activation of For Groups opens the landing section', (
    tester,
  ) async {
    await _pumpRoute(tester, '/groups');
    final item = find.byKey(const Key('landingHeaderNavigationItem4'));

    for (var tabs = 0; tabs < 30 && !_focusIsInside(item); tabs++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    expect(_focusIsInside(item), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('groupRegistrationPage')), findsNothing);
    expect(_requestedSection(tester), LandingSectionTarget.groups);
  });
}

Future<void> _pumpRoute(WidgetTester tester, String route) async {
  await tester.pumpWidget(const SizedBox.shrink());
  tester.binding.platformDispatcher.defaultRouteNameTestValue = route;
  addTearDown(tester.binding.platformDispatcher.clearDefaultRouteNameTestValue);
  await tester.pumpWidget(
    FunAppLandingPageApp(
      createVenueLeadFormBloc: () => VenueLeadFormBloc(_VenueRepository()),
      createHereAndNowRegistrationFormBloc: () =>
          HereAndNowRegistrationFormBloc(_HereAndNowRepository()),
      createFoundingFriendRegistrationFormBloc: () =>
          FoundingFriendRegistrationFormBloc(_FoundingFriendRepository()),
      createGroupRegistrationFormBloc: (type) => GroupRegistrationFormBloc(
        FakeGroupRepository(),
        initialTypeOfGroup: type,
        generateSubmissionId: () => 'submission',
      ),
    ),
  );
  await tester.pumpAndSettle();
}

StackRouter _router(WidgetTester tester) =>
    tester.element(find.byType(LandingHeader)).router;

LandingSectionTarget? _requestedSection(WidgetTester tester) {
  final args = _router(tester).current.args;
  return args is LandingRouteArgs ? args.initialSection : null;
}

bool _focusIsInside(Finder ancestor) {
  final context = FocusManager.instance.primaryFocus?.context;
  return context != null &&
      find
          .ancestor(
            of: find.byElementPredicate((element) => element == context),
            matching: ancestor,
          )
          .evaluate()
          .isNotEmpty;
}

void _expectBelowHeader(WidgetTester tester, Type sectionType) {
  final headerBottom = tester.getBottomLeft(find.byType(LandingHeader)).dy;
  final top = tester.getTopLeft(find.byType(sectionType)).dy;
  expect(top, closeTo(headerBottom, 1));
}

final class _VenueRepository implements VenueLeadRepositoryInterface {
  @override
  Future<Either<AppFailure, Unit>> submitVenueLead(VenueLead lead) async =>
      right(unit);
}

final class _HereAndNowRepository
    implements HereAndNowRegistrationRepositoryInterface {
  @override
  Future<Either<AppFailure, Unit>> submitHereAndNowRegistration(
    HereAndNowRegistration registration,
  ) async => right(unit);
}

final class _FoundingFriendRepository
    implements FoundingFriendRegistrationRepositoryInterface {
  @override
  Future<Either<AppFailure, Unit>> submitFoundingFriendRegistration(
    FoundingFriendRegistration registration,
  ) async => right(unit);
}
