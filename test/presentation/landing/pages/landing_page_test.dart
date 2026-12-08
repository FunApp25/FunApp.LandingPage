import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fun_app_landing_page/l10n/app_localizations.dart';
import 'package:fun_app_landing_page/presentation/core/theme/app_colors.dart';
import 'package:fun_app_landing_page/presentation/core/theme/app_theme.dart';
import 'package:fun_app_landing_page/presentation/core/utils/app_assets.dart';
import 'package:fun_app_landing_page/presentation/core/widgets/branding/fun_app_logo.dart';
import 'package:fun_app_landing_page/presentation/landing/pages/landing_page.dart';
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
import 'package:fun_app_landing_page/presentation/landing/shared/widgets/landing_navigation_item.dart';
import 'package:fun_app_landing_page/presentation/landing/theme/landing_motion.dart';
import 'package:fun_app_landing_page/presentation/user_sign_up/pages/founding_friend_page.dart';
import 'package:fun_app_landing_page/presentation/user_sign_up/pages/here_and_now_page.dart';

import '../landing_test_helpers.dart';

void main() {
  testWidgets('renders MVP landing surfaces in composition order', (
    tester,
  ) async {
    await pumpLandingApp(tester);

    expect(find.byType(LandingPage), findsOneWidget);

    const expectedSectionTypes = <Type>[
      HeroSection,
      ProblemStatementSection,
      ResearchStatsSection,
      ConnectionExperienceSection,
      MembershipSection,
      FoundingOfferSection,
      FoundingMemberSection,
      FoundingFriendsSection,
      VenueSection,
      GroupsSection,
      WelcomeStatementSection,
      FaqSection,
    ];

    expect(find.byType(LandingHeader), findsOneWidget);
    expect(expectedSectionTypes, hasLength(12));
    for (final type in expectedSectionTypes) {
      expect(find.byType(type), findsOneWidget);
    }
    final sections = tester.widget<Column>(
      find.byKey(const Key('landingPageSections')),
    );
    expect(
      sections.children.map((widget) => widget.runtimeType),
      orderedEquals(expectedSectionTypes),
    );
    expect(find.byType(LandingFooter), findsOneWidget);
  });

  testWidgets('renders the authoritative English header and hero copy', (
    tester,
  ) async {
    await pumpLandingApp(tester);

    for (final label in [
      'OUR BELIEF',
      'FOUNDING FRIENDS',
      'FOR VENUES',
    ]) {
      expect(find.text(label), findsNWidgets(2));
    }
    expect(find.text('MEMBERSHIP'), findsNWidgets(2));
    for (final label in [
      'Join the fun',
      'A FRIENDLIER WAY TO CONNECT',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('Join the Waitlist'), findsNothing);
    expect(find.byKey(const Key('landingHeroWaitlistCta')), findsNothing);

    final headline = tester.widget<Text>(
      find.byKey(const Key('heroHeadlineText')),
    );
    expect(
      headline.textSpan?.toPlainText(),
      'Fun App started from a belief that creating connections should be '
      'SO much better',
    );
    expect(
      find.text(
        'Fun App is going to work differently… very differently! A warm, '
        'welcoming, fun and respectful environment where users can meet others '
        'online or IRL, free of charge, in thousands of venues, clubs, groups '
        'and societies around the country. Let us explain why change is '
        'needed.',
      ),
      findsOneWidget,
    );
  });

  for (final example in const [
    (
      locale: Locale('es'),
      contact: 'Únete a la diversión',
      eyebrow: 'UNA FORMA MÁS AMABLE DE CONECTAR',
      headline:
          'Fun App nació de la convicción de que crear conexiones debería ser '
          'MUCHO mejor',
    ),
    (
      locale: Locale('cy'),
      contact: "Ymuno â'r hwyl",
      eyebrow: 'FFORDD FWY CYFEILLGAR O GYSYLLTU',
      headline:
          'Dechreuodd Fun App o’r gred y dylai creu cysylltiadau fod '
          'GYMAINT yn well',
    ),
    (
      locale: Locale('be'),
      contact: 'Далучыцца да весялосці',
      eyebrow: 'БОЛЬШ ПРЫЯЗНЫ СПОСАБ ЗНАЁМІЦЦА',
      headline:
          'Fun App пачаўся з веры ў тое, што наладжваць сувязі павінна быць '
          'НАШМАТ лепш',
    ),
  ]) {
    testWidgets('renders representative ${example.locale.languageCode} copy', (
      tester,
    ) async {
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 568);
      await pumpLandingApp(tester, locale: example.locale);

      expect(find.text(example.contact), findsOneWidget);
      expect(find.text(example.eyebrow), findsOneWidget);
      expect(find.byKey(const Key('landingHeroWaitlistCta')), findsNothing);
      expect(find.bySemanticsLabel(example.headline), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('uses only committed local header and hero assets', (
    tester,
  ) async {
    await pumpLandingApp(tester);

    final logoWidgets = tester.widgetList<FunAppLogo>(find.byType(FunAppLogo));
    expect(logoWidgets, hasLength(2));
    expect(
      logoWidgets.map((logo) => logo.variant),
      everyElement(FunAppLogoVariant.landingV2),
    );
    expectSvgAsset(
      tester,
      const Key('funAppLogo'),
      AppAssets.funAppLogoV2,
    );
    expectSvgAsset(
      tester,
      const Key('heroEyebrowGlyph'),
      AppAssets.heroEyebrowGlyph,
    );
    final heroImage = tester.widget<Image>(
      find.byKey(const Key('heroPeopleImage')),
    );
    expect(heroImage.image, isA<AssetImage>());
    expect(
      (heroImage.image as AssetImage).assetName,
      AppAssets.heroPeople,
    );
  });

  testWidgets('keeps the header outside the single scrolling page body', (
    tester,
  ) async {
    await pumpLandingApp(tester);

    expect(find.byType(SingleChildScrollView), findsOneWidget);
    final scrollView = tester.widget<SingleChildScrollView>(
      find.byType(SingleChildScrollView),
    );
    expect(scrollView.scrollDirection, Axis.vertical);
    expect(scrollView.controller, isNotNull);
    expect(
      find.ancestor(
        of: find.byType(LandingHeader),
        matching: find.byType(SingleChildScrollView),
      ),
      findsNothing,
    );

    final initialHeaderTop = tester.getTopLeft(find.byType(LandingHeader)).dy;
    final initialHeroTop = tester.getTopLeft(find.byType(HeroSection)).dy;
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -400),
    );
    await tester.pump();

    expect(
      tester.getTopLeft(find.byType(LandingHeader)).dy,
      initialHeaderTop,
    );
    expect(
      tester.getTopLeft(find.byType(HeroSection)).dy,
      lessThan(initialHeroTop),
    );
  });

  testWidgets('maps header and footer navigation to anchored sections', (
    tester,
  ) async {
    const headerTargets = <Type>[
      HeroSection,
      MembershipSection,
      FoundingFriendsSection,
      VenueSection,
      GroupsSection,
    ];
    const footerTargets = <Type>[
      HeroSection,
      MembershipSection,
      FoundingFriendsSection,
      VenueSection,
    ];

    for (var index = 0; index < headerTargets.length; index++) {
      await pumpLandingApp(tester);
      await _moveToPageEnd(tester);
      await tester.tap(
        find.byKey(Key('landingHeaderNavigationItem$index')),
      );
      await tester.pumpAndSettle();
      _expectTargetBelowHeader(tester, headerTargets[index]);
    }

    for (var index = 0; index < footerTargets.length; index++) {
      await pumpLandingApp(tester);
      await _moveToPageEnd(tester);
      await tester.tap(find.byKey(Key('footerNavigationItem$index')));
      await tester.pumpAndSettle();
      _expectTargetBelowHeader(tester, footerTargets[index]);
    }
  });

  testWidgets('maps mobile footer navigation to the established anchors', (
    tester,
  ) async {
    setTestSurface(tester, const Size(390, 844));
    const targets = <Type>[
      HeroSection,
      MembershipSection,
      FoundingFriendsSection,
      VenueSection,
    ];

    for (var index = 0; index < targets.length; index++) {
      await pumpLandingApp(tester);
      await _moveToPageEnd(tester);
      await tester.tap(find.byKey(Key('footerNavigationItem$index')));
      await tester.pumpAndSettle();

      _expectTargetBelowHeader(tester, targets[index]);
    }
  });

  testWidgets('navigation respects reduced motion', (
    tester,
  ) async {
    await _pumpLandingPage(tester, disableAnimations: true);
    await _moveToPageEnd(tester);

    final scrollController = _scrollController(tester);
    await tester.tap(
      find.byKey(const Key('landingHeaderNavigationItem0')),
    );
    expect(scrollController.offset, scrollController.position.minScrollExtent);
    _expectTargetBelowHeader(tester, HeroSection);
  });

  testWidgets('Groups navigation scrolls without opening the form', (
    tester,
  ) async {
    await pumpLandingApp(tester);

    await tester.tap(find.byKey(const Key('landingHeaderNavigationItem4')));
    await tester.pumpAndSettle();

    _expectTargetBelowHeader(tester, GroupsSection);
    expect(find.byType(LandingPage), findsOneWidget);
    expect(find.byKey(const Key('groupRegistrationPage')), findsNothing);

    final cta = find.byKey(const Key('groupsCardCta'));
    await tester.ensureVisible(cta);
    await tester.tap(cta);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('groupRegistrationPage')), findsOneWidget);
  });

  testWidgets('Groups navigation respects reduced motion', (tester) async {
    await _pumpLandingPage(tester, disableAnimations: true);

    await tester.tap(find.byKey(const Key('landingHeaderNavigationItem4')));
    await tester.pump();

    expect(
      _scrollController(tester).position.isScrollingNotifier.value,
      isFalse,
    );
    _expectTargetBelowHeader(tester, GroupsSection);
  });

  testWidgets('aligned navigation does not start a scroll activity', (
    tester,
  ) async {
    await pumpLandingApp(tester);

    final scrollController = _scrollController(tester);
    expect(scrollController.offset, scrollController.position.minScrollExtent);

    await tester.tap(
      find.byKey(const Key('landingHeaderNavigationItem0')),
    );
    await tester.pump();

    expect(scrollController.offset, scrollController.position.minScrollExtent);
    expect(scrollController.position.isScrollingNotifier.value, isFalse);
  });

  testWidgets('same active navigation target does not restart movement', (
    tester,
  ) async {
    await pumpLandingApp(tester);

    final venueNavigation = find.byKey(
      const Key('landingHeaderNavigationItem3'),
    );
    await tester.tap(venueNavigation);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(venueNavigation);
    await tester.pump(const Duration(milliseconds: 701));

    _expectTargetBelowHeader(tester, VenueSection);
  });

  testWidgets('new navigation target interrupts active movement', (
    tester,
  ) async {
    await pumpLandingApp(tester);

    await tester.tap(
      find.byKey(const Key('landingHeaderNavigationItem2')),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(
      find.byKey(const Key('landingHeaderNavigationItem1')),
    );
    await tester.pumpAndSettle();

    _expectTargetBelowHeader(tester, MembershipSection);
  });

  testWidgets('navigation items support Enter and Space activation', (
    tester,
  ) async {
    var activationCount = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LandingNavigationItem(
            label: 'OUR BELIEF',
            onSelected: () => activationCount++,
          ),
        ),
      ),
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(activationCount, 1);

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(activationCount, 2);
  });

  testWidgets('navigation exposes a full hover and keyboard-focus surface', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LandingNavigationItem(
            label: 'OUR BELIEF',
            onSelected: () {},
          ),
        ),
      ),
    );

    final itemFinder = find.byType(LandingNavigationItem);
    final visualFinder = find.descendant(
      of: itemFinder,
      matching: find.byKey(const Key('landingNavigationVisualSurface')),
    );
    final backgroundFinder = find.descendant(
      of: itemFinder,
      matching: find.byKey(
        const Key('landingNavigationStateBackground'),
      ),
    );
    expect(tester.getSize(itemFinder).height, greaterThanOrEqualTo(44));

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(itemFinder));
    await tester.pumpAndSettle();
    expect(
      tester.widget<AnimatedContainer>(backgroundFinder).duration,
      LandingMotion.fastDuration,
    );
    expect(
      (tester.widget<AnimatedContainer>(backgroundFinder).decoration!
              as BoxDecoration)
          .color,
      AppColors.energeticPlum.withValues(alpha: 0.06),
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    final focusedSurface = tester.widget<DecoratedBox>(visualFinder);
    final focusedDecoration = focusedSurface.decoration as BoxDecoration;
    final focusedBorder = focusedDecoration.border! as Border;
    expect(
      tester.widget<AnimatedContainer>(backgroundFinder).duration,
      Duration.zero,
    );
    expect(
      (tester.widget<AnimatedContainer>(backgroundFinder).decoration!
              as BoxDecoration)
          .color,
      AppColors.energeticPlum.withValues(alpha: 0.08),
    );
    expect(focusedBorder.top.color, AppColors.energeticPlum);
    expect(focusedBorder.top.width, 2);
    expect(tester.getSize(itemFinder).height, greaterThanOrEqualTo(44));
    await mouse.removePointer();
  });

  testWidgets('reduced motion keeps navigation hover feedback immediate', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: LandingNavigationItem(
              label: 'OUR BELIEF',
              onSelected: () {},
            ),
          ),
        ),
      ),
    );

    final itemFinder = find.byType(LandingNavigationItem);
    final backgroundFinder = find.byKey(
      const Key('landingNavigationStateBackground'),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(itemFinder));
    await tester.pump();

    final background = tester.widget<AnimatedContainer>(backgroundFinder);
    expect(background.duration, Duration.zero);
    expect(
      (background.decoration! as BoxDecoration).color,
      AppColors.energeticPlum.withValues(alpha: 0.06),
    );
    await mouse.removePointer();
  });

  testWidgets('navigation is accessible and queue CTA opens Here & Now', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpLandingApp(tester);

    for (final entry in const [
      (prefix: 'landingHeaderNavigationItem', count: 5),
      (prefix: 'footerNavigationItem', count: 4),
    ]) {
      for (var index = 0; index < entry.count; index++) {
        final itemFinder = find.byKey(Key('${entry.prefix}$index'));
        final itemSemantics = tester
            .getSemantics(itemFinder)
            .getSemanticsData();
        expect(itemSemantics.flagsCollection.isButton, isTrue);
        final inkWell = tester.widget<InkWell>(
          find.descendant(of: itemFinder, matching: find.byType(InkWell)),
        );
        expect(inkWell.mouseCursor, SystemMouseCursors.click);
        expect(tester.getSize(itemFinder).height, greaterThanOrEqualTo(44));
      }
    }

    final headerBoundary = tester.widget<ColoredBox>(
      find.byKey(const Key('landingHeaderBoundary')),
    );
    expect(headerBoundary.color, AppColors.lightForeground);
    expect(
      find.descendant(
        of: find.byKey(const Key('landingHeaderBoundary')),
        matching: find.byType(Divider),
      ),
      findsNothing,
    );

    final contact = tester
        .getSemantics(find.text('Join the fun'))
        .getSemanticsData();
    expect(contact.label, 'Join the fun');
    expect(contact.flagsCollection.isButton, isTrue);
    expect(contact.flagsCollection.isLink, isFalse);
    expect(
      find.descendant(
        of: find.byKey(const Key('landingHeaderContactCta')),
        matching: find.byType(InkWell),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('landingHeaderContactCta')));
    await tester.pumpAndSettle();
    expect(find.byType(HereAndNowPage), findsOneWidget);
    expect(find.byKey(const Key('venueLeadForm')), findsNothing);
    semantics.dispose();
  });

  testWidgets('membership CTAs open their approved sign-up routes', (
    tester,
  ) async {
    await pumpLandingApp(tester);

    for (final id in const ['free', 'hereNow']) {
      final cta = find.byKey(Key('membershipCta-$id'));
      await tester.ensureVisible(cta);
      await tester.tap(cta);
      await tester.pumpAndSettle();
      expect(find.byType(HereAndNowPage), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    final lifetime = find.byKey(const Key('membershipCta-lifetime'));
    await tester.ensureVisible(lifetime);
    await tester.tap(lifetime);
    await tester.pumpAndSettle();
    expect(find.byType(FoundingFriendPage), findsOneWidget);
  });

  testWidgets('active landing sections fit at two times text scale', (
    tester,
  ) async {
    tester.binding.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(
      tester.binding.platformDispatcher.clearTextScaleFactorTestValue,
    );

    for (final locale in AppLocalizations.supportedLocales) {
      for (final size in const [
        Size(320, 568),
        Size(390, 844),
        Size(600, 600),
        Size(768, 600),
        Size(1440, 900),
      ]) {
        setTestSurface(tester, size);
        await pumpLandingApp(tester, locale: locale);

        expect(find.byType(LandingPage), findsOneWidget);
        expect(
          tester.takeException(),
          isNull,
          reason: 'Expected no overflow for $locale at $size and 2x text.',
        );
      }
    }
  });

  testWidgets('renders safely at narrow, intermediate, and wide widths', (
    tester,
  ) async {
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    tester.view.devicePixelRatio = 1;

    for (final size in [
      const Size(320, 568),
      const Size(390, 844),
      const Size(768, 1024),
      const Size(900, 800),
      const Size(1024, 768),
      const Size(1200, 900),
      const Size(1440, 900),
    ]) {
      tester.view.physicalSize = size;
      await pumpLandingApp(tester);

      expect(find.byType(LandingPage), findsOneWidget);
      expect(
        tester.takeException(),
        isNull,
        reason: 'No layout exception is expected at $size.',
      );
      expect(find.byKey(const Key('heroPeopleImage')), findsOneWidget);
      expect(find.text('Join the fun'), findsOneWidget);

      final heroTop = tester.getTopLeft(find.byType(HeroSection)).dy;
      final heroCardTop = tester
          .getTopLeft(
            find.byKey(const Key('heroCard')),
          )
          .dy;
      expect(heroCardTop - heroTop, 0);

      final headline = tester.widget<Text>(
        find.byKey(const Key('heroHeadlineText')),
      );
      final expectedHeadlineSize = switch (size.width) {
        >= 1360 => 60.0,
        >= 600 => 46.0,
        _ => 36.0,
      };
      expect(headline.textSpan?.style?.fontSize, expectedHeadlineSize);

      final heroCardRect = tester.getRect(find.byKey(const Key('heroCard')));
      final heroArtworkRect = tester.getRect(
        find.byKey(const Key('heroPeopleImage')),
      );
      expect(heroArtworkRect.top, lessThan(heroCardRect.top));
      if (size.width < 600) {
        expect(heroArtworkRect.width, greaterThan(heroCardRect.width));
        expect(
          heroArtworkRect.center.dx,
          closeTo(heroCardRect.center.dx, 0.01),
        );
      } else {
        expect(heroArtworkRect.right, greaterThan(heroCardRect.right));
        expect(
          heroArtworkRect.right - heroCardRect.right,
          greaterThanOrEqualTo(heroArtworkRect.width * 0.135),
        );
      }
      expect(
        tester.widget<Image>(find.byKey(const Key('heroPeopleImage'))).fit,
        BoxFit.contain,
      );

      if (size.width < 1360) {
        expect(
          find.byKey(
            Key(
              size.width < 600 ? 'heroMobileLayout' : 'heroResponsiveLayout',
            ),
          ),
          findsOneWidget,
        );
        final contentRect = tester.getRect(
          find.byKey(const Key('heroContentBounds')),
        );
        expect(contentRect.top, greaterThan(heroArtworkRect.top));
        if (size.width < 600) {
          expect(contentRect.top - heroArtworkRect.bottom, closeTo(48, 0.1));
        } else {
          expect(
            contentRect.top,
            greaterThanOrEqualTo(heroArtworkRect.bottom - 33),
          );
        }
      } else {
        expect(
          tester
              .widget<ConstrainedBox>(
                find.byKey(const Key('heroDesktopLayout')),
              )
              .constraints
              .minHeight,
          644,
        );
      }

      final navigationGroups = [
        if (size.width >= LandingHeader.mobileUxBreakpoint)
          (prefix: 'landingHeaderNavigationItem', count: 4),
        (prefix: 'footerNavigationItem', count: 4),
      ];
      for (final group in navigationGroups) {
        for (var index = 0; index < group.count; index++) {
          expect(
            tester.getSize(find.byKey(Key('${group.prefix}$index'))).height,
            greaterThanOrEqualTo(44),
          );
        }
      }

      for (final target in const [
        (index: 0, type: HeroSection),
        (index: 1, type: MembershipSection),
        (index: 2, type: FoundingFriendsSection),
        (index: 3, type: VenueSection),
        (index: 4, type: GroupsSection),
      ]) {
        await _moveToPageEnd(tester);
        if (size.width < LandingHeader.mobileUxBreakpoint) {
          await tester.tap(find.byKey(const Key('landingMobileMenuButton')));
          await tester.pump();
          await tester.tap(
            find.byKey(
              Key('landingMobileMenuNavigationItem${target.index}'),
            ),
          );
        } else {
          await tester.tap(
            find.byKey(Key('landingHeaderNavigationItem${target.index}')),
          );
        }
        await tester.pumpAndSettle();
        _expectTargetBelowHeader(tester, target.type);
        expect(tester.takeException(), isNull);
      }

      if (size.width < LandingHeader.mobileUxBreakpoint) {
        expect(
          find.byKey(const Key('landingHeaderMobileLayout')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('landingHeaderNarrowLayout')),
          findsNothing,
        );
      } else if (size.width >= 1080) {
        expect(
          find.byKey(const Key('landingHeaderHorizontalLayout')),
          findsOneWidget,
        );
      } else if (size.width >= 768) {
        expect(
          find.byKey(const Key('landingHeaderIntermediateLayout')),
          findsOneWidget,
        );
      } else {
        expect(
          find.byKey(const Key('landingHeaderNarrowLayout')),
          findsOneWidget,
        );
      }

      if (size.width >= 1360) {
        expect(find.byKey(const Key('heroDesktopLayout')), findsOneWidget);
      } else {
        expect(
          find.byKey(
            Key(
              size.width < 600 ? 'heroMobileLayout' : 'heroResponsiveLayout',
            ),
          ),
          findsOneWidget,
        );
      }

      final headerHeight = tester.getSize(find.byType(LandingHeader)).height;
      if (size.width < LandingHeader.mobileUxBreakpoint) {
        expect(headerHeight, 70);
        final headerFinder = find.byType(LandingHeader);
        final logoRect = tester.getRect(
          find.descendant(
            of: headerFinder,
            matching: find.byKey(const Key('funAppLogo')),
          ),
        );
        final contactRect = tester.getRect(
          find.byKey(const Key('landingHeaderContactCta')),
        );
        final headerRect = tester.getRect(headerFinder);
        final menuRect = tester.getRect(
          find.byKey(const Key('landingMobileMenuButton')),
        );
        final menuVisualRect = tester.getRect(
          find.byKey(const Key('mobileMenuControlVisual')),
        );

        expect(logoRect.left - headerRect.left, 16);
        expect(logoRect.width, closeTo(89, 0.5));
        expect(logoRect.height, 29);
        expect(menuRect.size, const Size.square(44));
        expect(menuVisualRect.size, const Size.square(38));
        expect(headerRect.right - menuVisualRect.right, 16);
        expect(menuVisualRect.left - contactRect.right, 8);
        expect(
          logoRect.center.dy,
          closeTo(headerRect.center.dy, 0.01),
        );
        expect(contactRect.center.dy, closeTo(headerRect.center.dy, 0.01));
        expect(
          find.byKey(const Key('landingHeaderNavigationItem0')),
          findsNothing,
        );
      } else if (size.width < 1080) {
        expect(headerHeight, lessThanOrEqualTo(108));
      }

      for (final finder in [
        find.byType(LandingHeader),
        find.byType(HeroSection),
        find.byType(ProblemStatementSection),
        find.byType(ResearchStatsSection),
        find.byType(ConnectionExperienceSection),
        find.byType(FoundingOfferSection),
        find.byType(FoundingMemberSection),
        find.byType(FoundingFriendsSection),
        find.byType(VenueSection),
        find.byType(WelcomeStatementSection),
        find.byType(FaqSection),
        find.byType(LandingFooter),
      ]) {
        expect(tester.getSize(finder).width, lessThanOrEqualTo(size.width));
      }
    }
  });

  testWidgets(
    'long localized header labels fit intermediate and narrow layouts',
    (
      tester,
    ) async {
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      tester.view.devicePixelRatio = 1;

      for (final size in const [Size(320, 568), Size(768, 1024)]) {
        tester.view.physicalSize = size;
        await pumpLandingApp(tester, locale: const Locale('be'));

        expect(
          find.text('FOUNDING FRIENDS'),
          size.width < LandingHeader.mobileUxBreakpoint
              ? findsOneWidget
              : findsNWidgets(2),
        );
        expect(find.text('Далучыцца да весялосці'), findsOneWidget);
        expect(tester.takeException(), isNull);
        expect(
          size.width < LandingHeader.mobileUxBreakpoint
              ? find.byKey(const Key('landingHeaderMobileLayout'))
              : find.byKey(const Key('landingHeaderIntermediateLayout')),
          findsOneWidget,
        );
      }
    },
  );

  testWidgets(
    'Hero preserves established wide geometry and centers mobile artwork',
    (
      tester,
    ) async {
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      tester.view.devicePixelRatio = 1;
      const visibleArtworkWidthFraction = 1216 / 1412;
      const visibleArtworkHeightFraction = 1412 / 1434;

      for (final example in const [
        (size: Size(1440, 900), layout: 'Desktop'),
        (size: Size(1360, 900), layout: 'Desktop'),
        (size: Size(1359, 900), layout: 'Responsive'),
        (size: Size(1200, 900), layout: 'Responsive'),
        (size: Size(1024, 768), layout: 'Responsive'),
        (size: Size(900, 900), layout: 'Responsive'),
        (size: Size(768, 1024), layout: 'Responsive'),
        (size: Size(390, 844), layout: 'Mobile'),
        (size: Size(320, 568), layout: 'Mobile'),
      ]) {
        tester.view.physicalSize = example.size;
        await pumpLandingApp(
          tester,
          locale: example.size.width == 320
              ? const Locale('be')
              : const Locale('en'),
        );

        expect(find.byKey(const Key('heroPeopleImage')), findsOneWidget);
        expect(
          find.byKey(
            Key(
              'hero${example.layout}Layout',
            ),
          ),
          findsOneWidget,
        );

        final cardRect = tester.getRect(find.byKey(const Key('heroCard')));
        final artworkRect = tester.getRect(
          find.byKey(const Key('heroPeopleImage')),
        );
        final contentRect = tester.getRect(
          find.byKey(const Key('heroContentBounds')),
        );
        final heroClip = tester.widget<ClipRRect>(
          find.byKey(const Key('heroCard')),
        );

        expect(artworkRect.top, lessThan(cardRect.top));
        expect(find.byKey(const Key('landingHeroWaitlistCta')), findsNothing);
        expect(heroClip.clipBehavior, isNot(Clip.none));
        if (example.layout == 'Mobile') {
          final expectedArtworkWidth = switch (example.size.width) {
            390 => 432.0 * 1.1586254835128784,
            320 => (432.0 * 288 / 358) * 1.1586254835128784,
            _ => throw UnsupportedError('Unexpected mobile test width.'),
          };

          expect(artworkRect.width, closeTo(expectedArtworkWidth, 0.01));
          expect(artworkRect.width, greaterThan(cardRect.width));
          expect(artworkRect.center.dx, closeTo(cardRect.center.dx, 0.01));
          final frameRect = tester.getRect(
            find.byKey(const Key('heroArtworkFrame')),
          );
          expect(contentRect.top - frameRect.bottom, closeTo(48, 0.1));
        } else {
          expect(artworkRect.right, greaterThan(cardRect.right));
          expect(
            artworkRect.right - cardRect.right,
            greaterThanOrEqualTo(artworkRect.width * 0.135),
          );
          expect(artworkRect.center.dx, greaterThan(cardRect.center.dx));
        }
        if (example.layout == 'Desktop') {
          if (example.size.width == 1440) {
            expect(cardRect.width, 1360);
            expect(artworkRect.size, const Size(706, 717));
            expect(contentRect.left - cardRect.left, 80);
          }
        } else if (example.layout == 'Responsive') {
          final visibleArtworkRight =
              artworkRect.left +
              (artworkRect.width * visibleArtworkWidthFraction);
          final visibleArtworkBottom =
              artworkRect.top +
              (artworkRect.height * visibleArtworkHeightFraction);
          final expectedArtworkWidth = switch (example.size.width) {
            1024 => 520.0,
            768 => 440.0,
            _ => null,
          };

          expect(visibleArtworkRight, greaterThan(cardRect.right + 8));
          expect(
            contentRect.top - visibleArtworkBottom,
            greaterThanOrEqualTo(15),
          );
          if (expectedArtworkWidth case final width?) {
            expect(artworkRect.width, closeTo(width, 0.01));
          }
        }
        expect(
          artworkRect.size.aspectRatio,
          closeTo(
            example.layout == 'Mobile' ? 432 / 439 : 706 / 717,
            0.001,
          ),
        );
        expect(
          tester.widget<Image>(find.byKey(const Key('heroPeopleImage'))).fit,
          BoxFit.contain,
        );
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets('all supported locales lay out at every responsive viewport', (
    tester,
  ) async {
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    tester.view.devicePixelRatio = 1;
    const visibleArtworkHeightFraction = 1412 / 1434;

    for (final locale in AppLocalizations.supportedLocales) {
      for (final size in const [
        Size(320, 568),
        Size(390, 844),
        Size(768, 1024),
        Size(900, 800),
        Size(1024, 768),
        Size(1200, 900),
        Size(1440, 900),
      ]) {
        tester.view.physicalSize = size;
        await pumpLandingApp(tester, locale: locale);

        if (size.width < 1440) {
          final artworkRect = tester.getRect(
            find.byKey(const Key('heroPeopleImage')),
          );
          final contentRect = tester.getRect(
            find.byKey(const Key('heroContentBounds')),
          );
          final visibleArtworkBottom =
              artworkRect.top +
              (artworkRect.height * visibleArtworkHeightFraction);
          expect(
            contentRect.top - visibleArtworkBottom,
            greaterThanOrEqualTo(15),
            reason:
                '${locale.languageCode} Hero copy must clear the visible '
                'artwork at $size.',
          );
        }
        expect(
          tester.takeException(),
          isNull,
          reason: '${locale.languageCode} must not overflow at $size.',
        );
      }
    }
  });

  testWidgets('exposes one hero heading and image semantic description', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpLandingApp(tester);

    expectHeaderSemantics(
      tester,
      const Key('heroHeadlineSemantics'),
      'Fun App started from a belief that creating connections should be '
      'SO much better',
      headingLevel: 1,
    );
    final imageSemantics = tester
        .getSemantics(find.byKey(const Key('heroImageSemantics')))
        .getSemanticsData();
    expect(
      imageSemantics.label,
      'Three smiling people looking toward the camera.',
    );
    expect(imageSemantics.flagsCollection.isImage, isTrue);
    expect(find.bySemanticsLabel('Fun App'), findsNWidgets(2));

    final eyebrowGlyph = tester.widget<SvgPicture>(
      find.byKey(const Key('heroEyebrowGlyph')),
    );
    expect(eyebrowGlyph.excludeFromSemantics, isTrue);
    expect(find.byType(ButtonStyleButton), findsNothing);
    semantics.dispose();
  });
}

Future<void> _pumpLandingPage(
  WidgetTester tester, {
  required bool disableAnimations,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    MaterialApp(
      theme: appTheme,
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: MediaQuery(
        data: MediaQueryData.fromView(
          tester.view,
        ).copyWith(disableAnimations: disableAnimations),
        child: const LandingPage(),
      ),
    ),
  );
  await tester.pump();
}

ScrollController _scrollController(WidgetTester tester) => tester
    .widget<SingleChildScrollView>(
      find.byKey(const Key('landingPageScrollView')),
    )
    .controller!;

Future<void> _moveToPageEnd(WidgetTester tester) async {
  final controller = _scrollController(tester);
  controller.jumpTo(controller.position.maxScrollExtent);
  await tester.pump();
}

void _expectTargetBelowHeader(WidgetTester tester, Type targetType) {
  final headerBottom = tester.getBottomLeft(find.byType(LandingHeader)).dy;
  final targetTop = tester.getTopLeft(find.byType(targetType)).dy;
  expect(targetTop, closeTo(headerBottom, 1));
}
