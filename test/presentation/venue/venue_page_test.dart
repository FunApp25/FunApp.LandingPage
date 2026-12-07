import 'dart:async';
import 'dart:collection';
import 'dart:ui' show CheckedState;

import 'package:auto_route/auto_route.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fun_app_landing_page/application/venue/venue_lead_form_bloc/venue_lead_form_bloc.dart';
import 'package:fun_app_landing_page/domain/core/failures/app_failure.dart';
import 'package:fun_app_landing_page/domain/venue/entities/venue_lead.dart';
import 'package:fun_app_landing_page/domain/venue/venue_lead_repository_interface.dart';
import 'package:fun_app_landing_page/l10n/app_localizations.dart';
import 'package:fun_app_landing_page/presentation/core/app_widget.dart';
import 'package:fun_app_landing_page/presentation/core/routing/app_router.dart';
import 'package:fun_app_landing_page/presentation/core/theme/app_colors.dart';
import 'package:fun_app_landing_page/presentation/core/utils/app_assets.dart';
import 'package:fun_app_landing_page/presentation/core/widgets/forms/branded_form_action_button.dart';
import 'package:fun_app_landing_page/presentation/core/widgets/forms/branded_form_checkbox.dart';
import 'package:fun_app_landing_page/presentation/core/widgets/forms/branded_form_dropdown.dart';
import 'package:fun_app_landing_page/presentation/core/widgets/forms/branded_form_text_field.dart';
import 'package:fun_app_landing_page/presentation/landing/pages/landing_page.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/footer/landing_footer.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/header/landing_header.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/membership/membership_section.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/venue/venue_privacy_disclosure.dart';
import 'package:fun_app_landing_page/presentation/landing/shared/widgets/landing_dialog.dart';
import 'package:fun_app_landing_page/presentation/venue/pages/venue_page.dart';
import 'package:fun_app_landing_page/presentation/venue/widgets/venue_page_introduction.dart';

import '../landing/landing_test_helpers.dart';

