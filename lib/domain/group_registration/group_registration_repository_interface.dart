import 'package:dartz/dartz.dart';
import 'package:fun_app_landing_page/domain/group_registration/entities/group_invitation.dart';
import 'package:fun_app_landing_page/domain/group_registration/entities/group_registration.dart';
import 'package:fun_app_landing_page/domain/group_registration/entities/group_registration_receipt.dart';
import 'package:fun_app_landing_page/domain/group_registration/group_registration_failure.dart';
import 'package:fun_app_landing_page/domain/group_registration/referral_code.dart';

/// Provider-neutral boundary for group registration and invitation lookup.
abstract interface class GroupRegistrationRepositoryInterface {
  /// Performs one logical registration, idempotent by [submissionId].
  ///
  /// Never retries internally: a retry is a new call with the same ID.
  Future<Either<GroupRegistrationFailure, GroupRegistrationReceipt>>
  registerGroup({
    required String submissionId,
    required GroupRegistration registration,
  });

  /// Resolves an invitation code without exposing an unapproved group name.
  Future<Either<GroupInvitationFailure, GroupInvitation>> resolveInvitation(
    ReferralCode referralCode,
  );
}
