part of 'group_invitation_cubit.dart';

/// Where a group invitation link stands before Here & Now submission.
@freezed
sealed class GroupInvitationState with _$GroupInvitationState {
  const GroupInvitationState._();

  /// No invitation was supplied.
  const factory GroupInvitationState.absent() = GroupInvitationAbsent;

  /// The code is being checked; nothing is attributed yet.
  const factory GroupInvitationState.resolving(ReferralCode code) =
      GroupInvitationResolving;

  /// A valid active group is attached; its name is shown only when approved.
  const factory GroupInvitationState.selected(GroupInvitation invitation) =
      GroupInvitationSelected;

  /// The code is malformed, unknown or inactive.
  const factory GroupInvitationState.invalid() = GroupInvitationInvalid;

  /// The check failed transiently, so the code is not attributed.
  const factory GroupInvitationState.unavailable(ReferralCode code) =
      GroupInvitationUnavailable;

  /// The member removed the invitation.
  const factory GroupInvitationState.removed() = GroupInvitationRemoved;

  /// The code to submit with the registration, only while it is selected.
  String? get selectedCode => switch (this) {
    GroupInvitationSelected(:final invitation) => invitation.referralCode.value,
    _ => null,
  };

  /// The approved public name, when the attached group has one.
  Option<String> get displayName => switch (this) {
    GroupInvitationSelected(:final invitation) => invitation.displayName,
    _ => none(),
  };
}
