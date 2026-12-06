import 'package:dartz/dartz.dart';
import 'package:fun_app_landing_page/data/group_registration/data_sources/group_registration_data_source_exception.dart';
import 'package:fun_app_landing_page/data/group_registration/data_sources/group_registration_data_source_interface.dart';
import 'package:fun_app_landing_page/data/group_registration/models/group_registration_dto.dart';
import 'package:fun_app_landing_page/domain/group_registration/entities/group_invitation.dart';
import 'package:fun_app_landing_page/domain/group_registration/entities/group_registration.dart';
import 'package:fun_app_landing_page/domain/group_registration/entities/group_registration_receipt.dart';
import 'package:fun_app_landing_page/domain/group_registration/group_registration_failure.dart';
import 'package:fun_app_landing_page/domain/group_registration/group_registration_repository_interface.dart';
import 'package:fun_app_landing_page/domain/group_registration/referral_code.dart';

/// Group repository backed by the configured registration data source.
final class GroupRegistrationRepository
    implements GroupRegistrationRepositoryInterface {
  /// Creates a repository backed by [GroupRegistrationDataSourceInterface].
  const GroupRegistrationRepository(this._dataSource);

  final GroupRegistrationDataSourceInterface _dataSource;

  @override
  Future<Either<GroupRegistrationFailure, GroupRegistrationReceipt>>
  registerGroup({
    required String submissionId,
    required GroupRegistration registration,
  }) async {
    if (registration.isValid) {
      try {
        final acknowledgement = await _dataSource.registerGroup(
          GroupRegistrationDto.fromValidDomain(
            submissionId: submissionId,
            registration: registration,
          ),
        );

        return right(
          GroupRegistrationReceipt(
            referralCode: acknowledgement.referralCode,
            synchronization: acknowledgement.isSynchronized
                ? GroupSynchronization.complete
                : GroupSynchronization.pending,
            invitationLink: _invitationLink(acknowledgement.referralCode),
          ),
        );
      } on GroupNameNotAllowedException {
        return left(const GroupRegistrationFailure.groupNameNotAllowed());
      } on GroupSubmissionRejectedException {
        return left(const GroupRegistrationFailure.submissionRejected());
      } on GroupSubmissionConflictException {
        return left(const GroupRegistrationFailure.submissionConflict());
      } on GroupRateLimitedException {
        return left(const GroupRegistrationFailure.rateLimited());
      } on GroupServiceUnavailableException {
        return left(const GroupRegistrationFailure.serviceUnavailable());
      } on Object {
        return left(const GroupRegistrationFailure.unexpected());
      }
    } else {
      return left(const GroupRegistrationFailure.unexpected());
    }
  }

  @override
  Future<Either<GroupInvitationFailure, GroupInvitation>> resolveInvitation(
    ReferralCode referralCode,
  ) async {
    try {
      final group = await _dataSource.resolveGroup(referralCode.value);

      return right(
        GroupInvitation(
          referralCode: referralCode,
          displayName: optionOf(group.displayName),
        ),
      );
    } on GroupNotFoundException {
      return left(GroupInvitationFailure.invalid);
    } on Object {
      return left(GroupInvitationFailure.unavailable);
    }
  }

  /// Hash-route member invitation on the configured public origin.
  Uri _invitationLink(String referralCode) => Uri.parse(
    '${_dataSource.publicOrigin.origin}/#/here-and-now?group=$referralCode',
  );
}
