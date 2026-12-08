import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fun_app_landing_page/application/group_registration/group_invitation_cubit/group_invitation_cubit.dart';
import 'package:fun_app_landing_page/domain/group_registration/group_registration_failure.dart';
import 'package:fun_app_landing_page/l10n/app_localizations.dart';
import 'package:fun_app_landing_page/presentation/group_registration/widgets/group_invitation_notice.dart';

import '../../fixtures/group_registration/group_registration_test_support.dart';

const _action = Key('groupInvitationNoticeAction');

void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));

  Future<GroupInvitationCubit> pump(
    WidgetTester tester, {
    required FakeGroupRepository repository,
    bool enabled = true,
  }) async {
    final cubit = GroupInvitationCubit(repository);
    addTearDown(cubit.close);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Scaffold(
          body: BlocProvider.value(
            value: cubit,
            child: GroupInvitationNotice(enabled: enabled),
          ),
        ),
      ),
    );
    await cubit.resolve(validCode);
    await tester.pump();
    return cubit;
  }

  FakeGroupRepository unavailable() => FakeGroupRepository(
    invitation: (_) async => left(GroupInvitationFailure.unavailable),
  );

  group('Remove invitation', () {
    testWidgets('is an enabled labelled button with one tap action', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pump(tester, repository: FakeGroupRepository(invitation: found));

      expect(
        tester.getSemantics(find.byKey(_action)),
        isSemantics(
          label: l10n.groupInvitationRemoveSemantics,
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
        ),
      );
      expect(
        find.bySemanticsLabel(l10n.groupInvitationRemoveSemantics),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('a semantic tap removes the invitation', (tester) async {
      final semantics = tester.ensureSemantics();
      final cubit = await pump(
        tester,
        repository: FakeGroupRepository(invitation: found),
      );
      expect(cubit.state.selectedCode, validCode);

      tester.semantics.tap(
        find.semantics.byLabel(
          l10n.groupInvitationRemoveSemantics,
        ),
      );
      await tester.pump();

      expect(cubit.state, isA<GroupInvitationRemoved>());
      expect(cubit.state.selectedCode, isNull);
      semantics.dispose();
    });

    testWidgets('a pointer tap still removes the invitation', (tester) async {
      final cubit = await pump(
        tester,
        repository: FakeGroupRepository(invitation: found),
      );

      await tester.tap(find.byKey(_action));
      await tester.pump();

      expect(cubit.state, isA<GroupInvitationRemoved>());
    });

    testWidgets('is disabled and inert during a submission', (tester) async {
      final semantics = tester.ensureSemantics();
      final cubit = await pump(
        tester,
        repository: FakeGroupRepository(invitation: found),
        enabled: false,
      );

      final node = tester.getSemantics(find.byKey(_action));
      expect(
        node,
        isSemantics(
          label: l10n.groupInvitationRemoveSemantics,
          isButton: true,
          hasEnabledState: true,
          isEnabled: false,
          hasTapAction: false,
        ),
      );

      await tester.tap(find.byKey(_action), warnIfMissed: false);
      await tester.pump();
      expect(cubit.state.selectedCode, validCode);
      semantics.dispose();
    });
  });

  group('Try again', () {
    testWidgets('is an enabled labelled button and retries on semantic tap', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final repository = unavailable();
      final cubit = await pump(tester, repository: repository);
      expect(cubit.state, isA<GroupInvitationUnavailable>());
      expect(
        tester.getSemantics(find.byKey(_action)),
        isSemantics(
          label: l10n.groupInvitationRetry,
          isButton: true,
          isEnabled: true,
          hasTapAction: true,
        ),
      );
      repository.invitation = found;

      tester.semantics.tap(find.semantics.byLabel(l10n.groupInvitationRetry));
      await tester.pump();

      expect(repository.lookups, hasLength(2));
      expect(cubit.state.selectedCode, validCode);
      semantics.dispose();
    });

    testWidgets('is disabled and inert during a submission', (tester) async {
      final semantics = tester.ensureSemantics();
      final repository = unavailable();
      final cubit = await pump(tester, repository: repository, enabled: false);

      expect(
        tester.getSemantics(find.byKey(_action)),
        isSemantics(
          label: l10n.groupInvitationRetry,
          isButton: true,
          hasEnabledState: true,
          isEnabled: false,
          hasTapAction: false,
        ),
      );

      await tester.tap(find.byKey(_action), warnIfMissed: false);
      await tester.pump();
      expect(repository.lookups, hasLength(1));
      expect(cubit.state, isA<GroupInvitationUnavailable>());
      semantics.dispose();
    });
  });

  testWidgets('states without an action expose no button', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(
      tester,
      repository: FakeGroupRepository(
        invitation: (_) async => left(GroupInvitationFailure.invalid),
      ),
    );

    expect(find.text(l10n.groupInvitationInvalid), findsOneWidget);
    expect(find.byKey(_action), findsNothing);
    semantics.dispose();
  });
}
