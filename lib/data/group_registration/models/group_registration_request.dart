import 'package:fun_app_landing_page/data/group_registration/models/group_registration_dto.dart';

/// First-party JSON request for `POST /api/registrations/society`.
final class GroupRegistrationRequest {
  const GroupRegistrationRequest._(this._registration);

  /// Creates the Worker request from a validated provider-neutral DTO.
  factory GroupRegistrationRequest.fromDto(GroupRegistrationDto registration) =>
      GroupRegistrationRequest._(registration);

  final GroupRegistrationDto _registration;

  /// Serializes only the exact schema the Worker accepts.
  Map<String, Object> toJson() => {
    'submissionId': _registration.submissionId,
    'typeOfGroup': _registration.typeOfGroup,
    'groupName': _registration.groupName,
    'school': ?_registration.school,
    'city': ?_registration.city,
    'firstName': _registration.firstName,
    'lastName': _registration.lastName,
    'role': _registration.role,
    'email': _registration.email,
    'approximateMembers': ?_registration.approximateMembers,
    if (_registration.intendedUses.isNotEmpty)
      'intendedUses': _registration.intendedUses,
    'marketingConsent': _registration.marketingConsent,
  };
}
