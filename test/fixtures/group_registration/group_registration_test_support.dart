import 'package:dartz/dartz.dart';
import 'package:fun_app_landing_page/domain/core/value_objects/email_address.dart';
import 'package:fun_app_landing_page/domain/core/value_objects/non_empty_single_line_text.dart';
import 'package:fun_app_landing_page/domain/core/value_objects/personal_name.dart';
import 'package:fun_app_landing_page/domain/group_registration/entities/group_invitation.dart';
import 'package:fun_app_landing_page/domain/group_registration/entities/group_registration.dart';
import 'package:fun_app_landing_page/domain/group_registration/entities/group_registration_receipt.dart';
import 'package:fun_app_landing_page/domain/group_registration/group_registration_failure.dart';
import 'package:fun_app_landing_page/domain/group_registration/group_registration_options.dart';
import 'package:fun_app_landing_page/domain/group_registration/group_registration_repository_interface.dart';
import 'package:fun_app_landing_page/domain/group_registration/referral_code.dart';

/// A synthetic, valid referral code.
const validCode = 'ABCDEFGHJK';

/// Synthetic complete registration of a non-university group.
GroupRegistration validGroup({GroupType type = GroupType.sportsClub}) =>
    GroupRegistration(
      typeOfGroup: some(type),
      groupName: NonEmptySingleLineText('Synthetic Hiking Club'),
      school: type == GroupType.universitySociety
          ? some(NonEmptySingleLineText('Synthetic University'))
          : none(),
      city: none(),
      firstName: PersonalName('Alex'),
      lastName: PersonalName('Morgan'),
      role: NonEmptySingleLineText('Chair'),
      email: EmailAddress('organiser@example.com'),
      approximateMembers: none(),
      intendedUses: const {},
      marketingConsent: false,
    );

GroupRegistrationReceipt receipt({
  GroupSynchronization synchronization = GroupSynchronization.complete,
}) => GroupRegistrationReceipt(
  referralCode: validCode,
  synchronization: synchronization,
  invitationLink: Uri.parse(
    'https://funapp.world/#/here-and-now?group=$validCode',
  ),
);

/// Records every call and answers from queued results.
class FakeGroupRepository implements GroupRegistrationRepositoryInterface {
  FakeGroupRepository({
    List<Either<GroupRegistrationFailure, GroupRegistrationReceipt>>? results,
    this.invitation,
  }) : results = results ?? [right(receipt())];

  final List<Either<GroupRegistrationFailure, GroupRegistrationReceipt>>
  results;
  final calls = <({String submissionId, GroupRegistration registration})>[];

  /// Answer for [resolveInvitation]; a function allows suspending it.
  Future<Either<GroupInvitationFailure, GroupInvitation>> Function(
    ReferralCode code,
  )?
  invitation;
  final lookups = <ReferralCode>[];

  @override
  Future<Either<GroupRegistrationFailure, GroupRegistrationReceipt>>
  registerGroup({
    required String submissionId,
    required GroupRegistration registration,
  }) async {
    calls.add((submissionId: submissionId, registration: registration));
    return results.length > 1 ? results.removeAt(0) : results.first;
  }

  @override
  Future<Either<GroupInvitationFailure, GroupInvitation>> resolveInvitation(
    ReferralCode referralCode,
  ) {
    lookups.add(referralCode);
    return invitation?.call(referralCode) ??
        Future.value(left(GroupInvitationFailure.unavailable));
  }
}

/// A successful lookup, with an approved name or without one.
Future<Either<GroupInvitationFailure, GroupInvitation>> found(
  ReferralCode code, {
  String? name,
}) async => right(
  GroupInvitation(referralCode: code, displayName: optionOf(name)),
);
