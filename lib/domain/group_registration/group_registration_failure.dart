import 'package:freezed_annotation/freezed_annotation.dart';

part 'group_registration_failure.freezed.dart';

/// Why a group registration was not stored or confirmed.
@freezed
sealed class GroupRegistrationFailure with _$GroupRegistrationFailure {
  /// The group name is on the moderation reject list; nothing was stored.
  const factory GroupRegistrationFailure.groupNameNotAllowed() =
      GroupNameNotAllowedFailure;

  /// The service did not accept the submitted values.
  const factory GroupRegistrationFailure.submissionRejected() =
      GroupSubmissionRejectedFailure;

  /// The submission ID was already used with different details.
  const factory GroupRegistrationFailure.submissionConflict() =
      GroupSubmissionConflictFailure;

  /// Too many requests; try again later.
  const factory GroupRegistrationFailure.rateLimited() =
      GroupRateLimitedFailure;

  /// The service is unavailable or the outcome is unknown.
  const factory GroupRegistrationFailure.serviceUnavailable() =
      GroupServiceUnavailableFailure;

  /// Any other unclassified problem.
  const factory GroupRegistrationFailure.unexpected() = GroupUnexpectedFailure;
}

/// Why an invitation code could not be attached.
enum GroupInvitationFailure {
  /// The code is malformed, unknown, suspended or archived.
  invalid,

  /// The lookup failed for a transient reason; the code may still be valid.
  unavailable,
}
