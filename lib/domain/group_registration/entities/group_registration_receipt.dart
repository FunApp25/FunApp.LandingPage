import 'package:freezed_annotation/freezed_annotation.dart';

part 'group_registration_receipt.freezed.dart';

/// How far the registration has been confirmed with the receiving CRM.
enum GroupSynchronization {
  /// Stored and confirmed.
  complete,

  /// Stored, but delivery is unconfirmed. The referral code is still valid.
  pending,
}

/// Result of a stored group registration.
@freezed
abstract class GroupRegistrationReceipt with _$GroupRegistrationReceipt {
  /// Creates a [GroupRegistrationReceipt].
  const factory GroupRegistrationReceipt({
    required String referralCode,
    required GroupSynchronization synchronization,
    required Uri invitationLink,
  }) = _GroupRegistrationReceipt;
}
