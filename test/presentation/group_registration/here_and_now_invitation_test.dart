import 'dart:async';
import 'dart:convert';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fun_app_landing_page/application/group_registration/group_invitation_cubit/group_invitation_cubit.dart';
import 'package:fun_app_landing_page/application/user_registration/here_and_now_registration_form_bloc/here_and_now_registration_form_bloc.dart';
import 'package:fun_app_landing_page/core/config/development_registration_transport.dart';
import 'package:fun_app_landing_page/data/group_registration/data_sources/worker_group_registration_data_source.dart';
import 'package:fun_app_landing_page/data/group_registration/group_registration_repository.dart';
import 'package:fun_app_landing_page/data/user_registration/data_sources/worker_user_registration_data_source.dart';
import 'package:fun_app_landing_page/data/user_registration/here_and_now_registration_repository.dart';
import 'package:fun_app_landing_page/domain/core/failures/app_failure.dart';
import 'package:fun_app_landing_page/domain/group_registration/entities/group_invitation.dart';
import 'package:fun_app_landing_page/domain/group_registration/group_registration_failure.dart';
import 'package:fun_app_landing_page/domain/group_registration/referral_code.dart';
import 'package:fun_app_landing_page/domain/user_registration/entities/here_and_now_registration.dart';
import 'package:fun_app_landing_page/domain/user_registration/here_and_now_registration_repository_interface.dart';
import 'package:fun_app_landing_page/l10n/app_localizations.dart';
import 'package:fun_app_landing_page/presentation/core/app_widget.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../fixtures/group_registration/group_registration_test_support.dart';
import '../landing/landing_test_helpers.dart';

const _route = '/here-and-now?group=$validCode';

