import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fun_app_landing_page/application/user_registration/here_and_now_registration_form_bloc/here_and_now_registration_form_bloc.dart';
import 'package:fun_app_landing_page/data/user_registration/models/here_and_now_registration_dto.dart';
import 'package:fun_app_landing_page/data/user_registration/models/here_and_now_registration_request.dart';
import 'package:fun_app_landing_page/domain/core/failures/app_failure.dart';
import 'package:fun_app_landing_page/domain/core/value_objects/age.dart';
import 'package:fun_app_landing_page/domain/core/value_objects/email_address.dart';
import 'package:fun_app_landing_page/domain/core/value_objects/personal_name.dart';
import 'package:fun_app_landing_page/domain/group_registration/referral_code.dart';
import 'package:fun_app_landing_page/domain/user_registration/entities/here_and_now_registration.dart';
import 'package:fun_app_landing_page/domain/user_registration/here_and_now_registration_repository_interface.dart';

import '../../fixtures/group_registration/group_registration_test_support.dart';

final _ordinary = HereAndNowRegistration(
  firstName: PersonalName('Sam'),
  lastName: PersonalName('Rivers'),
  email: EmailAddress('member@example.com'),
  age: Age('24'),
  gender: none(),
  usageReason: none(),
  marketingConsent: false,
);

