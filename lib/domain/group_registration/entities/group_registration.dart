import 'package:dartz/dartz.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:fun_app_landing_page/domain/core/failures/value_failure.dart';
import 'package:fun_app_landing_page/domain/core/validators/value_validators.dart';
import 'package:fun_app_landing_page/domain/core/value_objects/email_address.dart';
import 'package:fun_app_landing_page/domain/core/value_objects/non_empty_single_line_text.dart';
import 'package:fun_app_landing_page/domain/core/value_objects/personal_name.dart';
import 'package:fun_app_landing_page/domain/group_registration/group_registration_options.dart';

part 'group_registration.freezed.dart';

/// Provider-neutral details an organiser submits to register a group.
@freezed
abstract class GroupRegistration with _$GroupRegistration {
  /// Creates a [GroupRegistration].
  const factory GroupRegistration({
    required Option<GroupType> typeOfGroup,
    required NonEmptySingleLineText groupName,
    required Option<NonEmptySingleLineText> school,
    required Option<NonEmptySingleLineText> city,
    required PersonalName firstName,
    required PersonalName lastName,
    required NonEmptySingleLineText role,
    required EmailAddress email,
    required Option<ApproximateMembership> approximateMembers,
    required Set<GroupIntendedUse> intendedUses,
    required bool marketingConsent,
  }) = _GroupRegistration;

  const GroupRegistration._();

  /// Creates an incomplete editable draft.
  factory GroupRegistration.empty({GroupType? typeOfGroup}) =>
      GroupRegistration(
        typeOfGroup: optionOf(typeOfGroup),
        groupName: NonEmptySingleLineText(''),
        school: none(),
        city: none(),
        firstName: PersonalName(''),
        lastName: PersonalName(''),
        role: NonEmptySingleLineText(''),
        email: EmailAddress(''),
        approximateMembers: none(),
        intendedUses: const {},
        marketingConsent: false,
      );

  /// Whether the selected type requires a school.
  bool get requiresSchool => typeOfGroup == some(GroupType.universitySociety);

  /// A type must be chosen.
  Either<ValueFailure<dynamic>, Unit> get typeOfGroupValidation =>
      typeOfGroup.fold(
        () => left(const ValueFailure.emptyString(failedValue: '')),
        (_) => right(unit),
      );

  /// The group name is required and bounded like the Worker contract.
  Either<ValueFailure<dynamic>, Unit> get groupNameValidation => groupName.value
      .flatMap((text) => validateMaxLength(text, 120))
      .map((_) => unit);

  /// School is required for a University society and ignored otherwise.
  Either<ValueFailure<dynamic>, Unit> get schoolValidation {
    if (requiresSchool) {
      return school.fold(
        () => left(const ValueFailure.emptyString(failedValue: '')),
        (text) => text.value
            .flatMap((value) => validateMaxLength(value, 256))
            .map((_) => unit),
      );
    } else {
      return right(unit);
    }
  }

  /// City is optional and bounded.
  Either<ValueFailure<dynamic>, Unit> get cityValidation => city.fold(
    () => right(unit),
    (text) => text.value
        .flatMap((value) => validateMaxLength(value, 256))
        .map((_) => unit),
  );

  /// First name is required and bounded.
  Either<ValueFailure<dynamic>, Unit> get firstNameValidation => firstName.value
      .flatMap((text) => validateMaxLength(text, 256))
      .map((_) => unit);

  /// Last name is required and bounded.
  Either<ValueFailure<dynamic>, Unit> get lastNameValidation => lastName.value
      .flatMap((text) => validateMaxLength(text, 256))
      .map((_) => unit);

  /// Organiser role is required and bounded.
  Either<ValueFailure<dynamic>, Unit> get roleValidation => role.value
      .flatMap((text) => validateMaxLength(text, 256))
      .map((_) => unit);

  /// Email is required, structurally valid and bounded like the Worker.
  Either<ValueFailure<dynamic>, Unit> get emailValidation => email.value
      .flatMap((text) => validateMaxLength(text, 254))
      .map((_) => unit);

  /// The first validation failure in form order, when present.
  Option<ValueFailure<dynamic>> get failureOption =>
      <Either<ValueFailure<dynamic>, Unit>>[
            typeOfGroupValidation,
            groupNameValidation,
            schoolValidation,
            cityValidation,
            firstNameValidation,
            lastNameValidation,
            roleValidation,
            emailValidation,
          ]
          .firstWhere(
            (failureOrUnit) => failureOrUnit.isLeft(),
            orElse: () => right<ValueFailure<dynamic>, Unit>(unit),
          )
          .fold(some, (_) => none<ValueFailure<dynamic>>());

  /// Whether every required and present optional value is valid.
  bool get isValid => failureOption.isNone();
}
