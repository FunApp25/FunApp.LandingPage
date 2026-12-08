// Descriptive conditional-import filenames keep the browser boundary explicit.
// ignore_for_file: lines_longer_than_80_chars

import 'package:fun_app_landing_page/data/group_registration/session_issued_group_invitation_store_stub.dart'
    if (dart.library.js_interop) 'session_issued_group_invitation_store_web.dart'
    as implementation;
import 'package:fun_app_landing_page/domain/group_registration/entities/group_registration_receipt.dart';
import 'package:fun_app_landing_page/domain/group_registration/issued_group_invitation_store_interface.dart';

/// Browser-tab-scoped store for the invitation a registration issued.
final class SessionIssuedGroupInvitationStore
    implements IssuedGroupInvitationStoreInterface {
  /// Creates the store.
  const SessionIssuedGroupInvitationStore();

  @override
  void clear() => implementation.clearIssuedInvitation();

  @override
  GroupRegistrationReceipt? read() => implementation.readIssuedInvitation();

  @override
  void save(GroupRegistrationReceipt receipt) =>
      implementation.saveIssuedInvitation(receipt);
}
