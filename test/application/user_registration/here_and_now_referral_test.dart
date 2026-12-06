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
  final submitted = <HereAndNowRegistration>[];

  @override
  Future<Either<AppFailure, Unit>> submitHereAndNowRegistration(
    HereAndNowRegistration registration,
  ) async {
    submitted.add(registration);
    return right(unit);
  }
}