void main() {
  testWidgets('Venue page title is its level-one heading', (tester) async {
    final semantics = tester.ensureSemantics();
    setTestSurface(tester, const Size(390, 1000));
    await _pumpDirectVenuePage(
      tester,
      repository: _ControlledVenueLeadRepository(),
    );

    expect(
      tester
          .getSemantics(find.byKey(const Key('venuePageHeading')))
          .getSemanticsData()
          .headingLevel,
      1,
    );
    semantics.dispose();
  });

  for (final language in ['en', 'es', 'cy', 'be']) {
    testWidgets('Venue boundary feedback is localized in $language', (
      tester,
    ) async {
      tester.binding.platformDispatcher.localesTestValue = [Locale(language)];
      addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);
      final l10n = lookupAppLocalizations(Locale(language));
      final repository = _ControlledVenueLeadRepository();
      setTestSurface(tester, const Size(390, 1000));
      await _pumpDirectVenuePage(tester, repository: repository);
      await _fillRequiredVenuePageFields(tester);
      final name = find.byKey(const Key('venueLeadVenueNameField'));
      final capacity = find.byKey(const Key('venueLeadVenueCapacityField'));
      await tester.enterText(name, 'a' * 513);
      await tester.enterText(capacity, '9007199254740992');
      await tester.pumpAndSettle();
      await _tapVenuePageSubmit(tester);
      expect(repository.submittedLeads, isEmpty);
      expect(find.text(l10n.validationMaxLength(512)), findsOneWidget);
      expect(
        find.text(l10n.venueLeadValidationQuantity('9007199254740991')),
        findsOneWidget,
      );
      expect(
        tester.widget<TextField>(name).controller!.text,
        'a' * 513,
      );
      await tester.enterText(name, '界' * 512);
      await tester.enterText(capacity, '9007199254740991');
      await tester.pumpAndSettle();
      await _tapVenuePageSubmit(tester);
      expect(repository.submittedLeads, hasLength(1));
      repository.completeNext(right(unit));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  for (final width in [390.0, 1440.0]) {
    testWidgets('Venue Next advances one field at $width px', (tester) async {
      setTestSurface(tester, Size(width, 1000));
      await _pumpDirectVenuePage(tester);
      for (final fields in [
        ('VenueName', 'VenueType'),
        ('FirstName', 'LastName'),
        ('LastName', 'Role'),
        ('Role', 'Email'),
        ('Email', 'PhoneNumber'),
      ]) {
        await tester.showKeyboard(
          find.byKey(Key('venueLead${fields.$1}Field')),
        );
        await tester.testTextInput.receiveAction(TextInputAction.next);
        await tester.pumpAndSettle();
        final next = tester.widget<EditableText>(
          find.descendant(
            of: find.byKey(Key('venueLead${fields.$2}Field')),
            matching: find.byType(EditableText),
          ),
        );
        expect(next.focusNode.hasPrimaryFocus, isTrue);
      }
    });
  }

  testWidgets(
    'chain selection retains Tab and Shift+Tab order as count appears',
    (
      tester,
    ) async {
      setTestSurface(tester, const Size(390, 2000));
      await _pumpDirectVenuePage(tester);
      final menu = find.byKey(const Key('venueLeadChainStatusMenu'));
      final fieldState = tester.state(menu);
      for (final chain in [true, false, true]) {
        await tester.tap(menu);
        await tester.pumpAndSettle();
        await tester.tap(
          find
              .byKey(
                Key(
                  chain
                      ? 'venueChainPartOfChainOption'
                      : 'venueChainIndependentOption',
                ),
              )
              .last,
        );
        await tester.pumpAndSettle();
        expect(tester.state(menu), same(fieldState));
        expect(
          find.byKey(const Key('venueLeadVenueCountField')),
          chain ? findsOneWidget : findsNothing,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        final next = tester.widget<EditableText>(
          find.descendant(
            of: find.byKey(
              Key(
                chain
                    ? 'venueLeadVenueCountField'
                    : 'venueLeadVenueCapacityField',
              ),
            ),
            matching: find.byType(EditableText),
          ),
        );
        expect(next.focusNode.hasPrimaryFocus, isTrue);
        for (var i = 0; i < 2; i++) {
          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await tester.pumpAndSettle();
        }
        expect(
          tester
              .widget<EditableText>(
                find.descendant(
                  of: find.byKey(const Key('venueLeadVenueTypeField')),
                  matching: find.byType(EditableText),
                ),
              )
              .focusNode
              .hasPrimaryFocus,
          isTrue,
        );
      }
    },
  );

  const eyebrow =
      'LIFE IS TOUGH FOR PEOPLE. LIFE IS TOUGH FOR VENUES. FUN APP IS '
      'ARRIVING TO HELP.';
  const introFirst =
      'Fun App is arriving to help, launching in the UK in Feb ’27 and '
      'rolling out to the USA in July.';
  const introSecond =
      'Tell us who you are, what you’re doing and Fun App will be thrilled '
      'to tell you how it is going to change the world – and welcome your '
      'venue to an exciting new future.';

  testWidgets('landing Venue CTA pushes the canonical routed page', (
    tester,
  ) async {
    await _pumpApp(tester);

    final cta = find.byKey(const Key('venueCardCta'));
    await tester.ensureVisible(cta);
    await tester.tap(cta);
    await tester.pumpAndSettle();

    expect(find.byType(VenuePage), findsOneWidget);
    expect(find.byType(LandingDialog), findsNothing);
    expect(
      ModalRoute.of(tester.element(find.byType(VenuePage)))?.settings.name,
      VenueRoute.name,
    );
    expect(find.byKey(const Key('venueLeadForm')), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(LandingPage), findsOneWidget);
  });

  testWidgets(
    'approved disclosure and keyboard link preserve the Venue draft',
    (
      tester,
    ) async {
      const approvedDisclosure =
          'By submitting this form, you acknowledge that Fun App will use the '
          'information you provide to respond to your enquiry. Please see Fun '
          "App's Privacy Notice for information about how it collects and "
          'processes personal data.';
      final semantics = tester.ensureSemantics();
      final launched = <Uri>[];
      setTestSurface(tester, const Size(390, 1000));
      await _pumpDirectVenuePage(tester, onPrivacyNoticeLaunch: launched.add);
      final name = find.byKey(const Key('venueLeadVenueNameField'));
      await tester.enterText(name, 'Unsaved Venue Draft');
      final disclosure = tester.widget<VenuePrivacyDisclosure>(
        find.byType(VenuePrivacyDisclosure),
      );
      expect(disclosure.statement, approvedDisclosure);
      expect(disclosure.privacyNoticeLabel, 'Privacy Notice');
      final text = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const Key('venuePrivacyDisclosure')),
          matching: find.byType(Text),
        ),
      );
      expect(
        text.textSpan?.toPlainText(includeSemanticsLabels: false),
        approvedDisclosure,
      );
      final link = find.byKey(const Key('venuePrivacyDisclosure'));
      await tester.ensureVisible(link);
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(link).dy,
        greaterThan(
          tester
              .getBottomLeft(find.byKey(const Key('venueLeadPhoneNumberField')))
              .dy,
        ),
      );
      expect(
        tester.getBottomLeft(link).dy,
        lessThan(
          tester.getTopLeft(find.byKey(const Key('venueLeadSubmitButton'))).dy,
        ),
      );
      final linkSemantics = find.semantics.byLabel('Privacy Notice');
      expect(
        linkSemantics.evaluate().any(
          (node) => node.getSemanticsData().flagsCollection.isLink,
        ),
        isTrue,
      );
      for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.space]) {
        Focus.of(tester.element(link)).requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(key);
        await tester.pump();
      }
      expect(launched, hasLength(2));
      expect(launched.every((uri) => uri.fragment == '/privacy'), isTrue);
      expect(find.byType(VenuePage), findsOneWidget);
      expect(
        tester.widget<TextField>(name).controller?.text,
        'Unsaved Venue Draft',
      );
      semantics.dispose();
    },
  );

  for (final reducedMotion in [false, true]) {
    testWidgets(
      'conditional quantities preserve input and focus with '
      'reduced motion=$reducedMotion',
      (
        tester,
      ) async {
        tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
            FakeAccessibilityFeatures(disableAnimations: reducedMotion);
        addTearDown(
          tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        setTestSurface(tester, const Size(390, 1000));
        await _pumpDirectVenuePage(tester);
        final bloc = BlocProvider.of<VenueLeadFormBloc>(
          tester.element(find.byKey(const Key('venueLeadForm'))),
        );
        final animation = find.byKey(const Key('venueLeadVenueCountAnimation'));
        expect(animation, reducedMotion ? findsNothing : findsOneWidget);
        final menu = find.byKey(const Key('venueLeadChainStatusMenu'));
        await tester.ensureVisible(menu);
        await tester.tap(menu);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('venueChainPartOfChainOption')).last,
        );
        await tester.pumpAndSettle();
        for (final name in ['VenueCount', 'VenueCapacity']) {
          final field = find.byKey(Key('venueLead${name}Field'));
          await tester.enterText(field, 'a1.2- 3');
          await tester.pump();
          expect(tester.widget<TextField>(field).controller?.text, '123');
          expect(
            tester.widget<TextField>(field).keyboardType,
            TextInputType.number,
          );
        }
        expect(bloc.state.lead.venueCount.toNullable()?.getOrCrash(), 123);
        expect(bloc.state.lead.venueCapacity.toNullable()?.getOrCrash(), 123);
        final count = find.byKey(const Key('venueLeadVenueCountField'));
        await tester.showKeyboard(count);
        final countFocus = tester.widget<TextField>(count).focusNode!;
        expect(countFocus.hasFocus, isTrue);
        await tester.ensureVisible(menu);
        await tester.tap(menu);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('venueChainIndependentOption')).last,
        );
        await tester.pumpAndSettle();
        expect(count, findsNothing);
        expect(countFocus.hasFocus, isFalse);
        expect(bloc.state.lead.venueCount.isNone(), isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('scheme-less website passes Venue presentation unchanged', (
    tester,
  ) async {
    final repository = _ControlledVenueLeadRepository();
    await _pumpDirectVenuePage(tester, repository: repository);
    await _fillRequiredVenuePageFields(tester);
    await tester.enterText(
      find.byKey(const Key('venueLeadWebsiteField')),
      'test.com',
    );
    await tester.pumpAndSettle();
    await _tapVenuePageSubmit(tester);
    expect(repository.submittedLeads, hasLength(1));
    expect(repository.submittedLeads.single.website.getOrCrash(), 'test.com');
    repository.completeNext(right(unit));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('venueSuccessContent')), findsOneWidget);
  });

  testWidgets('Venue page composes shared chrome and exact Figma intro', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final launched = <Uri>[];
    await _pumpApp(tester, onPrivacyNoticeLaunch: launched.add);
    unawaited(
      tester.element(find.byType(LandingPage)).router.push(VenueRoute()),
    );
    await tester.pumpAndSettle();

    expect(find.byType(LandingHeader), findsOneWidget);
    expect(find.byType(LandingFooter), findsOneWidget);
    expect(find.byType(VenuePageIntroduction), findsOneWidget);
    expect(find.text(eyebrow), findsOneWidget);
    expect(find.text('Thank you for your interest'), findsOneWidget);
    expect(find.text(introFirst), findsOneWidget);
    expect(find.text(introSecond), findsOneWidget);
    expect(find.byKey(const Key('venueLeadForm')), findsOneWidget);
    expect(find.byType(Checkbox), findsNothing);
    expect(find.byType(CheckboxListTile), findsNothing);

    final disclosure = find.byType(VenuePrivacyDisclosure);
    await tester.ensureVisible(disclosure);
    _tapVenuePrivacyNotice(tester);
    await tester.pump();
    expect(launched, hasLength(1));
    expect(launched.single.fragment, '/privacy');
    semantics.dispose();
  });

  testWidgets('routed form reconciles real fields with Figma presentation', (
    tester,
  ) async {
    setTestSurface(tester, const Size(1440, 1200));
    await _pumpDirectVenuePage(tester);

    expect(find.byType(TextField), findsNWidgets(9));
    expect(find.byType(BrandedFormTextField), findsNWidgets(9));
    expect(find.byType(BrandedFormDropdown<String>), findsOneWidget);
    expect(find.byType(BrandedFormCheckbox), findsOneWidget);
    expect(find.byType(BrandedFormActionButton), findsNWidgets(2));
    expect(find.byKey(const Key('venueLeadVenueCountField')), findsNothing);
    expect(find.byKey(const Key('venueLeadTwoColumnLayout')), findsOneWidget);
    for (var row = 1; row <= 6; row++) {
      expect(find.byKey(Key('venueLeadDesktopRow$row')), findsOneWidget);
    }
    expect(find.text('Venue’s Name*'), findsOneWidget);
    expect(find.text('Web Address*'), findsOneWidget);
    expect(find.text('First Name*'), findsOneWidget);
    expect(find.text('Last Name*'), findsOneWidget);
    expect(find.text('Role*'), findsOneWidget);
    expect(find.text('Email*'), findsOneWidget);
    expect(find.text('Type of Venue*'), findsNothing);
    expect(find.text('Independent or Part of Chain*'), findsNothing);
    expect(find.text('Venue Capacity*'), findsNothing);
    expect(find.text('Phone Number*'), findsNothing);

    final venueName = tester.widget<TextField>(
      find.byKey(const Key('venueLeadVenueNameField')),
    );
    final firstName = tester.widget<TextField>(
      find.byKey(const Key('venueLeadFirstNameField')),
    );
    final lastName = tester.widget<TextField>(
      find.byKey(const Key('venueLeadLastNameField')),
    );
    expect(venueName.decoration?.hintText, 'Your Venue’s Name');
    expect(firstName.decoration?.hintText, 'Your First Name');
    expect(lastName.decoration?.hintText, 'Your Last Name');
    expect(
      tester.getSize(find.byKey(const Key('venueLeadVenueNameField'))),
      const Size(500, 48),
    );
    expect(
      tester.getSize(find.byKey(const Key('venueLeadVenueTypeField'))),
      const Size(500, 48),
    );
    expect(
      svgAssetName(tester, const Key('venueLeadChainStatusCaret')),
      AppAssets.venueCaretDown,
    );
    expect(
      svgAssetName(tester, const Key('venueLeadSubmitArrow')),
      AppAssets.venueSendArrowUpRight,
    );
    final submitRect = tester.getRect(
      find.byKey(const Key('venueLeadSubmitButton')),
    );
    final booking = find.byKey(const Key('venueLeadBookingButton'));
    final bookingRect = tester.getRect(booking);
    final contentRect = tester.getRect(
      find.byKey(const Key('venuePageContent')),
    );
    expect(submitRect.height, greaterThanOrEqualTo(48));
    expect(bookingRect.size, submitRect.size);
    expect(bookingRect.top, submitRect.top);
    expect(bookingRect.right + 16, submitRect.left);
    expect(bookingRect.left, contentRect.left);
    expect(submitRect.right, contentRect.right);

    setTestSurface(tester, const Size(390, 1000));
    await _pumpDirectVenuePage(tester);
    expect(find.byKey(const Key('venueLeadOneColumnLayout')), findsOneWidget);
    expect(find.byKey(const Key('venueLeadTwoColumnLayout')), findsNothing);
    expect(
      tester.getSize(find.byKey(const Key('venueLeadVenueNameField'))),
      const Size(326, 48),
    );
    expect(
      tester.getSize(find.byKey(const Key('venueLeadSubmitButton'))).width,
      326,
    );
    final mobileSubmit = tester.getRect(
      find.byKey(const Key('venueLeadSubmitButton')),
    );
    expect(tester.getRect(booking).top, mobileSubmit.bottom + 12);
    expect(tester.getSize(booking).width, mobileSubmit.width);

    setTestSurface(tester, const Size(768, 1000));
    await _pumpDirectVenuePage(tester);
    expect(find.byKey(const Key('venueLeadOneColumnLayout')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('booking without a URL announces status and keeps the draft', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final repository = _ControlledVenueLeadRepository();
    setTestSurface(tester, const Size(390, 1000));
    await _pumpDirectVenuePage(tester, repository: repository);

    final name = find.byKey(const Key('venueLeadVenueNameField'));
    final booking = find.byKey(const Key('venueLeadBookingButton'));
    final checkbox = find.byKey(
      const Key('venuePrivacyAcknowledgementCheckbox'),
    );
    await tester.enterText(name, 'Unsaved venue');
    await tester.ensureVisible(checkbox);
    await tester.tap(checkbox);
    await tester.pump();
    await tester.ensureVisible(booking);
    await tester.pumpAndSettle();

    for (final label in [
      'Book a call with the Fun App team',
      'Register for the waitlist now',
    ]) {
      expect(
        find.semantics
            .byLabel(label)
            .evaluate()
            .single
            .getSemanticsData()
            .flagsCollection
            .isButton,
        isTrue,
      );
    }

    await tester.tap(booking);
    await tester.pumpAndSettle();
    const feedback =
        'Call booking is unavailable right now. Please try again later.';
    expect(find.text(feedback), findsOneWidget);
    expect(
      find.semantics
          .byLabel(feedback)
          .evaluate()
          .single
          .getSemanticsData()
          .flagsCollection
          .isLiveRegion,
      isTrue,
    );
    expect(repository.submittedLeads, isEmpty);
    expect(tester.widget<TextField>(name).controller?.text, 'Unsaved venue');
    expect(tester.widget<TextField>(name).decoration?.errorText, isNull);
    expect(
      tester
          .widget<BrandedFormCheckbox>(find.byType(BrandedFormCheckbox))
          .value,
      isTrue,
    );
    semantics.dispose();
  });

  testWidgets('acknowledgement is local, accessible, and link-independent', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final launched = <Uri>[];
    setTestSurface(tester, const Size(390, 1000));
    await _pumpDirectVenuePage(
      tester,
      onPrivacyNoticeLaunch: launched.add,
    );

    final checkbox = find.byKey(
      const Key('venuePrivacyAcknowledgementCheckbox'),
    );
    final row = find.descendant(of: checkbox, matching: find.byType(Row));
    final control = find.descendant(
      of: checkbox,
      matching: find.byType(InkWell),
    );
    expect(tester.getSize(row).height, greaterThan(44));
    expect(
      tester.getTopLeft(control).dy,
      closeTo(tester.getTopLeft(row).dy, 0.01),
    );
    expect(
      tester
          .getSemantics(checkbox)
          .getSemanticsData()
          .flagsCollection
          .isChecked,
      CheckedState.isFalse,
    );
    await tester.ensureVisible(checkbox);
    await tester.tap(checkbox);
    await tester.pump();
    expect(
      tester
          .getSemantics(checkbox)
          .getSemanticsData()
          .flagsCollection
          .isChecked,
      CheckedState.isTrue,
    );

    tester
        .widget<Focus>(
          find.byKey(const Key('venuePrivacyAcknowledgementFocus')),
        )
        .focusNode
        ?.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(
      tester
          .getSemantics(checkbox)
          .getSemanticsData()
          .flagsCollection
          .isChecked,
      CheckedState.isFalse,
    );

    await tester.tap(checkbox);
    await tester.pump();
    _tapVenuePrivacyNotice(tester);
    await tester.pump();
    expect(launched, hasLength(1));
    expect(launched.single.fragment, '/privacy');
    expect(
      tester
          .getSemantics(checkbox)
          .getSemanticsData()
          .flagsCollection
          .isChecked,
      CheckedState.isTrue,
    );
    semantics.dispose();
  });

  testWidgets('chain dropdown preserves conditional count and payload', (
    tester,
  ) async {
    final repository = _ControlledVenueLeadRepository();
    setTestSurface(tester, const Size(390, 1000));
    await _pumpDirectVenuePage(tester, repository: repository);
    final bloc = BlocProvider.of<VenueLeadFormBloc>(
      tester.element(find.byKey(const Key('venueLeadChainStatusMenu'))),
    );

    await tester.ensureVisible(
      find.byKey(const Key('venueLeadChainStatusMenu')),
    );
    await tester.tap(find.byKey(const Key('venueLeadChainStatusMenu')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('venueChainPartOfChainOption')).last,
    );
    await tester.pumpAndSettle();
    expect(
      bloc.state.lead.chainStatus.toNullable()?.getOrCrash(),
      'Part of chain',
    );
    expect(find.byKey(const Key('venueLeadVenueCountField')), findsOneWidget);
    expect(find.text('If chain, number of venues'), findsOneWidget);

    await tester.tap(find.byKey(const Key('venueLeadChainStatusMenu')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('venueChainPartOfChainOption')).last,
    );
    await tester.pumpAndSettle();
    expect(bloc.state.lead.chainStatus.isNone(), isTrue);
    expect(find.byKey(const Key('venueLeadVenueCountField')), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const Key('venueLeadChainStatusMenu')),
        matching: find.text('Independent or Part of Chain'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('venueLeadChainStatusMenu')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('venueChainPartOfChainOption')).last,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('venueLeadVenueCountField')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('venueLeadVenueCountField')),
      '12',
    );

    await tester.tap(find.byKey(const Key('venueLeadChainStatusMenu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('venueChainIndependentOption')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('venueLeadVenueCountField')), findsNothing);

    await _fillRequiredVenuePageFields(tester);
    await _tapVenuePageSubmit(tester);
    expect(repository.submittedLeads, hasLength(1));
    expect(repository.submittedLeads.single.venueCount.isNone(), isTrue);
    expect(
      repository.submittedLeads.single.chainStatus.toNullable()?.getOrCrash(),
      'Independent',
    );
    repository.completeNext(right(unit));
    await tester.pumpAndSettle();
  });

  testWidgets('routed validation expands rows and keeps required semantics', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final repository = _ControlledVenueLeadRepository();
    setTestSurface(tester, const Size(1440, 1200));
    await _pumpDirectVenuePage(tester, repository: repository);

    expect(
      tester
          .getSemantics(find.byKey(const Key('venueLeadVenueNameField')))
          .getSemanticsData()
          .label,
      contains('Venue’s Name (required)'),
    );
    expect(
      tester
          .getSemantics(find.byKey(const Key('venueLeadVenueTypeField')))
          .getSemanticsData()
          .label,
      contains('Type of Venue (optional)'),
    );
    await _tapVenuePageSubmit(tester);
    expect(find.text('Required field'), findsNWidgets(6));
    expect(repository.submittedLeads, isEmpty);
    expect(find.byKey(const Key('venueSuccessContent')), findsNothing);
    expect(
      tester.getSize(find.byKey(const Key('venueLeadVenueNameField'))).height,
      greaterThan(48),
    );
    expect(
      tester.getTopLeft(find.byKey(const Key('venueLeadDesktopRow2'))).dy,
      greaterThan(
        tester.getBottomLeft(find.byKey(const Key('venueLeadDesktopRow1'))).dy,
      ),
    );
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets(
    'acknowledgement does not block or alter pending, failure, or retry',
    (tester) async {
      final repository = _ControlledVenueLeadRepository();
      setTestSurface(tester, const Size(390, 1000));
      await _pumpDirectVenuePage(tester, repository: repository);
      await _fillRequiredVenuePageFields(tester);
      final checkbox = find.byKey(
        const Key('venuePrivacyAcknowledgementCheckbox'),
      );
      await tester.ensureVisible(checkbox);
      await tester.tap(checkbox);
      await tester.pump();

      await _tapVenuePageSubmit(tester);
      expect(repository.submittedLeads, hasLength(1));
      expect(find.byKey(const Key('venueSuccessContent')), findsNothing);
      expect(find.byKey(const Key('venueLeadForm')), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const Key('venueLeadSubmitButton')),
            )
            .onPressed,
        isNull,
      );
      expect(
        find.byKey(const Key('venueLeadSubmissionProgress')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const Key('venueLeadBookingButton')),
            )
            .onPressed,
        isNotNull,
      );
      await tester.tap(find.byKey(const Key('venueLeadSubmitButton')));
      await tester.pump();
      expect(repository.submittedLeads, hasLength(1));

      repository.completeNext(left(const AppFailure.serviceUnavailable()));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('venueLeadSubmissionFailure')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('venueSuccessContent')), findsNothing);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('venueLeadVenueNameField')))
            .controller
            ?.text,
        'Test Venue',
      );

      await tester.ensureVisible(checkbox);
      await tester.tap(checkbox);
      await tester.pump();
      await _tapVenuePageSubmit(tester);
      expect(repository.submittedLeads, hasLength(2));
      expect(repository.submittedLeads[1], repository.submittedLeads[0]);
      repository.completeNext(right(unit));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('venueSuccessContent')), findsOneWidget);
      expect(repository.submittedLeads, hasLength(2));
      expect(
        ModalRoute.of(tester.element(find.byType(VenuePage)))?.settings.name,
        VenueRoute.name,
      );
    },
  );

  testWidgets(
    'Venue shared navigation remains functional after confirmed success',
    (tester) async {
      await _pumpDirectVenuePage(tester);
      await _submitSuccessfulVenuePage(tester);
      expect(find.byKey(const Key('venueSuccessContent')), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('landingHeaderNavigationItem1')),
      );
      await tester.pumpAndSettle();

      expect(find.byType(VenuePage), findsNothing);
      expect(find.byType(LandingPage), findsOneWidget);
      expect(find.byType(MembershipSection), findsOneWidget);
      final scrollable = tester.widget<SingleChildScrollView>(
        find.byKey(const Key('landingPageScrollView')),
      );
      expect(scrollable.controller?.offset, greaterThan(0));
      expect(
        ModalRoute.of(tester.element(find.byType(LandingPage)))?.settings.name,
        LandingRoute.name,
      );
    },
  );

  testWidgets('Venue footer navigation returns to the landing route', (
    tester,
  ) async {
    await _pumpDirectVenuePage(tester);

    final footerMembership = find.byKey(const Key('footerNavigationItem1'));
    await tester.ensureVisible(footerMembership);
    await tester.tap(footerMembership);
    await tester.pumpAndSettle();

    expect(find.byType(VenuePage), findsNothing);
    expect(find.byType(LandingPage), findsOneWidget);
    final scrollable = tester.widget<SingleChildScrollView>(
      find.byKey(const Key('landingPageScrollView')),
    );
    expect(scrollable.controller?.offset, greaterThan(0));
  });

  testWidgets('Venue mobile menu closes before routing to a landing anchor', (
    tester,
  ) async {
    setTestSurface(tester, const Size(390, 844));
    await _pumpDirectVenuePage(tester);

    await tester.tap(find.byKey(const Key('landingMobileMenuButton')));
    await tester.pump();
    expect(find.byKey(const Key('landingMobileMenu')), findsOneWidget);
    await tester.tap(
      find.byKey(const Key('landingMobileMenuNavigationItem2')),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('landingMobileMenu')), findsNothing);
    expect(find.byType(VenuePage), findsNothing);
    expect(find.byType(LandingPage), findsOneWidget);
  });

  testWidgets(
    'confirmed success replaces the form with the complete Figma experience',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await _pumpDirectVenuePage(tester);
      await _submitSuccessfulVenuePage(tester);

      expect(find.byType(LandingHeader), findsOneWidget);
      expect(find.byType(LandingFooter), findsOneWidget);
      expect(find.byKey(const Key('venueSuccessContent')), findsOneWidget);
      expect(find.text('THE FUN APP TEAM'), findsOneWidget);
      expect(find.byKey(const Key('venueLeadForm')), findsNothing);
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(Checkbox), findsNothing);
      expect(find.byKey(const Key('venueLeadSubmitButton')), findsNothing);
      expect(find.text('Form Submitted'), findsNothing);
      expect(find.text('Close'), findsNothing);

      final heading = tester.widget<Text>(
        find.byKey(const Key('venueSuccessHeading')),
      );
      final headingSpan = heading.textSpan! as TextSpan;
      final emphasisSpan = headingSpan.children!.single as TextSpan;
      expect(
        headingSpan.toPlainText(),
        'Thank you for reaching out, we’ll be in touch shortly',
      );
      expect(headingSpan.style?.color, AppColors.warmCharcoal);
      expect(headingSpan.style?.fontStyle, isNot(FontStyle.italic));
      expect(emphasisSpan.style?.color, AppColors.warmOrange);
      expect(emphasisSpan.style?.fontStyle, FontStyle.italic);

      final headingSemantics = tester
          .getSemantics(
            find.byKey(const Key('venueSuccessHeadingSemantics')),
          )
          .getSemanticsData();
      expect(headingSemantics.flagsCollection.isHeader, isTrue);
      expect(
        headingSemantics.label,
        'Thank you for reaching out, we’ll be in touch shortly',
      );
      expect(
        tester
            .widget<Focus>(
              find.byKey(const Key('venueSuccessHeadingFocus')),
            )
            .focusNode
            ?.hasFocus,
        isTrue,
      );

      expect(
        svgAssetName(tester, const Key('venueSuccessEnvelope')),
        AppAssets.footerEnvelope,
      );
      final email = tester.widget<Text>(
        find.byKey(const Key('venueSuccessEmailText')),
      );
      expect(email.data, LandingFooter.contactEmail);
      expect(email.style?.color, AppColors.blueMain);
      expect(email.style?.decoration, TextDecoration.underline);
      expect(
        tester
            .getSemantics(
              find.byKey(const Key('venueSuccessEmailSemantics')),
            )
            .getSemanticsData()
            .flagsCollection
            .isLink,
        isTrue,
      );
      semantics.dispose();
    },
  );

  for (final result in <Either<AppFailure, Unit>>[
    right(unit),
    left(const AppFailure.submissionRejected()),
  ]) {
    testWidgets('stale $result keeps the edited form visible', (
      tester,
    ) async {
      final repository = _ControlledVenueLeadRepository();
      await _pumpDirectVenuePage(tester, repository: repository);
      await _fillRequiredVenuePageFields(tester);
      await _tapVenuePageSubmit(tester);

      await tester.enterText(
        find.byKey(const Key('venueLeadVenueNameField')),
        'Edited Venue',
      );
      repository.completeNext(result);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('venueSuccessContent')), findsNothing);
      expect(find.byKey(const Key('venueLeadForm')), findsOneWidget);
      expect(find.byKey(const Key('venueLeadSubmissionFailure')), findsNothing);
      expect(repository.submittedLeads, hasLength(1));
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('venueLeadVenueNameField')))
            .controller
            ?.text,
        'Edited Venue',
      );
    });
  }

  testWidgets('Back and re-entry create a fresh Venue form lifecycle', (
    tester,
  ) async {
    await _pumpDirectVenuePage(tester);
    await _submitSuccessfulVenuePage(tester);
    expect(find.byKey(const Key('venueSuccessContent')), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(LandingPage), findsOneWidget);

    final cta = find.byKey(const Key('venueCardCta'));
    await tester.ensureVisible(cta);
    await tester.tap(cta);
    await tester.pumpAndSettle();

    expect(find.byType(VenuePage), findsOneWidget);
    expect(find.byKey(const Key('venueLeadForm')), findsOneWidget);
    expect(find.byKey(const Key('venueSuccessContent')), findsNothing);
  });

  testWidgets('Venue shell follows mobile and desktop Figma geometry', (
    tester,
  ) async {
    for (final size in const [Size(390, 844), Size(1440, 1200)]) {
      setTestSurface(tester, size);
      await _pumpDirectVenuePage(tester);

      final wrapper = tester.widget<Padding>(
        find.byKey(const Key('venuePageOuterWrapper')),
      );
      final cardPadding = tester.widget<Padding>(
        find.byKey(const Key('venuePageCardPadding')),
      );
      final card = tester.widget<DecoratedBox>(
        find.byKey(const Key('venuePageCard')),
      );
      final decoration = card.decoration as BoxDecoration;
      final cardRect = tester.getRect(find.byKey(const Key('venuePageCard')));

      expect(decoration.color, AppColors.beigeAccent);
      expect(decoration.borderRadius, BorderRadius.circular(20));
      expect(cardRect.width, size.width - (size.width < 600 ? 32 : 80));
      if (size.width < 600) {
        expect(wrapper.padding, const EdgeInsets.all(16));
        expect(
          cardPadding.padding,
          const EdgeInsets.fromLTRB(16, 80, 16, 80),
        );
        expect(cardRect.width, 358);
        expect(
          svgAssetName(tester, const Key('venuePageEyebrowGlyph')),
          AppAssets.venuePageEyebrowMobile,
        );
      } else {
        expect(
          wrapper.padding,
          const EdgeInsets.fromLTRB(40, 20, 40, 40),
        );
        expect(
          cardPadding.padding,
          const EdgeInsets.fromLTRB(40, 128, 40, 128),
        );
        expect(
          tester.getSize(find.byKey(const Key('venuePageContent'))).width,
          1016,
        );
        expect(
          svgAssetName(tester, const Key('venuePageEyebrowGlyph')),
          AppAssets.heroEyebrowGlyph,
        );
      }
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('Venue success follows mobile and desktop Figma geometry', (
    tester,
  ) async {
    for (final size in const [Size(390, 994), Size(1440, 1000)]) {
      setTestSurface(tester, size);
      await _pumpDirectVenuePage(tester);
      await _submitSuccessfulVenuePage(tester);

      final wrapper = tester.widget<Padding>(
        find.byKey(const Key('venuePageOuterWrapper')),
      );
      final cardPadding = tester.widget<Padding>(
        find.byKey(const Key('venueSuccessCardPadding')),
      );
      final cardRect = tester.getRect(find.byKey(const Key('venuePageCard')));
      final textGroupSize = tester.getSize(
        find.byKey(const Key('venueSuccessTextGroup')),
      );

      expect(cardRect.width, size.width - (size.width < 600 ? 32 : 80));
      if (size.width < 600) {
        expect(wrapper.padding, const EdgeInsets.all(16));
        expect(
          cardPadding.padding,
          const EdgeInsets.symmetric(horizontal: 16, vertical: 80),
        );
        expect(cardRect.width, 358);
        expect(cardRect.height, greaterThanOrEqualTo(332));
        expect(textGroupSize.width, 326);
        expect(
          svgAssetName(tester, const Key('venueSuccessEyebrowGlyph')),
          AppAssets.venuePageEyebrowMobile,
        );
      } else {
        expect(
          wrapper.padding,
          const EdgeInsets.fromLTRB(40, 20, 40, 40),
        );
        expect(
          cardPadding.padding,
          const EdgeInsets.symmetric(horizontal: 40, vertical: 128),
        );
        expect(cardRect.width, 1360);
        expect(cardRect.height, greaterThanOrEqualTo(478));
        expect(textGroupSize.width, 600);
        expect(
          svgAssetName(tester, const Key('venueSuccessEyebrowGlyph')),
          AppAssets.heroEyebrowGlyph,
        );
      }
      expect(tester.takeException(), isNull);
    }
  });

  for (final width in const [320.0, 390.0, 599.0, 600.0, 768.0, 1440.0]) {
    testWidgets('Venue page remains overflow-safe at ${width}px', (
      tester,
    ) async {
      setTestSurface(tester, Size(width, 1000));
      await _pumpDirectVenuePage(tester);

      expect(find.byType(VenuePage), findsOneWidget);
      expect(
        tester.getSize(find.byKey(const Key('venuePageCard'))).width,
        lessThanOrEqualTo(width),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('Venue success remains overflow-safe at ${width}px', (
      tester,
    ) async {
      setTestSurface(tester, Size(width, 1000));
      await _pumpDirectVenuePage(tester);
      await _submitSuccessfulVenuePage(tester);

      expect(find.byKey(const Key('venueSuccessContent')), findsOneWidget);
      expect(
        tester.getSize(find.byKey(const Key('venuePageCard'))).width,
        lessThanOrEqualTo(width),
      );
      await tester.ensureVisible(
        find.byKey(const Key('venueSuccessEmailText')),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Venue page supports two-times text scaling', (tester) async {
    addTearDown(
      tester.binding.platformDispatcher.clearTextScaleFactorTestValue,
    );
    for (final width in const [320.0, 390.0]) {
      setTestSurface(tester, Size(width, 1000));
      tester.binding.platformDispatcher.textScaleFactorTestValue = 2;
      await _pumpDirectVenuePage(tester);

      expect(find.byType(VenuePage), findsOneWidget);
      expect(find.byKey(const Key('venuePageScrollView')), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const Key('venueLeadSubmitButton')),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byKey(const Key('venueLeadSubmitButton'))).right,
        lessThanOrEqualTo(width),
      );
      await _submitSuccessfulVenuePage(tester);
      await tester.ensureVisible(
        find.byKey(const Key('venueSuccessEmailText')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('venueSuccessHeading')), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
    'success copy is localized in every supported non-English locale',
    (
      tester,
    ) async {
      addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);

      for (final example in const [
        (
          locale: Locale('es'),
          eyebrow: 'EL EQUIPO DE FUN APP',
          heading:
              'Gracias por ponerte en contacto, nos pondremos en contacto '
              'pronto',
        ),
        (
          locale: Locale('cy'),
          eyebrow: 'TÎM FUN APP',
          heading: 'Diolch am gysylltu â ni, byddwn mewn cysylltiad yn fuan',
        ),
        (
          locale: Locale('be'),
          eyebrow: 'КАМАНДА FUN APP',
          heading: 'Дзякуй, што звярнуліся да нас, мы хутка звяжамся з вамі',
        ),
      ]) {
        final locale = example.locale;
        tester.binding.platformDispatcher.localesTestValue = [locale];
        await _pumpDirectVenuePage(tester);
        await _submitSuccessfulVenuePage(tester);

        final context = tester.element(
          find.byKey(const Key('venueSuccessContent')),
        );
        expect(Localizations.localeOf(context), locale);
        expect(find.text(example.eyebrow), findsOneWidget);
        final heading = tester.widget<Text>(
          find.byKey(const Key('venueSuccessHeading')),
        );
        expect(
          heading.textSpan?.toPlainText(),
          example.heading,
        );
        expect(tester.takeException(), isNull);
      }
    },
  );
}

Future<void> _pumpApp(
  WidgetTester tester, {
  ValueChanged<Uri>? onPrivacyNoticeLaunch,
}) async {
  await tester.pumpWidget(
    FunAppLandingPageApp(
      createVenueLeadFormBloc: () =>
          VenueLeadFormBloc(const _ImmediateVenueLeadRepository()),
      onPrivacyNoticeLaunch: onPrivacyNoticeLaunch,
    ),
  );
  await tester.pump();
}

Future<void> _pumpDirectVenuePage(
  WidgetTester tester, {
  VenueLeadRepositoryInterface? repository,
  ValueChanged<Uri>? onPrivacyNoticeLaunch,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    FunAppLandingPageApp(
      createVenueLeadFormBloc: () => VenueLeadFormBloc(
        repository ?? const _ImmediateVenueLeadRepository(),
      ),
      onPrivacyNoticeLaunch: onPrivacyNoticeLaunch,
    ),
  );
  await tester.pump();
  unawaited(
    tester.element(find.byType(LandingPage)).router.push(VenueRoute()),
  );
  await tester.pumpAndSettle();
}

Future<void> _fillRequiredVenuePageFields(WidgetTester tester) async {
  for (final entry in <(Key, String)>[
    (const Key('venueLeadVenueNameField'), 'Test Venue'),
    (const Key('venueLeadWebsiteField'), 'venue.example.com'),
    (const Key('venueLeadFirstNameField'), 'Test'),
    (const Key('venueLeadLastNameField'), 'Person'),
    (const Key('venueLeadRoleField'), 'Manager'),
    (const Key('venueLeadEmailField'), 'test@venue.example.com'),
  ]) {
    await tester.enterText(find.byKey(entry.$1), entry.$2);
  }
  await tester.pump();
}

void _tapVenuePrivacyNotice(WidgetTester tester) {
  final text = tester.widget<Text>(
    find.descendant(
      of: find.byKey(const Key('venuePrivacyDisclosure')),
      matching: find.byType(Text),
    ),
  );
  final recognizer = _tapRecognizerIn(text.textSpan!);
  expect(recognizer, isNotNull);
  recognizer!.onTap!();
}

TapGestureRecognizer? _tapRecognizerIn(InlineSpan span) {
  if (span is TextSpan) {
    if (span.recognizer case final TapGestureRecognizer recognizer) {
      return recognizer;
    } else {
      for (final child in span.children ?? const <InlineSpan>[]) {
        final recognizer = _tapRecognizerIn(child);
        if (recognizer != null) {
          return recognizer;
        }
      }
    }
  }
  return null;
}

Future<void> _tapVenuePageSubmit(WidgetTester tester) async {
  final submit = find.byKey(const Key('venueLeadSubmitButton'));
  final scrollView = tester.widget<SingleChildScrollView>(
    find.byKey(const Key('venuePageScrollView')),
  );
  final controller = scrollView.controller!;
  final surfaceHeight =
      tester.view.physicalSize.height / tester.view.devicePixelRatio;
  final centeredOffset =
      controller.offset + tester.getCenter(submit).dy - (surfaceHeight / 2);
  controller.jumpTo(
    centeredOffset.clamp(0, controller.position.maxScrollExtent).toDouble(),
  );
  await tester.pump();
  await tester.pumpAndSettle();
  await tester.tap(submit);
  await tester.pump();
}

Future<void> _submitSuccessfulVenuePage(WidgetTester tester) async {
  await _fillRequiredVenuePageFields(tester);
  await _tapVenuePageSubmit(tester);
  await tester.pumpAndSettle();
}

final class _ImmediateVenueLeadRepository
    implements VenueLeadRepositoryInterface {
  const _ImmediateVenueLeadRepository();

  @override
  Future<Either<AppFailure, Unit>> submitVenueLead(VenueLead lead) async =>
      right(unit);
}

final class _ControlledVenueLeadRepository
    implements VenueLeadRepositoryInterface {
  final submittedLeads = <VenueLead>[];
  final _pendingResults = Queue<Completer<Either<AppFailure, Unit>>>();

  @override
  Future<Either<AppFailure, Unit>> submitVenueLead(VenueLead lead) {
    submittedLeads.add(lead);
    final completer = Completer<Either<AppFailure, Unit>>();
    _pendingResults.add(completer);
    return completer.future;
  }

  void completeNext(Either<AppFailure, Unit> result) {
    _pendingResults.removeFirst().complete(result);
  }
}
