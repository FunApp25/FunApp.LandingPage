import 'package:fun_app_landing_page/data/group_registration/models/group_registration_dto.dart';

/// Validated Worker acknowledgement of a stored group registration.
typedef GroupRegistrationAcknowledgement = ({
  String referralCode,
  bool isSynchronized,
});

/// Validated public view of an active group.
typedef GroupLookupResult = ({String referralCode, String? displayName});

/// Provider boundary for group registration and invitation lookup.
abstract interface class GroupRegistrationDataSourceInterface {
  /// Submits one attempt; throws a classified [Exception] on failure.
  Future<GroupRegistrationAcknowledgement> registerGroup(
    GroupRegistrationDto registration,
  );

  /// Resolves one canonical referral code.
  Future<GroupLookupResult> resolveGroup(String referralCode);

  /// Public origin that invitation links must point to.
  Uri get publicOrigin;
}
