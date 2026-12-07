import 'package:dartz/dartz.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:fun_app_landing_page/domain/group_registration/referral_code.dart';

part 'group_invitation.freezed.dart';

/// An active group a member can attach to a Here & Now registration.
@freezed
abstract class GroupInvitation with _$GroupInvitation {
  /// Creates a [GroupInvitation].
  const factory GroupInvitation({
    required ReferralCode referralCode,

    /// Present only once an operator has approved the group's name.
    required Option<String> displayName,
  }) = _GroupInvitation;
}
