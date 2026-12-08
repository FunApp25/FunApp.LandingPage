import 'dart:async';
import 'dart:ui' show CheckedState, Tristate;

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fun_app_landing_page/application/group_registration/group_registration_form_bloc/group_registration_form_bloc.dart';
import 'package:fun_app_landing_page/domain/group_registration/entities/group_registration.dart';
import 'package:fun_app_landing_page/domain/group_registration/entities/group_registration_receipt.dart';
import 'package:fun_app_landing_page/domain/group_registration/group_registration_failure.dart';
import 'package:fun_app_landing_page/domain/group_registration/group_registration_options.dart';
import 'package:fun_app_landing_page/domain/group_registration/issued_group_invitation_store_interface.dart';
import 'package:fun_app_landing_page/l10n/app_localizations.dart';
import 'package:fun_app_landing_page/presentation/core/app_widget.dart';
import 'package:fun_app_landing_page/presentation/core/theme/app_colors.dart';

import '../../fixtures/group_registration/group_registration_test_support.dart';
import '../landing/landing_test_helpers.dart';

const _viewport = Size(1440, 1200);

void main() {
  group('routes', () {
    testWidgets('/groups renders the standard form with no type selected', (
      tester,
    ) async {
      setTestSurface(tester, _viewport);
      await _pump(tester, '/groups');
      final l10n = lookupAppLocalizations(const Locale('en'));

      expect(find.byKey(const Key('groupRegistrationPage')), findsOneWidget);
      expect(find.text(l10n.groupPageHeading), findsOneWidget);
      for (final label in [
        l10n.groupTypeLabel,
        l10n.groupNameLabel,
        l10n.groupCityLabel,
        l10n.groupFirstNameLabel,
        l10n.groupLastNameLabel,
        l10n.groupRoleLabel,
        l10n.userSignUpEmailLabel,
        l10n.groupMembershipLabel,
        l10n.groupIntendedUsesLabel,
      ]) {
        expect(find.textContaining(label), findsWidgets, reason: label);
      }
      expect(find.text(l10n.groupTypePlaceholder), findsOneWidget);
      expect(
        find.byKey(const Key('groupRegistrationSchoolField')),
        findsNothing,
      );
      expect(find.text(l10n.groupSubmit), findsOneWidget);
    });

    testWidgets('renders the approved registration copy and Figma order', (
      tester,
    ) async {
      setTestSurface(tester, _viewport);
      await _pump(tester, '/societies');

      expect(
        find.text('FUN APP FOR CLUBS, GROUPS & SOCIETIES'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<Text>(find.byKey(const Key('groupRegistrationHeading')))
            .textSpan!
            .toPlainText(),
        'Bring your group to Fun App',
      );
      final intro = tester.widget<Text>(
        find.byKey(const Key('groupRegistrationIntro')),
      );
      expect(
        intro.textSpan!.toPlainText(),
        'Fun App launches in the UK in February ’27. Register your club, group '
        "or society now and we'll help you arrange and promote your socials, "
        'reach new members and enjoy a warm welcome at food, drink and '
        'nightlife venues nearby. All at ZERO cost.',
      );
      final zero = (intro.textSpan! as TextSpan).children!
          .whereType<TextSpan>()
          .singleWhere((span) => span.text == 'ZERO');
      expect(zero.style!.fontWeight, FontWeight.w800);
      expect(find.text('Register your group'), findsOneWidget);
      expect(
        find.text('Book a call with the Fun App team'),
        findsOneWidget,
      );
      Color? fill(String key) => tester
          .widget<FilledButton>(find.byKey(Key(key)))
          .style!
          .backgroundColor!
          .resolve({});
      expect(fill('groupRegistrationBookingButton'), AppColors.lightForeground);
      expect(fill('groupRegistrationSubmitButton'), AppColors.blueMain);

      // Figma pairs Type|Name, City|University, First|Last, Role|Email.
      Offset at(String name) => tester.getTopLeft(_field(name));
      expect(at('City').dy, at('School').dy);
      expect(at('City').dx, lessThan(at('School').dx));
      expect(at('Name').dy, at('Type').dy);
      expect(at('FirstName').dy, greaterThan(at('City').dy));
      expect(at('FirstName').dy, at('LastName').dy);
      expect(at('Role').dy, at('Email').dy);
    });

    testWidgets('intended uses form one column inside a white panel', (
      tester,
    ) async {
      setTestSurface(tester, _viewport);
      await _pump(tester, '/groups');

      final panel = find.byKey(const Key('groupRegistrationIntendedUsesPanel'));
      final uses = [
        for (final use in GroupIntendedUse.values)
          find.byKey(Key('groupUse-${use.name}')),
      ];
      for (final use in uses) {
        expect(
          find.descendant(of: panel, matching: use),
          findsOneWidget,
        );
      }
      expect(
        {for (final use in uses) tester.getTopLeft(use).dx}.length,
        1,
      );
      expect(
        [for (final use in uses) tester.getTopLeft(use).dy],
        orderedEquals(
          [
            for (final use in uses) tester.getTopLeft(use).dy,
          ]..sort(),
        ),
      );
      expect(
        tester.getSize(panel).width,
        tester.getSize(find.byKey(const Key('groupRegistrationForm'))).width,
      );
    });

    testWidgets('the landing Groups card CTA opens /groups', (tester) async {
      setTestSurface(tester, _viewport);
      await _pump(tester, '/');
      final l10n = lookupAppLocalizations(const Locale('en'));

      expect(find.text(l10n.landingGroupsCta), findsOneWidget);
      final cta = find.byKey(const Key('groupsCardCta'));
      await _reveal(tester, cta);
      await tester.tap(cta);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('groupRegistrationPage')), findsOneWidget);
      expect(find.text(l10n.groupTypePlaceholder), findsOneWidget);
    });

    for (final (width, viaMenu) in [(1440.0, false), (390.0, true)]) {
      testWidgets(
        'FOR GROUPS in the landing header scrolls to the section and its CTA opens /groups at $width',
        (
          tester,
        ) async {
          setTestSurface(tester, Size(width, 1000));
          await _pump(tester, '/');
          final l10n = lookupAppLocalizations(const Locale('en'));

          if (viaMenu) {
            await tester.tap(find.byKey(const Key('landingMobileMenuButton')));
            await tester.pumpAndSettle();
            await tester.tap(find.text(l10n.landingHeaderForGroups));
          } else {
            await tester.tap(
              find.byKey(const Key('landingHeaderNavigationItem4')),
            );
          }
          await tester.pumpAndSettle();

          expect(find.byKey(const Key('groupRegistrationPage')), findsNothing);
          final cta = find.byKey(const Key('groupsCardCta'));
          await tester.ensureVisible(cta);
          await tester.tap(cta);
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('groupRegistrationPage')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('groupRegistrationSchoolField')),
            findsNothing,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      '/societies preselects University society and asks for a school',
      (
        tester,
      ) async {
        setTestSurface(tester, _viewport);
        await _pump(tester, '/societies');
        final l10n = lookupAppLocalizations(const Locale('en'));

        expect(find.text(l10n.groupTypeUniversitySociety), findsOneWidget);
        expect(find.text(l10n.groupTypePlaceholder), findsNothing);
        expect(
          find.byKey(const Key('groupRegistrationSchoolField')),
          findsOneWidget,
        );
        expect(find.textContaining(l10n.groupSchoolLabel), findsOneWidget);
      },
    );

    testWidgets(
      'the school is only for a University society and is dropped otherwise',
      (
        tester,
      ) async {
        setTestSurface(tester, _viewport);
        final repository = FakeGroupRepository();
        await _pump(tester, '/societies', repository: repository);
        await _enter(tester, 'School', 'Synthetic University');
        await _selectType(tester, GroupType.sportsClub);

        expect(
          find.byKey(const Key('groupRegistrationSchoolField')),
          findsNothing,
        );
        await _fillRequired(tester);
        await _submit(tester);

        expect(repository.calls.single.registration.school.isNone(), isTrue);
      },
    );
  });

  group('validation', () {
    testWidgets(
      'requires every required field, focuses the first, sends nothing',
      (
        tester,
      ) async {
        setTestSurface(tester, _viewport);
        final repository = FakeGroupRepository();
        await _pump(tester, '/societies', repository: repository);
        final l10n = lookupAppLocalizations(const Locale('en'));
        await _submit(tester);

        expect(repository.calls, isEmpty);
        // Group name, school, first name, last name, role and email.
        expect(find.text(l10n.userSignUpValidationRequired), findsNWidgets(6));
        expect(
          _focusNode(tester, 'Name').hasPrimaryFocus,
          isTrue,
          reason: 'focus moves to the first invalid field',
        );
      },
    );

    testWidgets('an unselected type is a visible required error', (
      tester,
    ) async {
      setTestSurface(tester, _viewport);
      final repository = FakeGroupRepository();
      await _pump(tester, '/groups', repository: repository);
      await _fillRequired(tester, selectType: false);
      await _submit(tester);

      expect(repository.calls, isEmpty);
      expect(
        find.text(
          lookupAppLocalizations(const Locale('en'))
              .userSignUpValidationRequired,
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'rejects an invalid email, over-long values and multi-line input',
      (
        tester,
      ) async {
        setTestSurface(tester, _viewport);
        final repository = FakeGroupRepository();
        await _pump(tester, '/groups', repository: repository);
        final l10n = lookupAppLocalizations(const Locale('en'));
        await _fillRequired(tester);
        await _enter(tester, 'Email', 'not-an-email');
        await _enter(tester, 'Name', 'g' * 121);
        await _enter(tester, 'City', 'c' * 257);
        await _submit(tester);

        expect(repository.calls, isEmpty);
        expect(find.text(l10n.userSignUpValidationEmail), findsOneWidget);
        expect(find.text(l10n.validationMaxLength(120)), findsOneWidget);
        expect(find.text(l10n.validationMaxLength(256)), findsOneWidget);
      },
    );
  });

  group('submission', () {
    testWidgets('sends the canonical request values for a society', (
      tester,
    ) async {
      setTestSurface(tester, _viewport);
      final repository = FakeGroupRepository();
      await _pump(tester, '/societies', repository: repository);
      await _fillRequired(tester, selectType: false);
      await _enter(tester, 'School', 'Synthetic University');
      await _enter(tester, 'City', 'Leeds');
      await _selectMembership(
        tester,
        ApproximateMembership.hundredToFiveHundred,
      );
      await _toggle(tester, 'groupUse-venueDiscounts');
      await _toggle(tester, 'groupUse-runEvents');
      await _toggle(tester, 'marketingConsent-group');
      await _submit(tester);

      final call = repository.calls.single;
      final registration = call.registration;
      expect(call.submissionId, 'submission-1');
      expect(registration.typeOfGroup, some(GroupType.universitySociety));
      expect(registration.groupName.getOrCrash(), 'Synthetic Hiking Club');
      expect(
        registration.school.map((s) => s.getOrCrash()),
        some('Synthetic University'),
      );
      expect(registration.city.map((c) => c.getOrCrash()), some('Leeds'));
      expect(
        registration.approximateMembers,
        some(ApproximateMembership.hundredToFiveHundred),
      );
      expect(registration.intendedUses, {
        GroupIntendedUse.runEvents,
        GroupIntendedUse.venueDiscounts,
      });
      expect(registration.marketingConsent, isTrue);
    });

    testWidgets(
      'marketing consent stays optional and is sent as false when unticked',
      (
        tester,
      ) async {
        setTestSurface(tester, _viewport);
        final repository = FakeGroupRepository();
        await _pump(tester, '/groups', repository: repository);
        await _fillRequired(tester);
        await _submit(tester);

        expect(repository.calls.single.registration.marketingConsent, isFalse);
        expect(repository.calls.single.registration.city.isNone(), isTrue);
        expect(repository.calls.single.registration.intendedUses, isEmpty);
      },
    );

    testWidgets(
      'shows progress and blocks a second submission while in flight',
      (
        tester,
      ) async {
        setTestSurface(tester, _viewport);
        final gate = Completer<void>();
        final repository = _GatedRepository(gate.future);
        await _pump(tester, '/groups', repository: repository);
        await _fillRequired(tester);
        await _submit(tester, settle: false);
        await tester.pump();

        expect(
          find.byKey(const Key('groupRegistrationSubmissionProgress')),
          findsOneWidget,
        );
        expect(
          tester
              .widget<FilledButton>(
                find.byKey(const Key('groupRegistrationSubmitButton')),
              )
              .onPressed,
          isNull,
        );
        gate.complete();
        await tester.pumpAndSettle();
        expect(repository.calls, hasLength(1));
      },
    );

    for (final (failure, messageOf)
        in <
          (
            GroupRegistrationFailure,
            String Function(AppLocalizations),
          )
        >[
          (
            const GroupRegistrationFailure.submissionRejected(),
            (l) => l.groupSubmissionRejected,
          ),
          (
            const GroupRegistrationFailure.submissionConflict(),
            (l) => l.groupSubmissionConflict,
          ),
          (
            const GroupRegistrationFailure.rateLimited(),
            (l) => l.groupSubmissionRateLimited,
          ),
          (
            const GroupRegistrationFailure.serviceUnavailable(),
            (l) => l.groupSubmissionFailure,
          ),
          (
            const GroupRegistrationFailure.unexpected(),
            (l) => l.groupSubmissionFailure,
          ),
        ]) {
      testWidgets(
        '${failure.runtimeType} keeps the draft; retry reuses the ID',
        (
          tester,
        ) async {
          setTestSurface(tester, _viewport);
          final repository = FakeGroupRepository(
            results: [left(failure), right(receipt())],
          );
          await _pump(tester, '/groups', repository: repository);
          await _fillRequired(tester);
          await _submit(tester);

          final l10n = lookupAppLocalizations(const Locale('en'));
          expect(find.text(messageOf(l10n)), findsOneWidget);
          expect(_controllerText(tester, 'Name'), 'Synthetic Hiking Club');

          await _submit(tester);

          expect(
            repository.calls.map((c) => c.submissionId),
            ['submission-1', 'submission-1'],
          );
          expect(
            find.byKey(const Key('groupRegistrationSuccess')),
            findsOneWidget,
          );
        },
      );
    }

    testWidgets(
      'a refused group name is reported on the name field and focused',
      (
        tester,
      ) async {
        setTestSurface(tester, _viewport);
        final repository = FakeGroupRepository(
          results: [
            left(const GroupRegistrationFailure.groupNameNotAllowed()),
            right(receipt()),
          ],
        );
        await _pump(tester, '/groups', repository: repository);
        await _fillRequired(tester);
        await _submit(tester);
        final l10n = lookupAppLocalizations(const Locale('en'));

        expect(find.text(l10n.groupNameNotAllowed), findsOneWidget);
        expect(
          find.byKey(const Key('groupRegistrationSubmissionFailure')),
          findsNothing,
        );
        expect(_focusNode(tester, 'Name').hasPrimaryFocus, isTrue);

        await _enter(tester, 'Name', 'A Better Name');
        expect(find.text(l10n.groupNameNotAllowed), findsNothing);
        await _submit(tester);

        expect(
          repository.calls.map((c) => c.submissionId).toSet(),
          {'submission-1'},
          reason: 'nothing was stored, so the same submission is corrected',
        );
      },
    );
  });

  group('thank-you page', () {
    testWidgets(
      'complete: shows the member invitation link',
      (
        tester,
      ) async {
        setTestSurface(tester, _viewport);
        await _pump(tester, '/groups');
        await _fillRequired(tester);
        await _submit(tester);
        final l10n = lookupAppLocalizations(const Locale('en'));

        expect(
          tester
              .widget<Text>(
                find.byKey(const Key('groupRegistrationSuccessHeading')),
              )
              .textSpan!
              .toPlainText(),
          l10n.groupSuccessHeading,
        );
        expect(find.text(l10n.groupSuccessBody), findsOneWidget);
        expect(
          tester
              .widget<SelectableText>(
                find.byKey(const Key('groupInvitationLink')),
              )
              .data,
          'https://funapp.world/#/here-and-now?group=$validCode',
        );
        expect(find.text(l10n.groupSuccessNamePending), findsOneWidget);
        expect(find.text(l10n.groupSuccessPendingBody), findsNothing);
        expect(
          find.byKey(const Key('groupRegistrationEmailText')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'pending: is honest about confirmation but still offers the working link',
      (
        tester,
      ) async {
        setTestSurface(tester, _viewport);
        final pendingRepository = FakeGroupRepository(
          results: [
            right(receipt(synchronization: GroupSynchronization.pending)),
          ],
        );
        await _pump(tester, '/groups', repository: pendingRepository);
        await _fillRequired(tester);
        await _submit(tester);
        final l10n = lookupAppLocalizations(const Locale('en'));

        // The link exists, the organiser's details are NOT claimed received,
        // and the next action is to email the team.
        expect(l10n.groupSuccessPendingBody, contains('has been created'));
        expect(l10n.groupSuccessPendingBody, contains("haven't been able"));
        expect(l10n.groupSuccessPendingBody, contains('email us'));
        expect(l10n.groupSuccessPendingHeading, isNot(contains('saved')));
        expect(l10n.groupSuccessPendingBody, isNot(contains('saved')));
        // No retry control and no automatic replay: the one attempt stays one.
        expect(find.textContaining('Try again'), findsNothing);
        expect(find.byType(FilledButton), findsOneWidget);
        expect(
          find.byKey(const Key('groupInvitationCopyButton')),
          findsOneWidget,
        );
        await tester.pump(const Duration(seconds: 30));
        expect(pendingRepository.calls, hasLength(1));

        expect(find.text(l10n.groupSuccessPendingBody), findsOneWidget);
        expect(find.text(l10n.groupSuccessBody), findsNothing);
        expect(
          tester
              .widget<Text>(
                find.byKey(const Key('groupRegistrationSuccessHeading')),
              )
              .textSpan!
              .toPlainText(),
          l10n.groupSuccessPendingHeading,
        );
        expect(find.byKey(const Key('groupInvitationLink')), findsOneWidget);
        expect(
          find.byKey(const Key('groupRegistrationEmailText')),
          findsOneWidget,
        );
        expect(find.textContaining('confirmed'), findsNothing);
      },
    );

    testWidgets(
      'puts the link beside the copy button on desktop, stacked on mobile',
      (
        tester,
      ) async {
        for (final (width, beside) in [(1440.0, true), (390.0, false)]) {
          setTestSurface(tester, Size(width, 1200));
          await _pump(tester, '/groups');
          await _fillRequired(tester);
          await _submit(tester);
          final pill = find.byKey(const Key('groupInvitationLinkPill'));
          final button = find.byKey(const Key('groupInvitationCopyButton'));

          if (beside) {
            expect(
              tester.getTopRight(pill).dx,
              lessThan(tester.getTopLeft(button).dx),
            );
            expect(
              tester.getCenter(pill).dy,
              closeTo(tester.getCenter(button).dy, 1),
            );
          } else {
            expect(
              tester.getBottomLeft(pill).dy,
              lessThan(tester.getTopLeft(button).dy),
            );
            expect(tester.getSize(button).width, tester.getSize(pill).width);
          }
          await tester.pumpWidget(const SizedBox.shrink());
        }
      },
    );

    testWidgets('uses the approved heading', (tester) async {
      setTestSurface(tester, _viewport);
      await _pump(tester, '/groups');
      await _fillRequired(tester);
      await _submit(tester);

      expect(
        tester
            .widget<Text>(
              find.byKey(const Key('groupRegistrationSuccessHeading')),
            )
            .textSpan!
            .toPlainText(),
        "Thank you, you're on the list!",
      );
    });

    for (final (width, sideBySide) in [(1440.0, true), (390.0, false)]) {
      testWidgets('shows the approved success copy at $width', (tester) async {
        setTestSurface(tester, Size(width, 1200));
        final copied = _mockClipboard(tester);
        await _pump(tester, '/groups');
        await _fillRequired(tester);
        await _submit(tester);

        expect(find.text('THE FUN APP TEAM'), findsOneWidget);
        expect(
          find.text(
            "We'll be in touch shortly. In the meantime, invite your members "
            "to join Fun App for free with your group's own link.",
          ),
          findsOneWidget,
        );
        expect(
          find.text(
            'Share it in your group chat, newsletter or socials. Members who '
            'join through it are linked to your group.',
          ),
          findsOneWidget,
        );
        expect(find.text("Copy your members' link"), findsOneWidget);

        final link = tester.getRect(
          find.byKey(const Key('groupInvitationLinkPill')),
        );
        final button = tester.getRect(
          find.byKey(const Key('groupInvitationCopyButton')),
        );
        if (sideBySide) {
          expect(link.center.dy, closeTo(button.center.dy, 1));
          expect(button.left - link.right, 8);
          expect(button.width, 272);
        } else {
          expect(button.top, greaterThan(link.bottom));
          expect(button.left, link.left);
          expect(button.width, link.width);
        }

        await _reveal(
          tester,
          find.byKey(const Key('groupInvitationCopyButton')),
        );
        await tester.tap(find.byKey(const Key('groupInvitationCopyButton')));
        await tester.pumpAndSettle();
        expect(copied.single, endsWith('?group=$validCode'));
        expect(find.text('Link copied!'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('copies exactly the link and announces it', (tester) async {
      setTestSurface(tester, _viewport);
      final semantics = tester.ensureSemantics();
      final copied = _mockClipboard(tester);
      await _pump(tester, '/groups');
      await _fillRequired(tester);
      await _submit(tester);
      final l10n = lookupAppLocalizations(const Locale('en'));

      expect(find.text(l10n.groupInvitationCopied), findsNothing);
      await _reveal(tester, find.byKey(const Key('groupInvitationCopyButton')));
      await tester.tap(find.byKey(const Key('groupInvitationCopyButton')));
      await tester.pumpAndSettle();

      expect(copied, ['https://funapp.world/#/here-and-now?group=$validCode']);
      final status = find.byKey(const Key('groupInvitationCopyStatus'));
      expect(find.text(l10n.groupInvitationCopied), findsOneWidget);
      expect(
        tester
            .getSemantics(status)
            .getSemanticsData()
            .flagsCollection
            .isLiveRegion,
        isTrue,
      );
      semantics.dispose();
    });

    testWidgets('reports a clipboard failure without claiming success', (
      tester,
    ) async {
      setTestSurface(tester, _viewport);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async => call.method == 'Clipboard.setData'
            ? throw PlatformException(code: 'denied')
            : null,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await _pump(tester, '/groups');
      await _fillRequired(tester);
      await _submit(tester);
      await _reveal(tester, find.byKey(const Key('groupInvitationCopyButton')));
      await tester.tap(find.byKey(const Key('groupInvitationCopyButton')));
      await tester.pumpAndSettle();
      final l10n = lookupAppLocalizations(const Locale('en'));

      expect(find.text(l10n.groupInvitationCopyFailed), findsOneWidget);
      expect(find.text(l10n.groupInvitationCopied), findsNothing);
    });

    testWidgets('moves focus to the success heading', (tester) async {
      setTestSurface(tester, _viewport);
      final semantics = tester.ensureSemantics();
      await _pump(tester, '/groups');
      await _fillRequired(tester);
      await _submit(tester);

      final heading = tester.getSemantics(
        find.byKey(const Key('groupRegistrationSuccessHeadingSemantics')),
      );
      final data = heading.getSemanticsData();
      expect(data.flagsCollection.isHeader, isTrue);
      expect(data.flagsCollection.isLiveRegion, isTrue);
      expect(
        data.flagsCollection.isFocused,
        Tristate.isTrue,
      );
      semantics.dispose();
    });
  });

  group('page headings', () {
    for (final route in ['/groups', '/societies']) {
      testWidgets('$route has one level-one heading before and after '
          'registration', (tester) async {
        setTestSurface(tester, _viewport);
        final semantics = tester.ensureSemantics();
        await _pump(tester, route);

        expect(_levelOneHeadings(tester), ['Bring your group to Fun App']);

        await _fillRequired(tester);
        await _submit(tester);

        expect(
          _levelOneHeadings(tester),
          hasLength(1),
          reason: 'the success view replaces the introduction heading',
        );
        expect(
          tester
              .getSemantics(
                find.byKey(
                  const Key('groupRegistrationSuccessHeadingSemantics'),
                ),
              )
              .getSemanticsData()
              .headingLevel,
          1,
        );
        semantics.dispose();
      });
    }
  });

  group('optional membership', () {
    testWidgets('offers exactly the seven HubSpot options', (tester) async {
      setTestSurface(tester, _viewport);
      await _pump(tester, '/groups');
      final field = find.byKey(const Key('groupRegistrationMembershipField'));
      await _reveal(tester, field);
      await tester.tap(field);
      await tester.pumpAndSettle();

      for (final value in ApproximateMembership.values) {
        final option = find.byKey(
          Key('groupRegistrationMembership-${value.name}'),
        );
        expect(option, findsWidgets, reason: value.value);
        expect(
          find.descendant(of: option.last, matching: find.text(value.value)),
          findsOneWidget,
          reason: value.value,
        );
      }
      expect(ApproximateMembership.values, hasLength(7));
    });

    testWidgets('can be cleared after it was chosen', (tester) async {
      setTestSurface(tester, _viewport);
      final repository = FakeGroupRepository();
      await _pump(tester, '/groups', repository: repository);
      await _fillRequired(tester);
      await _selectMembership(tester, ApproximateMembership.oneToFive);
      await _clearMembership(tester);
      await _submit(tester);

      expect(
        repository.calls.single.registration.approximateMembers.isNone(),
        isTrue,
      );
    });
  });

  group('actions', () {
    testWidgets(
      'offers the call-booking action beside the primary submit on desktop',
      (
        tester,
      ) async {
        setTestSurface(tester, _viewport);
        await _pump(tester, '/groups');
        final booking = find.byKey(const Key('groupRegistrationBookingButton'));
        final submit = find.byKey(const Key('groupRegistrationSubmitButton'));
        await _reveal(tester, submit);

        expect(booking, findsOneWidget);
        expect(
          tester.getTopLeft(booking).dy,
          closeTo(tester.getTopLeft(submit).dy, 0.5),
        );
        expect(
          tester.getTopLeft(booking).dx,
          lessThan(tester.getTopLeft(submit).dx),
        );
      },
    );

    testWidgets('stacks the actions with the primary first on mobile', (
      tester,
    ) async {
      setTestSurface(tester, const Size(390, 1200));
      await _pump(tester, '/groups');
      final booking = find.byKey(const Key('groupRegistrationBookingButton'));
      final submit = find.byKey(const Key('groupRegistrationSubmitButton'));
      await _reveal(tester, submit);

      expect(
        tester.getTopLeft(submit).dy,
        lessThan(tester.getTopLeft(booking).dy),
      );
      expect(tester.getSize(submit).width, tester.getSize(booking).width);
    });
  });

  group('invitation recovery after a same-tab reload', () {
    testWidgets('remembers an issued invitation and restores it on reload', (
      tester,
    ) async {
      setTestSurface(tester, _viewport);
      final store = _MemoryStore();
      await _pump(tester, '/groups', store: store);
      await _fillRequired(tester);
      await _submit(tester);

      expect(store.value?.referralCode, validCode);
      expect(store.value?.synchronization, GroupSynchronization.complete);

      // A reload builds a fresh route and BLoC against the same tab storage.
      await tester.pumpWidget(const SizedBox.shrink());
      await _pump(tester, '/groups', store: store);

      expect(find.byKey(const Key('groupRegistrationSuccess')), findsOneWidget);
      expect(
        tester
            .widget<SelectableText>(
              find.byKey(const Key('groupInvitationLink')),
            )
            .data,
        'https://funapp.world/#/here-and-now?group=$validCode',
      );
    });

    testWidgets(
      'a restored pending registration is still reported as pending',
      (
        tester,
      ) async {
        setTestSurface(tester, _viewport);
        final store = _MemoryStore()
          ..value = receipt(synchronization: GroupSynchronization.pending);
        await _pump(tester, '/societies', store: store);

        expect(
          find.text(
            lookupAppLocalizations(const Locale('en')).groupSuccessPendingBody,
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('stores nothing when the registration fails', (tester) async {
      setTestSurface(tester, _viewport);
      final store = _MemoryStore();
      await _pump(
        tester,
        '/groups',
        store: store,
        repository: FakeGroupRepository(
          results: [left(const GroupRegistrationFailure.serviceUnavailable())],
        ),
      );
      await _fillRequired(tester);
      await _submit(tester);

      expect(store.value, isNull);
    });

    testWidgets(
      'registering another group forgets the invitation and shows a fresh form',
      (
        tester,
      ) async {
        setTestSurface(tester, _viewport);
        final store = _MemoryStore();
        final repository = FakeGroupRepository();
        await _pump(tester, '/societies', store: store, repository: repository);
        await _fillRequired(tester, selectType: false);
        await _enter(tester, 'School', 'Synthetic University');
        await _submit(tester);
        await _reveal(
          tester,
          find.byKey(const Key('groupRegistrationAnotherButton')),
        );
        await tester.tap(
          find.byKey(const Key('groupRegistrationAnotherButton')),
        );
        await tester.pumpAndSettle();

        expect(store.value, isNull);
        expect(find.byKey(const Key('groupRegistrationSuccess')), findsNothing);
        expect(_controllerText(tester, 'Name'), isEmpty);
        expect(
          find.byKey(const Key('groupRegistrationSchoolField')),
          findsOneWidget,
          reason: 'the society route keeps its preselected type',
        );
        await _fillRequired(tester, selectType: false);
        await _enter(tester, 'School', 'Synthetic University');
        await _submit(tester);
        expect(
          repository.calls.map((c) => c.submissionId).toSet(),
          hasLength(2),
          reason: 'a new registration is a new logical submission',
        );
      },
    );
  });

  group('accessible interactions', () {
    testWidgets(
      'intended uses are keyboard-operable checkboxes in a labelled group',
      (
        tester,
      ) async {
        setTestSurface(tester, _viewport);
        final semantics = tester.ensureSemantics();
        await _pump(tester, '/groups');
        final l10n = lookupAppLocalizations(const Locale('en'));
        const key = Key('groupUse-findNewMembers');
        await tester.ensureVisible(find.byKey(key));

        expect(
          tester
              .getSemantics(
                find.byKey(const Key('groupRegistrationIntendedUses')),
              )
              .label,
          contains(l10n.groupIntendedUsesLabel),
        );
        CheckedState checked() => tester
            .getSemantics(find.byKey(key))
            .getSemanticsData()
            .flagsCollection
            .isChecked;
        expect(checked(), CheckedState.isFalse);

        tester
            .widget<Focus>(
              find.byKey(const Key('groupUseFocus-findNewMembers')),
            )
            .focusNode!
            .requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pump();
        expect(checked(), CheckedState.isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(checked(), CheckedState.isFalse);
        semantics.dispose();
      },
    );

    testWidgets('required and optional fields are announced as such', (
      tester,
    ) async {
      setTestSurface(tester, _viewport);
      final semantics = tester.ensureSemantics();
      await _pump(tester, '/groups');
      final l10n = lookupAppLocalizations(const Locale('en'));

      String label(String name) =>
          tester.getSemantics(_field(name)).getSemanticsData().label;
      expect(
        label('Name'),
        contains(l10n.userSignUpRequiredFieldSemantics(l10n.groupNameLabel)),
      );
      expect(
        label('City'),
        contains(l10n.userSignUpOptionalFieldSemantics(l10n.groupCityLabel)),
      );
      semantics.dispose();
    });

    testWidgets('text fields advance with the keyboard action in form order', (
      tester,
    ) async {
      setTestSurface(tester, _viewport);
      await _pump(tester, '/groups');
      await tester.ensureVisible(
        find.byKey(const Key('groupRegistrationNameField')),
      );
      await tester.tap(find.byKey(const Key('groupRegistrationNameField')));
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pump();

      expect(_focusNode(tester, 'City').hasPrimaryFocus, isTrue);
    });
  });

  group('responsive and localized rendering', () {
    for (final width in [320.0, 390.0, 900.0, 1440.0]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets(
          'form and both success states fit at $width px, ${scale}x text',
          (
            tester,
          ) async {
            setTestSurface(tester, Size(width, 1200));
            tester.platformDispatcher.textScaleFactorTestValue = scale;
            addTearDown(
              tester.platformDispatcher.clearTextScaleFactorTestValue,
            );
            await _pump(tester, '/societies');
            expect(tester.takeException(), isNull);
            await _fillRequired(tester, selectType: false);
            await _enter(tester, 'School', 'Synthetic University');
            await _submit(tester);

            expect(
              find.byKey(const Key('groupRegistrationSuccess')),
              findsOneWidget,
            );
            expect(tester.takeException(), isNull);
          },
        );

        testWidgets('pending success fits at $width px, ${scale}x text', (
          tester,
        ) async {
          setTestSurface(tester, Size(width, 1200));
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await _pump(
            tester,
            '/groups',
            repository: FakeGroupRepository(
              results: [
                right(receipt(synchronization: GroupSynchronization.pending)),
              ],
            ),
          );
          await _fillRequired(tester);
          await _submit(tester);

          expect(find.byKey(const Key('groupInvitationLink')), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }

    for (final locale in AppLocalizations.supportedLocales) {
      testWidgets('renders and completes in ${locale.languageCode}', (
        tester,
      ) async {
        setTestSurface(tester, const Size(390, 1200));
        await _pump(tester, '/societies', locale: locale);
        final l10n = lookupAppLocalizations(locale);

        expect(find.text(l10n.groupPageHeading), findsOneWidget);
        await _fillRequired(tester, selectType: false);
        await _enter(tester, 'School', 'Synthetic University');
        await _submit(tester);

        expect(find.text(l10n.groupSuccessBody), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}

Future<void> _pump(
  WidgetTester tester,
  String route, {
  FakeGroupRepository? repository,
  IssuedGroupInvitationStoreInterface? store,
  Locale locale = const Locale('en'),
}) async {
  final groups = repository ?? FakeGroupRepository();
  var ids = 0;
  tester.binding.platformDispatcher.defaultRouteNameTestValue = route;
  tester.binding.platformDispatcher.localesTestValue = [locale];
  addTearDown(tester.binding.platformDispatcher.clearDefaultRouteNameTestValue);
  addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);
  await tester.pumpWidget(
    FunAppLandingPageApp(
      createGroupRegistrationFormBloc: (type) => GroupRegistrationFormBloc(
        groups,
        initialTypeOfGroup: type,
        generateSubmissionId: () => 'submission-${++ids}',
        store: store,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _reveal(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

Finder _field(String name) => find.byKey(Key('groupRegistration${name}Field'));

TextEditingController _controller(WidgetTester tester, String name) => tester
    .widget<EditableText>(
      find.descendant(of: _field(name), matching: find.byType(EditableText)),
    )
    .controller;

String _controllerText(WidgetTester tester, String name) =>
    _controller(tester, name).text;

FocusNode _focusNode(WidgetTester tester, String name) => tester
    .widget<EditableText>(
      find.descendant(of: _field(name), matching: find.byType(EditableText)),
    )
    .focusNode;

Future<void> _enter(WidgetTester tester, String name, String value) async {
  await _reveal(tester, _field(name));
  await tester.enterText(_field(name), value);
  await tester.pump();
}

Future<void> _selectType(WidgetTester tester, GroupType type) async {
  final field = find.byKey(const Key('groupRegistrationTypeField'));
  await _reveal(tester, field);
  await tester.tap(field);
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(
      of: find.byKey(Key('groupRegistrationType-${type.name}')).last,
      matching: find.byType(Text),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _selectMembership(
  WidgetTester tester,
  ApproximateMembership value,
) async {
  final field = find.byKey(const Key('groupRegistrationMembershipField'));
  await _reveal(tester, field);
  await tester.tap(field);
  await tester.pumpAndSettle();
  await tester.tapAt(
    tester.getCenter(
      find.byKey(Key('groupRegistrationMembership-${value.name}')).last,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _clearMembership(WidgetTester tester) async {
  final field = find.byKey(const Key('groupRegistrationMembershipField'));
  await _reveal(tester, field);
  await tester.tap(field);
  await tester.pumpAndSettle();
  // Seven options make the popup scrollable; scroll back to its first entry.
  await tester.drag(find.byType(Scrollable).last, const Offset(0, 400));
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(
      of: find.byKey(const Key('groupRegistrationMembershipClear')).last,
      matching: find.byType(Text),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _toggle(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  await _reveal(tester, finder);
  await tester.tap(finder);
  await tester.pump();
}

Future<void> _fillRequired(
  WidgetTester tester, {
  bool selectType = true,
}) async {
  if (selectType) {
    await _selectType(tester, GroupType.sportsClub);
  }
  await _enter(tester, 'Name', 'Synthetic Hiking Club');
  await _enter(tester, 'FirstName', 'Alex');
  await _enter(tester, 'LastName', 'Morgan');
  await _enter(tester, 'Role', 'Chair');
  await _enter(tester, 'Email', 'organiser@example.com');
}

Future<void> _submit(WidgetTester tester, {bool settle = true}) async {
  final button = find.byKey(const Key('groupRegistrationSubmitButton'));
  await _reveal(tester, button);
  await tester.tap(button);
  if (settle) {
    await tester.pumpAndSettle();
  }
}

List<String> _mockClipboard(WidgetTester tester) {
  final copied = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add(
          (call.arguments as Map<Object?, Object?>)['text']! as String,
        );
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return copied;
}

final class _MemoryStore implements IssuedGroupInvitationStoreInterface {
  GroupRegistrationReceipt? value;

  @override
  void clear() => value = null;

  @override
  GroupRegistrationReceipt? read() => value;

  @override
  void save(GroupRegistrationReceipt receipt) => value = receipt;
}

final class _GatedRepository extends FakeGroupRepository {
  _GatedRepository(this._gate);

  final Future<void> _gate;

  @override
  Future<Either<GroupRegistrationFailure, GroupRegistrationReceipt>>
  registerGroup({
    required String submissionId,
    required GroupRegistration registration,
  }) async {
    calls.add((submissionId: submissionId, registration: registration));
    await _gate;
    return right(receipt());
  }
}

/// Labels of every level-one heading currently exposed to accessibility.
List<String> _levelOneHeadings(WidgetTester tester) {
  final labels = <String>[];
  void visit(SemanticsNode node) {
    final data = node.getSemanticsData();
    if (data.headingLevel == 1) {
      labels.add(data.label);
    }
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  visit(
    tester.binding.renderViews.single.owner!.semanticsOwner!.rootSemanticsNode!,
  );

  return labels;
}
