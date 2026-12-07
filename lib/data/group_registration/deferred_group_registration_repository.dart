import 'package:dartz/dartz.dart';
import 'package:fun_app_landing_page/domain/group_registration/entities/group_invitation.dart';
import 'package:fun_app_landing_page/domain/group_registration/entities/group_registration.dart';
import 'package:fun_app_landing_page/domain/group_registration/entities/group_registration_receipt.dart';
import 'package:fun_app_landing_page/domain/group_registration/group_registration_failure.dart';
import 'package:fun_app_landing_page/domain/group_registration/group_registration_repository_interface.dart';
import 'package:fun_app_landing_page/domain/group_registration/referral_code.dart';

/// Fail-closed repository used unless group transport is authorized.
final class DeferredGroupRegistrationRepository
    implements GroupRegistrationRepositoryInterface {
  @override
  Future<Either<GroupRegistrationFailure, GroupRegistrationReceipt>>
  registerGroup({
    required String submissionId,
    required GroupRegistration registration,
  }) async => left(const GroupRegistrationFailure.serviceUnavailable());

  @override
  Future<Either<GroupInvitationFailure, GroupInvitation>> resolveInvitation(
    ReferralCode referralCode,
  ) async => left(GroupInvitationFailure.unavailable);
}