void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));

  group('ordinary registration is unchanged', () {
    testWidgets('no group parameter: no notice, no lookup, no referral', (
      tester,
    ) async {
      setTestSurface(tester, const Size(1440, 1200));
      final groups = FakeGroupRepository(invitation: found);
      final members = _MemberRepository();
      await _pump(tester, '/here-and-now', groups: groups, members: members);

      expect(find.byKey(const Key('groupInvitationNotice')), findsNothing);
      await _fillAndSubmit(tester);

      expect(groups.lookups, isEmpty);
      expect(members.submitted.single.referralCode.isNone(), isTrue);
    });
  });

  group('valid invitation', () {
    testWidgets('shows an approved group name and submits the code', (
      tester,
    ) async {
      setTestSurface(tester, const Size(1440, 1200));
      final members = _MemberRepository();
      await _pump(
        tester,
        _route,
        groups: FakeGroupRepository(
          invitation: (code) => found(code, name: 'Hiking Society'),
        ),
        members: members,
      );

      expect(
        find.text(l10n.groupInvitationNamed('Hiking Society')),
        findsOneWidget,
      );
      await _fillAndSubmit(tester);

      expect(
        members.submitted.single.referralCode.map((c) => c.value),
        some(validCode),
      );
    });

    testWidgets(
      'a pending group name is never shown, only a generic invitation',
      (
        tester,
      ) async {
        setTestSurface(tester, const Size(1440, 1200));
        final members = _MemberRepository();
        await _pump(
          tester,
          _route,
          groups: FakeGroupRepository(invitation: found),
          members: members,
        );

        expect(find.text(l10n.groupInvitationGeneric), findsOneWidget);
        expect(find.textContaining('Joining with'), findsNothing);
        await _fillAndSubmit(tester);

        expect(
          members.submitted.single.referralCode.map((c) => c.value),
          some(validCode),
        );
      },
    );

    testWidgets('a lower-case code in the link is resolved canonically', (
      tester,
    ) async {
      setTestSurface(tester, const Size(1440, 1200));
      final groups = FakeGroupRepository(invitation: found);
      await _pump(
        tester,
        '/here-and-now?group=${validCode.toLowerCase()}',
        groups: groups,
      );

      expect(groups.lookups.single.value, validCode);
    });

    testWidgets(
      'removing the invitation leaves no referral in the submission',
      (
        tester,
      ) async {
        setTestSurface(tester, const Size(1440, 1200));
        final semantics = tester.ensureSemantics();
        final members = _MemberRepository();
        await _pump(
          tester,
          _route,
          groups: FakeGroupRepository(invitation: found),
          members: members,
        );
        await tester.ensureVisible(
          find.byKey(const Key('groupInvitationNoticeAction')),
        );
        await tester.pumpAndSettle();
        expect(
          tester
              .getSemantics(
                find.byKey(const Key('groupInvitationNoticeAction')),
              )
              .getSemanticsData()
              .label,
          l10n.groupInvitationRemoveSemantics,
        );
        await _tapNoticeAction(tester);

        expect(find.text(l10n.groupInvitationRemoved), findsOneWidget);
        expect(
          find.byKey(const Key('groupInvitationNoticeAction')),
          findsNothing,
        );
        await _fillAndSubmit(tester);

        expect(members.submitted.single.referralCode.isNone(), isTrue);
        semantics.dispose();
      },
    );

    testWidgets(
      'submission waits for the lookup so a late result cannot be missed',
      (
        tester,
      ) async {
        setTestSurface(tester, const Size(1440, 1200));
        final gate =
            Completer<Either<GroupInvitationFailure, GroupInvitation>>();
        final members = _MemberRepository();
        await _pump(
          tester,
          _route,
          groups: FakeGroupRepository(invitation: (_) => gate.future),
          members: members,
          settle: false,
        );
        await tester.pump();

        expect(find.text(l10n.groupInvitationChecking), findsOneWidget);
        expect(_submitButton(tester).onPressed, isNull);

        gate.complete(await found(ReferralCode.tryParse(validCode)!));
        await tester.pumpAndSettle();

        expect(_submitButton(tester).onPressed, isNotNull);
        await _fillAndSubmit(tester);
        expect(members.submitted.single.referralCode.isSome(), isTrue);
      },
    );
  });

  group('invalid invitation', () {
    for (final (name, route, groups) in <(String, String, FakeGroupRepository)>[
      (
        'an unknown, suspended or revoked code',
        _route,
        FakeGroupRepository(
          invitation: (_) async => left(GroupInvitationFailure.invalid),
        ),
      ),
      ('a malformed code', '/here-and-now?group=bad', FakeGroupRepository()),
    ]) {
      testWidgets('$name does not block ordinary registration', (tester) async {
        setTestSurface(tester, const Size(1440, 1200));
        final members = _MemberRepository();
        await _pump(tester, route, groups: groups, members: members);

        expect(find.text(l10n.groupInvitationInvalid), findsOneWidget);
        expect(find.text(l10n.groupInvitationUnavailable), findsNothing);
        await _fillAndSubmit(tester);

        expect(members.submitted, hasLength(1));
        expect(members.submitted.single.referralCode.isNone(), isTrue);
      });
    }
  });

  group('transient lookup failure', () {
    testWidgets(
      'is reported as not attributed, never as invalid, and can be retried',
      (
        tester,
      ) async {
        setTestSurface(tester, const Size(1440, 1200));
        var transient = true;
        final members = _MemberRepository();
        await _pump(
          tester,
          _route,
          groups: FakeGroupRepository(
            invitation: (code) => transient
                ? Future.value(left(GroupInvitationFailure.unavailable))
                : found(code, name: 'Hiking Society'),
          ),
          members: members,
        );

        expect(find.text(l10n.groupInvitationUnavailable), findsOneWidget);
        expect(find.text(l10n.groupInvitationInvalid), findsNothing);
        expect(find.textContaining('Joining with'), findsNothing);

        transient = false;
        await _tapNoticeAction(tester);

        expect(
          find.text(l10n.groupInvitationNamed('Hiking Society')),
          findsOneWidget,
        );
        await _fillAndSubmit(tester);
        expect(members.submitted.single.referralCode.isSome(), isTrue);
      },
    );

    testWidgets(
      'Try again is disabled during submission, so a late lookup cannot clear '
      'the success state or add a referral',
      (tester) async {
        setTestSurface(tester, const Size(1440, 1200));
        final members = _GatedMemberRepository();
        final groups = FakeGroupRepository(
          invitation: (code) => found(code, name: 'Hiking Society'),
        );
        // The first lookup fails; any retry would now succeed.
        var lookupsAnswered = 0;
        final transientThenFound = groups.invitation;
        groups.invitation = (code) => lookupsAnswered++ == 0
            ? Future.value(left(GroupInvitationFailure.unavailable))
            : transientThenFound!(code);
        await _pump(tester, _route, groups: groups, members: members);
        expect(find.text(l10n.groupInvitationUnavailable), findsOneWidget);

        await _fill(tester);
        await _tapSubmit(tester, settle: false);
        final retry = find.byKey(const Key('groupInvitationNoticeAction'));

        expect(members.submitted, hasLength(1));
        expect(tester.widget<TextButton>(retry).onPressed, isNull);
        await tester.tap(retry, warnIfMissed: false);
        await tester.pump();
        expect(groups.lookups, hasLength(1));

        members.complete();
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('hereAndNowSuccess')), findsOneWidget);
        expect(members.submitted, hasLength(1));
        expect(members.submitted.single.referralCode.isNone(), isTrue);
        expect(groups.lookups, hasLength(1));
      },
    );

    testWidgets('registration without retrying carries no referral', (
      tester,
    ) async {
      setTestSurface(tester, const Size(1440, 1200));
      final members = _MemberRepository();
      await _pump(
        tester,
        _route,
        groups: FakeGroupRepository(),
        members: members,
      );
      await _fillAndSubmit(tester);

      expect(members.submitted.single.referralCode.isNone(), isTrue);
    });
  });

  group('end to end through the Worker transport', () {
    testWidgets(
      'a retained code reaches the Here & Now request, a removed one does not',
      (
        tester,
      ) async {
        setTestSurface(tester, const Size(1440, 1200));
        for (final remove in [false, true]) {
          final requests = <http.Request>[];
          final client = MockClient((request) async {
            requests.add(request);
            return request.method == 'GET'
                ? http.Response(
                    jsonEncode({
                      'referralCode': validCode,
                      'displayName': null,
                    }),
                    200,
                  )
                : http.Response('', 204);
          });
          final config = LocalRegistrationWorkerConfig(
            baseUrl: 'http://localhost:8787',
          );
          await _pump(
            tester,
            _route,
            groupRepository: GroupRegistrationRepository(
              WorkerGroupRegistrationDataSource(client: client, config: config),
            ),
            members: HereAndNowRegistrationRepository(
              WorkerUserRegistrationDataSource(client: client, config: config),
            ),
          );
          if (remove) {
            await _tapNoticeAction(tester);
          }
          await _fillAndSubmit(tester);

          expect(requests.first.method, 'GET');
          expect(
            requests.first.url.toString(),
            'http://localhost:8787/api/groups/$validCode',
          );
          final post = requests.singleWhere((r) => r.method == 'POST');
          expect(post.url.path, '/api/registrations/here-and-now');
          final body = jsonDecode(post.body) as Map<String, Object?>;
          expect(body['referralCode'], remove ? isNull : validCode);
          expect(body.keys, isNot(contains('groupName')));
          expect(post.url.hasQuery, isFalse);
        }
      },
    );
  });

  group('responsive and localized rendering', () {
    for (final width in [320.0, 390.0, 900.0, 1440.0]) {
      testWidgets('every invitation state fits at $width px, 2x text', (
        tester,
      ) async {
        setTestSurface(tester, Size(width, 1200));
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        for (final repository in [
          FakeGroupRepository(
            invitation: (c) => found(c, name: 'A Very Long Group Name Society'),
          ),
          FakeGroupRepository(invitation: found),
          FakeGroupRepository(
            invitation: (_) async => left(GroupInvitationFailure.invalid),
          ),
          FakeGroupRepository(),
        ]) {
          await _pump(tester, _route, groups: repository);
          expect(
            find.byKey(const Key('groupInvitationNotice')),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        }
      });
    }

    for (final locale in AppLocalizations.supportedLocales) {
      testWidgets('shows localized invitation copy in ${locale.languageCode}', (
        tester,
      ) async {
        setTestSurface(tester, const Size(390, 1200));
        await _pump(
          tester,
          _route,
          groups: FakeGroupRepository(invitation: found),
          locale: locale,
        );

        expect(
          find.text(lookupAppLocalizations(locale).groupInvitationGeneric),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
    }
  });
}

Future<void> _pump(
  WidgetTester tester,
  String route, {
  FakeGroupRepository? groups,
  GroupRegistrationRepositoryLike? groupRepository,
  Object? members,
  Locale locale = const Locale('en'),
  bool settle = true,
}) async {
  final repository = groupRepository ?? groups ?? FakeGroupRepository();
  tester.binding.platformDispatcher.defaultRouteNameTestValue = route;
  tester.binding.platformDispatcher.localesTestValue = [locale];
  addTearDown(tester.binding.platformDispatcher.clearDefaultRouteNameTestValue);
  addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    FunAppLandingPageApp(
      createGroupInvitationCubit: () => GroupInvitationCubit(repository),
      createHereAndNowRegistrationFormBloc: () =>
          HereAndNowRegistrationFormBloc(
            (members as HereAndNowRegistrationRepositoryInterface?) ??
                _MemberRepository(),
          ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  }
}

typedef GroupRegistrationRepositoryLike = GroupRegistrationRepository;

Future<void> _tapNoticeAction(WidgetTester tester) async {
  final action = find.byKey(const Key('groupInvitationNoticeAction'));
  await tester.ensureVisible(action);
  await tester.pumpAndSettle();
  await tester.tap(action);
  await tester.pumpAndSettle();
}

FilledButton _submitButton(WidgetTester tester) => tester.widget<FilledButton>(
  find.byKey(const Key('userSignUpSubmit-hereAndNow')),
);

Future<void> _fill(WidgetTester tester) async {
  for (final (key, value) in [
    ('firstNameField-hereAndNow', 'Sam'),
    ('lastNameField-hereAndNow', 'Rivers'),
    ('emailField-hereAndNow', 'member@example.com'),
    ('ageField-hereAndNow', '24'),
  ]) {
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(Key(key)), value);
  }
  await tester.pump();
}

Future<void> _tapSubmit(WidgetTester tester, {bool settle = true}) async {
  final submit = find.byKey(const Key('userSignUpSubmit-hereAndNow'));
  await tester.ensureVisible(submit);
  await tester.pumpAndSettle();
  await tester.tap(submit);
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

Future<void> _fillAndSubmit(WidgetTester tester) async {
  await _fill(tester);
  await _tapSubmit(tester);
}

final class _MemberRepository
    implements HereAndNowRegistrationRepositoryInterface {
  final submitted = <HereAndNowRegistration>[];

  @override
  Future<Either<AppFailure, Unit>> submitHereAndNowRegistration(
    HereAndNowRegistration registration,
  ) async {
    submitted.add(registration);
    return right(unit);
  }
}

/// Keeps the provider answer pending so a submission stays in flight.
final class _GatedMemberRepository
    implements HereAndNowRegistrationRepositoryInterface {
  final submitted = <HereAndNowRegistration>[];
  final _answer = Completer<Either<AppFailure, Unit>>();

  void complete() => _answer.complete(right(unit));

  @override
  Future<Either<AppFailure, Unit>> submitHereAndNowRegistration(
    HereAndNowRegistration registration,
  ) {
    submitted.add(registration);
    return _answer.future;
  }
}