void main() {
  group('Here & Now referral in the registration contract', () {
    test('an ordinary registration carries no referral', () {
      expect(_ordinary.referralCode, none<ReferralCode>());
      final dto = HereAndNowRegistrationDto.fromValidDomain(_ordinary);

      expect(dto.referralCode, isNull);
      expect(
        HereAndNowRegistrationRequest.fromDto(dto).toJson(),
        {
          'firstName': 'Sam',
          'lastName': 'Rivers',
          'email': 'member@example.com',
          'age': 24,
          'marketingConsent': false,
        },
      );
    });

    test('a retained referral is sent as its canonical code only', () {
      final json = HereAndNowRegistrationRequest.fromDto(
        HereAndNowRegistrationDto.fromValidDomain(
          _ordinary.copyWith(
            referralCode: optionOf(
              ReferralCode.tryParse(validCode.toLowerCase()),
            ),
          ),
        ),
      ).toJson();

      expect(json['referralCode'], validCode);
      expect(json, isNot(contains('groupName')));
    });

    test('the referral does not affect validity', () {
      expect(_ordinary.isValid, isTrue);
      expect(
        _ordinary
            .copyWith(referralCode: optionOf(ReferralCode.tryParse(validCode)))
            .isValid,
        isTrue,
      );
    });
  });

  group('HereAndNowRegistrationFormBloc referral', () {
    test('retains, replaces and clears the code', () async {
      final bloc = HereAndNowRegistrationFormBloc(_Repository())
        ..add(
          const HereAndNowRegistrationFormEvent.referralCodeChanged(validCode),
        );
      await Future<void>.delayed(Duration.zero);
      expect(
        bloc.state.registration.referralCode.map((c) => c.value),
        some(validCode),
      );

      bloc.add(const HereAndNowRegistrationFormEvent.referralCodeChanged(null));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.registration.referralCode.isNone(), isTrue);

      bloc
        ..add(
          const HereAndNowRegistrationFormEvent.referralCodeChanged(validCode),
        )
        ..add(
          const HereAndNowRegistrationFormEvent.referralCodeChanged('garbage'),
        );
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.registration.referralCode.isNone(), isTrue);
      await bloc.close();
    });

    group('late invitation events', () {
      HereAndNowRegistrationFormBloc filledBloc(
        HereAndNowRegistrationRepositoryInterface repository,
      ) => HereAndNowRegistrationFormBloc(repository)
        ..add(const HereAndNowRegistrationFormEvent.firstNameChanged('Sam'))
        ..add(const HereAndNowRegistrationFormEvent.lastNameChanged('Rivers'))
        ..add(
          const HereAndNowRegistrationFormEvent.emailChanged(
            'member@example.com',
          ),
        )
        ..add(const HereAndNowRegistrationFormEvent.ageChanged('24'));

      test('a code resolved during submission changes nothing', () async {
        final repository = _GatedRepository();
        final bloc = filledBloc(repository)
          ..add(const HereAndNowRegistrationFormEvent.submitted());
        await bloc.stream.firstWhere((s) => s.isSubmitting);

        bloc.add(
          const HereAndNowRegistrationFormEvent.referralCodeChanged(validCode),
        );
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.isSubmitting, isTrue);
        expect(bloc.state.registration.referralCode.isNone(), isTrue);

        repository.complete(right(unit));
        await bloc.stream.firstWhere((s) => s.submissionResult.isSome());

        expect(
          bloc.state.submissionResult,
          some(right<AppFailure, Unit>(unit)),
        );
        expect(repository.submitted, hasLength(1));
        expect(repository.submitted.single.referralCode.isNone(), isTrue);
        await bloc.close();
      });

      test('a code arriving after success keeps the confirmation', () async {
        final repository = _Repository();
        final bloc = filledBloc(repository)
          ..add(const HereAndNowRegistrationFormEvent.submitted());
        await bloc.stream.firstWhere((s) => s.submissionResult.isSome());

        bloc.add(
          const HereAndNowRegistrationFormEvent.referralCodeChanged(validCode),
        );
        await Future<void>.delayed(Duration.zero);

        expect(
          bloc.state.submissionResult,
          some(right<AppFailure, Unit>(unit)),
        );
        expect(bloc.state.registration.referralCode.isNone(), isTrue);
        expect(repository.submitted, hasLength(1));
        await bloc.close();
      });

      test('a code is still applied after a failed submission', () async {
        final repository = _Repository(failure: const AppFailure.unexpected());
        final bloc = filledBloc(repository)
          ..add(const HereAndNowRegistrationFormEvent.submitted());
        await bloc.stream.firstWhere((s) => s.submissionResult.isSome());

        bloc.add(
          const HereAndNowRegistrationFormEvent.referralCodeChanged(validCode),
        );
        await Future<void>.delayed(Duration.zero);

        expect(
          bloc.state.registration.referralCode.map((c) => c.value),
          some(validCode),
        );
        expect(bloc.state.submissionResult.isNone(), isTrue);
        await bloc.close();
      });
    });

    test('submits only the currently retained code', () async {
      final repository = _Repository();
      final bloc = HereAndNowRegistrationFormBloc(repository)
        ..add(const HereAndNowRegistrationFormEvent.firstNameChanged('Sam'))
        ..add(const HereAndNowRegistrationFormEvent.lastNameChanged('Rivers'))
        ..add(
          const HereAndNowRegistrationFormEvent.emailChanged(
            'member@example.com',
          ),
        )
        ..add(const HereAndNowRegistrationFormEvent.ageChanged('24'))
        ..add(
          const HereAndNowRegistrationFormEvent.referralCodeChanged(validCode),
        )
        ..add(const HereAndNowRegistrationFormEvent.referralCodeChanged(null))
        ..add(const HereAndNowRegistrationFormEvent.submitted());
      await bloc.stream.firstWhere((s) => s.submissionResult.isSome());

      expect(repository.submitted.single.referralCode.isNone(), isTrue);
      await bloc.close();
    });
  });
}

final class _Repository implements HereAndNowRegistrationRepositoryInterface {
  _Repository({this.failure});

  final AppFailure? failure;
  final submitted = <HereAndNowRegistration>[];

  @override
  Future<Either<AppFailure, Unit>> submitHereAndNowRegistration(
    HereAndNowRegistration registration,
  ) async {
    submitted.add(registration);
    final error = failure;
    return error == null ? right(unit) : left(error);
  }
}

/// Holds the provider answer until [complete] so a request stays in flight.
final class _GatedRepository
    implements HereAndNowRegistrationRepositoryInterface {
  final submitted = <HereAndNowRegistration>[];
  final _answer = Completer<Either<AppFailure, Unit>>();

  void complete(Either<AppFailure, Unit> result) => _answer.complete(result);

  @override
  Future<Either<AppFailure, Unit>> submitHereAndNowRegistration(
    HereAndNowRegistration registration,
  ) {
    submitted.add(registration);
    return _answer.future;
  }
}
