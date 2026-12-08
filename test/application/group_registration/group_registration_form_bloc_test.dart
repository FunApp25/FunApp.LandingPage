import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fun_app_landing_page/application/group_registration/group_registration_form_bloc/group_registration_form_bloc.dart';
import 'package:fun_app_landing_page/domain/group_registration/entities/group_registration.dart';
import 'package:fun_app_landing_page/domain/group_registration/entities/group_registration_receipt.dart';
import 'package:fun_app_landing_page/domain/group_registration/group_registration_failure.dart';
import 'package:fun_app_landing_page/domain/group_registration/group_registration_options.dart';
import 'package:fun_app_landing_page/domain/group_registration/issued_group_invitation_store_interface.dart';

import '../../fixtures/group_registration/group_registration_test_support.dart';

typedef _Bloc = GroupRegistrationFormBloc;
typedef _Event = GroupRegistrationFormEvent;

void main() {
  var idCounter = 0;
  setUp(() => idCounter = 0);

  _Bloc build(FakeGroupRepository repository, {GroupType? initialType}) =>
      _Bloc(
        repository,
        initialTypeOfGroup: initialType,
        generateSubmissionId: () => 'id-${++idCounter}',
      );

  Future<void> fill(_Bloc bloc, {bool university = false}) async {
    bloc
      ..add(
        _Event.typeOfGroupChanged(
          university ? GroupType.universitySociety : GroupType.sportsClub,
        ),
      )
      ..add(const _Event.groupNameChanged('Synthetic Hiking Club'))
      ..add(const _Event.firstNameChanged('Alex'))
      ..add(const _Event.lastNameChanged('Morgan'))
      ..add(const _Event.roleChanged('Chair'))
      ..add(const _Event.emailChanged('organiser@example.com'));
    if (university) {
      bloc.add(const _Event.schoolChanged('Synthetic University'));
    }
    await Future<void>.delayed(Duration.zero);
  }

  Future<void> submit(_Bloc bloc) async {
    bloc.add(const _Event.submitted());
    await bloc.stream.firstWhere(
      (state) => !state.isSubmitting && state.submissionResult.isSome(),
    );
  }

  test('starts empty with no type, or a preselected University society', () {
    expect(
      build(FakeGroupRepository()).state.registration.typeOfGroup,
      none<GroupType>(),
    );
    final society = build(
      FakeGroupRepository(),
      initialType: GroupType.universitySociety,
    );

    expect(
      society.state.registration.typeOfGroup,
      some(GroupType.universitySociety),
    );
    expect(society.state.registration.requiresSchool, isTrue);
  });

  test(
    'an invalid submit sends nothing, shows errors and counts the attempt',
    () async {
      final repository = FakeGroupRepository();
      final bloc = build(repository)..add(const _Event.submitted());
      await Future<void>.delayed(Duration.zero);
      bloc.add(const _Event.submitted());
      await Future<void>.delayed(Duration.zero);

      expect(repository.calls, isEmpty);
      expect(bloc.state.hasAttemptedSubmit, isTrue);
      expect(bloc.state.submitAttempts, 2);
      expect(bloc.state.isSubmitting, isFalse);
      await bloc.close();
    },
  );

  test(
    'toggles intended uses as a set and keeps consent true or false',
    () async {
      final bloc = build(FakeGroupRepository())
        ..add(
          const _Event.intendedUseToggled(
            GroupIntendedUse.runEvents,
            selected: true,
          ),
        )
        ..add(
          const _Event.intendedUseToggled(
            GroupIntendedUse.venueDiscounts,
            selected: true,
          ),
        )
        ..add(
          const _Event.intendedUseToggled(
            GroupIntendedUse.runEvents,
            selected: true,
          ),
        )
        ..add(const _Event.marketingConsentChanged(marketingConsent: true));
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.registration.intendedUses, {
        GroupIntendedUse.runEvents,
        GroupIntendedUse.venueDiscounts,
      });
      expect(bloc.state.registration.marketingConsent, isTrue);

      bloc
        ..add(
          const _Event.intendedUseToggled(
            GroupIntendedUse.runEvents,
            selected: false,
          ),
        )
        ..add(const _Event.marketingConsentChanged(marketingConsent: false));
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.registration.intendedUses, {
        GroupIntendedUse.venueDiscounts,
      });
      expect(bloc.state.registration.marketingConsent, isFalse);
      await bloc.close();
    },
  );

  test('blank school and city mean absent', () async {
    final bloc = build(FakeGroupRepository())
      ..add(const _Event.schoolChanged('Uni'))
      ..add(const _Event.cityChanged('Leeds'));
    await Future<void>.delayed(Duration.zero);
    expect(bloc.state.registration.city.isSome(), isTrue);

    bloc
      ..add(const _Event.schoolChanged('  '))
      ..add(const _Event.cityChanged(''));
    await Future<void>.delayed(Duration.zero);

    expect(bloc.state.registration.school.isNone(), isTrue);
    expect(bloc.state.registration.city.isNone(), isTrue);
    await bloc.close();
  });

  test(
    'a stored registration yields a complete receipt exactly once',
    () async {
      final repository = FakeGroupRepository();
      final bloc = build(repository);
      await fill(bloc);
      await submit(bloc);

      expect(repository.calls.single.submissionId, 'id-1');
      expect(bloc.state.isSucceeded, isTrue);
      expect(
        bloc.state.receipt.map((r) => r.synchronization),
        some(GroupSynchronization.complete),
      );

      bloc.add(const _Event.submitted());
      await Future<void>.delayed(Duration.zero);

      expect(repository.calls, hasLength(1), reason: 'success is terminal');
      await bloc.close();
    },
  );

  test(
    'a pending synchronization is a stored success that is not complete',
    () async {
      final repository = FakeGroupRepository(
        results: [
          right(receipt(synchronization: GroupSynchronization.pending)),
        ],
      );
      final bloc = build(repository);
      await fill(bloc);
      await submit(bloc);

      expect(bloc.state.isSucceeded, isTrue);
      expect(
        bloc.state.receipt.map((r) => r.synchronization),
        some(GroupSynchronization.pending),
      );
      expect(bloc.state.receipt.map((r) => r.referralCode), some(validCode));
      await bloc.close();
    },
  );

  test('ignores a second submit while one is in flight', () async {
    final gate = Completer<void>();
    final repository = _GatedRepository(gate.future);
    final bloc = build(repository);
    await fill(bloc);
    bloc
      ..add(const _Event.submitted())
      ..add(const _Event.submitted());
    await Future<void>.delayed(Duration.zero);

    expect(repository.calls, hasLength(1));
    expect(bloc.state.isSubmitting, isTrue);
    gate.complete();
    await Future<void>.delayed(Duration.zero);
    await bloc.close();
  });

  group('submission identity', () {
    for (final failure in [
      const GroupRegistrationFailure.serviceUnavailable(),
      const GroupRegistrationFailure.unexpected(),
      const GroupRegistrationFailure.rateLimited(),
      const GroupRegistrationFailure.submissionConflict(),
    ]) {
      test(
        'an unchanged retry after ${failure.runtimeType} reuses the ID',
        () async {
          final repository = FakeGroupRepository(
            results: [left(failure), right(receipt())],
          );
          final bloc = build(repository);
          await fill(bloc);
          await submit(bloc);
          expect(bloc.state.failure, some(failure));
          await submit(bloc);

          expect(repository.calls.map((c) => c.submissionId), ['id-1', 'id-1']);
          expect(bloc.state.isSucceeded, isTrue);
          await bloc.close();
        },
      );
    }

    test(
      'editing after an uncertain outcome starts a new logical submission',
      () async {
        final repository = FakeGroupRepository(
          results: [
            left(const GroupRegistrationFailure.serviceUnavailable()),
            right(receipt()),
          ],
        );
        final bloc = build(repository);
        await fill(bloc);
        await submit(bloc);
        bloc.add(const _Event.roleChanged('Treasurer'));
        await Future<void>.delayed(Duration.zero);
        await submit(bloc);

        expect(repository.calls.map((c) => c.submissionId), ['id-1', 'id-2']);
        await bloc.close();
      },
    );

    test(
      'editing after a refused name keeps the ID because nothing was stored',
      () async {
        final repository = FakeGroupRepository(
          results: [
            left(const GroupRegistrationFailure.groupNameNotAllowed()),
            right(receipt()),
          ],
        );
        final bloc = build(repository);
        await fill(bloc);
        await submit(bloc);
        expect(
          bloc.state.failure,
          some(const GroupRegistrationFailure.groupNameNotAllowed()),
        );
        bloc.add(const _Event.groupNameChanged('A Better Name'));
        await Future<void>.delayed(Duration.zero);
        expect(
          bloc.state.failure.isNone(),
          isTrue,
          reason: 'editing clears the stale error',
        );
        await submit(bloc);

        expect(repository.calls.map((c) => c.submissionId), ['id-1', 'id-1']);
        await bloc.close();
      },
    );

    test(
      'the ID is never regenerated by merely re-rendering or toggling nothing',
      () async {
        final bloc = build(FakeGroupRepository());
        final first = bloc.state.submissionId;
        bloc.add(const _Event.cityChanged('Leeds'));
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.submissionId, first);
        expect(idCounter, 1);
        await bloc.close();
      },
    );
  });

  group('issued invitation recovery', () {
    test('saves the receipt on success and nothing on failure', () async {
      final store = _Store();
      final failing = GroupRegistrationFormBloc(
        FakeGroupRepository(
          results: [left(const GroupRegistrationFailure.unexpected())],
        ),
        store: store,
        generateSubmissionId: () => 'id',
      );
      await fill(failing);
      await submit(failing);
      expect(store.value, isNull);
      await failing.close();

      final succeeding = GroupRegistrationFormBloc(
        FakeGroupRepository(),
        store: store,
        generateSubmissionId: () => 'id',
      );
      await fill(succeeding);
      await submit(succeeding);
      expect(store.value, receipt());
      await succeeding.close();
    });

    test(
      'a new BLoC in the same tab starts from the stored invitation',
      () async {
        final store = _Store()
          ..value = receipt(synchronization: GroupSynchronization.pending);
        final bloc = GroupRegistrationFormBloc(
          FakeGroupRepository(),
          store: store,
          generateSubmissionId: () => 'id',
        );

        expect(bloc.state.isSucceeded, isTrue);
        expect(
          bloc.state.receipt.map((r) => r.synchronization),
          some(GroupSynchronization.pending),
        );
        await bloc.close();
      },
    );

    test(
      'starting another registration clears the store and resets the draft',
      () async {
        final store = _Store()..value = receipt();
        final bloc = GroupRegistrationFormBloc(
          FakeGroupRepository(),
          store: store,
          initialTypeOfGroup: GroupType.universitySociety,
          generateSubmissionId: () => 'id-${++idCounter}',
        );
        final firstId = bloc.state.submissionId;
        bloc.add(const _Event.anotherRequested());
        await Future<void>.delayed(Duration.zero);

        expect(store.value, isNull);
        expect(bloc.state.isSucceeded, isFalse);
        expect(bloc.state.submissionId, isNot(firstId));
        expect(
          bloc.state.registration.typeOfGroup,
          some(GroupType.universitySociety),
        );
        expect(bloc.state.registration.groupName.isValid(), isFalse);
        await bloc.close();
      },
    );
  });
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

final class _Store implements IssuedGroupInvitationStoreInterface {
  GroupRegistrationReceipt? value;

  @override
  void clear() => value = null;

  @override
  GroupRegistrationReceipt? read() => value;

  @override
  void save(GroupRegistrationReceipt receipt) => value = receipt;
}
