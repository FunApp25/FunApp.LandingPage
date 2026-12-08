import 'package:fun_app_landing_page/domain/group_registration/entities/group_registration.dart';
import 'package:fun_app_landing_page/domain/group_registration/group_registration_options.dart';

/// Validated provider-neutral values for one group registration attempt.
final class GroupRegistrationDto {
  /// Creates a [GroupRegistrationDto].
  const GroupRegistrationDto({
    required this.submissionId,
    required this.typeOfGroup,
    required this.groupName,
    required this.school,
    required this.city,
    required this.firstName,
    required this.lastName,
    required this.role,
    required this.email,
    required this.approximateMembers,
    required this.intendedUses,
    required this.marketingConsent,
  });

  /// Extracts values from an aggregate already validated by its repository.
  ///
  /// A school is carried only for a University society: the Worker rejects it
  /// for every other type, including a stale value from an earlier selection.
  factory GroupRegistrationDto.fromValidDomain({
    required String submissionId,
    required GroupRegistration registration,
  }) => GroupRegistrationDto(
    submissionId: submissionId,
    typeOfGroup: registration.typeOfGroup.fold(
      () => throw StateError('Validated registration has a group type.'),
      (type) => type.value,
    ),
    groupName: registration.groupName.getOrCrash(),
    school: registration.requiresSchool
        ? registration.school.fold(() => null, (text) => text.getOrCrash())
        : null,
    city: registration.city.fold(() => null, (text) => text.getOrCrash()),
    firstName: registration.firstName.getOrCrash(),
    lastName: registration.lastName.getOrCrash(),
    role: registration.role.getOrCrash(),
    email: registration.email.getOrCrash(),
    approximateMembers: registration.approximateMembers.fold(
      () => null,
      (members) => members.value,
    ),
    intendedUses: [
      // Enum order keeps the payload stable regardless of tap order.
      for (final use in GroupIntendedUse.values)
        if (registration.intendedUses.contains(use)) use.value,
    ],
    marketingConsent: registration.marketingConsent,
  );

  /// Client-generated idempotency key for this logical submission.
  final String submissionId;

  /// Canonical group type value.
  final String typeOfGroup;

  /// Group name as typed.
  final String groupName;

  /// School, present only for a University society.
  final String? school;

  /// Optional city or town.
  final String? city;

  /// Organiser first name.
  final String firstName;

  /// Organiser last name.
  final String lastName;

  /// Organiser role in the group.
  final String role;

  /// Organiser email.
  final String email;

  /// Canonical membership range, when answered.
  final String? approximateMembers;

  /// Canonical intended-use values; empty when none were chosen.
  final List<String> intendedUses;

  /// Explicit marketing opt-in; false when not ticked.
  final bool marketingConsent;
}
