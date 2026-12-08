import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:fun_app_landing_page/presentation/core/routing/app_router.dart';
import 'package:fun_app_landing_page/presentation/core/widgets/viewport_footer_scroll_view.dart';
import 'package:fun_app_landing_page/presentation/landing/navigation/landing_section_target.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/connection/connection_experience_section.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/faq/faq_section.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/footer/landing_footer.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/founding_friends/founding_friends_section.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/founding_member/founding_member_section.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/founding_offer/founding_offer_section.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/groups/groups_section.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/header/landing_header.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/hero/hero_section.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/membership/membership_section.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/problem/problem_statement_section.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/research/research_stats_section.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/venue/venue_section.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/welcome/welcome_statement_section.dart';
import 'package:fun_app_landing_page/presentation/landing/theme/landing_motion.dart';
import 'package:fun_app_landing_page/presentation/user_sign_up/models/user_sign_up.dart';
import 'package:fun_app_landing_page/presentation/user_sign_up/utils/open_user_sign_up_experience.dart';

/// Composes the complete Fun App landing page in Figma order.
@RoutePage()
final class LandingPage extends StatefulWidget {
  /// Creates the landing page.
  const LandingPage({
    this.initialSection,
    super.key,
  });

  /// Section requested by route-aware navigation from another page.
  final LandingSectionTarget? initialSection;

  @override
  State<LandingPage> createState() => _LandingPageState();
}

final class _LandingPageState extends State<LandingPage> {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _heroKey = GlobalKey(debugLabel: 'landingHeroSection');
  final GlobalKey _membershipKey = GlobalKey(
    debugLabel: 'landingMembershipSection',
  );
  final GlobalKey _foundingFriendsKey = GlobalKey(
    debugLabel: 'landingFoundingFriendsSection',
  );
  final GlobalKey _venueKey = GlobalKey(debugLabel: 'landingVenueSection');
  final GlobalKey _groupsKey = GlobalKey(debugLabel: 'landingGroupsSection');
  GlobalKey? _activeNavigationTarget;
  var _navigationRequest = 0;

  @override
  void initState() {
    super.initState();
    final initialSection = widget.initialSection;
    if (initialSection != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _scrollTo(_sectionKeyFor(initialSection));
        }
      });
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollTo(GlobalKey sectionKey, {bool retryAfterLayout = true}) {
    final renderObject = sectionKey.currentContext?.findRenderObject();
    final canScroll =
        _scrollController.hasClients &&
        renderObject != null &&
        renderObject.attached;

    if (canScroll) {
      final viewport = RenderAbstractViewport.of(renderObject);
      final position = _scrollController.position;
      final targetOffset = viewport
          .getOffsetToReveal(renderObject, 0)
          .offset
          .clamp(position.minScrollExtent, position.maxScrollExtent);
      final disableAnimations =
          MediaQuery.maybeOf(context)?.disableAnimations ?? false;
      final distance = (targetOffset - position.pixels).abs();
      final duration = LandingMotion.navigationDurationFor(
        distance: distance,
        viewportDimension: position.viewportDimension,
      );

      if (disableAnimations) {
        _navigationRequest++;
        _activeNavigationTarget = null;
        if (distance > 1 || position.isScrollingNotifier.value) {
          position.jumpTo(targetOffset);
        }
      } else if (_activeNavigationTarget == sectionKey) {
        // The active movement already owns this destination.
      } else if (duration == Duration.zero) {
        if (_activeNavigationTarget != null) {
          _navigationRequest++;
          _activeNavigationTarget = null;
          position.jumpTo(targetOffset);
        }
      } else {
        final request = ++_navigationRequest;
        _activeNavigationTarget = sectionKey;
        unawaited(
          _animateTo(
            position: position,
            targetOffset: targetOffset,
            duration: duration,
            request: request,
          ),
        );
      }
    } else if (retryAfterLayout) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) {
          if (mounted) {
            _scrollTo(sectionKey, retryAfterLayout: false);
          }
        },
      );
    }
  }

  Future<void> _animateTo({
    required ScrollPosition position,
    required double targetOffset,
    required Duration duration,
    required int request,
  }) async {
    await position.animateTo(
      targetOffset,
      duration: duration,
      curve: LandingMotion.navigationCurve,
    );

    if (request == _navigationRequest) {
      _activeNavigationTarget = null;
    }
  }

  void _openVenuePage() {
    unawaited(context.router.push(VenueRoute()));
  }

  void _openGroupsPage() {
    unawaited(context.router.push(GroupsRoute()));
  }

  void _openHereAndNowPage() {
    openUserSignUpExperience(context, UserSignUpExperience.hereAndNow);
  }

  void _openFoundingFriendPage() {
    openUserSignUpExperience(context, UserSignUpExperience.foundingFriend);
  }

  GlobalKey _sectionKeyFor(LandingSectionTarget section) => switch (section) {
    LandingSectionTarget.ourBelief => _heroKey,
    LandingSectionTarget.membership => _membershipKey,
    LandingSectionTarget.foundingFriends => _foundingFriendsKey,
    LandingSectionTarget.venues => _venueKey,
    LandingSectionTarget.groups => _groupsKey,
  };

  void _openPrivacyNotice() {
    unawaited(context.router.push(PrivacyNoticeRoute()));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        children: [
          LandingHeader(
            onLogoSelected: () => _scrollTo(_heroKey),
            onOurBeliefSelected: () => _scrollTo(_heroKey),
            onMembershipSelected: () => _scrollTo(_membershipKey),
            onFoundingFriendsSelected: () => _scrollTo(_foundingFriendsKey),
            onVenuesSelected: () => _scrollTo(_venueKey),
            onGroupsSelected: () => _scrollTo(_groupsKey),
            onContactSelected: _openHereAndNowPage,
          ),
          Expanded(
            child: ViewportFooterScrollView(
              scrollKey: const Key('landingPageScrollView'),
              controller: _scrollController,
              content: Column(
                key: const Key('landingPageSections'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  HeroSection(key: _heroKey),
                  const ProblemStatementSection(),
                  const ResearchStatsSection(),
                  const ConnectionExperienceSection(),
                  MembershipSection(
                    key: _membershipKey,
                    onFreeCtaPressed: _openHereAndNowPage,
                    onHereAndNowCtaPressed: _openHereAndNowPage,
                    onLifetimeCtaPressed: _openFoundingFriendPage,
                  ),
                  FoundingOfferSection(
                    onCtaPressed: _openHereAndNowPage,
                  ),
                  const FoundingMemberSection(),
                  FoundingFriendsSection(
                    key: _foundingFriendsKey,
                    onCtaPressed: _openFoundingFriendPage,
                  ),
                  VenueSection(
                    key: _venueKey,
                    onCtaPressed: _openVenuePage,
                  ),
                  GroupsSection(
                    key: _groupsKey,
                    onCtaPressed: _openGroupsPage,
                  ),
                  const WelcomeStatementSection(),
                  const FaqSection(),
                ],
              ),
              footer: LandingFooter(
                onLogoSelected: () => _scrollTo(_heroKey),
                onOurBeliefSelected: () => _scrollTo(_heroKey),
                onMembershipSelected: () => _scrollTo(_membershipKey),
                onFoundingFriendsSelected: () => _scrollTo(_foundingFriendsKey),
                onVenuesSelected: () => _scrollTo(_venueKey),
                onPrivacyNoticeSelected: _openPrivacyNotice,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
