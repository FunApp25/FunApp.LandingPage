import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fun_app_landing_page/application/group_registration/group_invitation_cubit/group_invitation_cubit.dart';
import 'package:fun_app_landing_page/domain/group_registration/entities/group_invitation.dart';
import 'package:fun_app_landing_page/domain/group_registration/group_registration_failure.dart';
import 'package:fun_app_landing_page/domain/group_registration/referral_code.dart';

import '../../fixtures/group_registration/group_registration_test_support.dart';

void main() {
  test('starts with no invitation and ignores null or blank links', () async {
    final repository = FakeGroupRepository();
    final cubit = GroupInvitationCubit(repository);

    await cubit.resolve(null);
    await cubit.resolve('  ');

    expect(cubit.state, isA<GroupInvitationAbsent>());
    expect(cubit.state.selectedCode, isNull);
    expect(repository.lookups, isEmpty);
  });

  test('selects a valid active group and shows its approved name', () async {
    final repository = FakeGroupRepository(
      invitation: (code) => found(code, name: 'Hiking Society'),
    );
    final cubit = GroupInvitationCubit(repository);

    await cubit.resolve(validCode.toLowerCase());

    expect(cubit.state.selectedCode, validCode);
    expect(cubit.state.displayName, some('Hiking Society'));
    expect(repository.lookups.single.value, validCode);
  });

  test('selects a group whose name is pending without any name', () async {
    final cubit = GroupInvitationCubit(
      FakeGroupRepository(invitation: found),
    );

    await cubit.resolve(validCode);

    expect(cubit.state, isA<GroupInvitationSelected>());
    expect(cubit.state.selectedCode, validCode);
    expect(cubit.state.displayName.isNone(), isTrue);
  });

  test('a malformed code is invalid without a network lookup', () async {
    final repository = FakeGroupRepository();
    final cubit = GroupInvitationCubit(repository);

    await cubit.resolve('not-a-code');

    expect(cubit.state, isA<GroupInvitationInvalid>());
    expect(cubit.state.selectedCode, isNull);
    expect(repository.lookups, isEmpty);
  });

  test(
    'an unknown, suspended or revoked code is invalid and never selected',
    () async {
      final cubit = GroupInvitationCubit(
        FakeGroupRepository(
          invitation: (_) async => left(GroupInvitationFailure.invalid),
        ),
      );

      await cubit.resolve(validCode);

      expect(cubit.state, isA<GroupInvitationInvalid>());
      expect(cubit.state.selectedCode, isNull);
    },
  );

  test(
    'a transient failure is not invalid, is not attributed and can be retried',
    () async {
      var transient = true;
      final cubit = GroupInvitationCubit(
        FakeGroupRepository(
          invitation: (code) => transient
              ? Future.value(left(GroupInvitationFailure.unavailable))
              : found(code),
        ),
      );

      await cubit.resolve(validCode);
      expect(cubit.state, isA<GroupInvitationUnavailable>());
      expect(cubit.state.selectedCode, isNull);

      transient = false;
      await cubit.retry();

      expect(cubit.state.selectedCode, validCode);
    },
  );

  test('removal clears the code to submit', () async {
    final cubit = GroupInvitationCubit(FakeGroupRepository(invitation: found));
    await cubit.resolve(validCode);

    cubit.remove();

    expect(cubit.state, isA<GroupInvitationRemoved>());
    expect(cubit.state.selectedCode, isNull);
  });

  test('a late lookup result cannot re-attach a removed invitation', () async {
    final gate = Completer<Either<GroupInvitationFailure, GroupInvitation>>();
    final cubit = GroupInvitationCubit(
      FakeGroupRepository(invitation: (_) => gate.future),
    );
    final pending = cubit.resolve(validCode);
    expect(cubit.state, isA<GroupInvitationResolving>());
    expect(cubit.state.selectedCode, isNull);

    cubit.remove();
    gate.complete(
      right(
        GroupInvitation(
          referralCode: ReferralCode.tryParse(validCode)!,
          displayName: none<String>(),
        ),
      ),
    );
    await pending;

    expect(cubit.state, isA<GroupInvitationRemoved>());
    expect(cubit.state.selectedCode, isNull);
  });

  test('closing the cubit while a lookup is in flight emits nothing', () async {
    final gate = Completer<Either<GroupInvitationFailure, GroupInvitation>>();
    final cubit = GroupInvitationCubit(
      FakeGroupRepository(invitation: (_) => gate.future),
    );
    final emitted = <GroupInvitationState>[];
    final subscription = cubit.stream.listen(emitted.add);
    final pending = cubit.resolve(validCode);
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state, isA<GroupInvitationResolving>());

    await cubit.close();
    gate.complete(
      right(
        GroupInvitation(
          referralCode: ReferralCode.tryParse(validCode)!,
          displayName: none<String>(),
        ),
      ),
    );

    // Completes without the StateError an emit after close would throw.
    await pending;
    await subscription.cancel();
    expect(cubit.state, isA<GroupInvitationResolving>());
    expect(emitted.whereType<GroupInvitationSelected>(), isEmpty);
  });
}
