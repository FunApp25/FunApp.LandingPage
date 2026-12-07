import 'package:fun_app_landing_page/domain/group_registration/entities/group_registration_receipt.dart';

/// Browser-tab-scoped recovery of the invitation a group registration issued.
///
/// It holds only the public referral code, its synchronization state and the
/// link built from them: no name, email or other personal information.
abstract interface class IssuedGroupInvitationStoreInterface {
  /// The invitation issued earlier in this tab, or null.
  GroupRegistrationReceipt? read();

  /// Remembers [receipt] for a reload of the same tab.
  void save(GroupRegistrationReceipt receipt);

  /// Forgets the remembered invitation.
  void clear();
}
