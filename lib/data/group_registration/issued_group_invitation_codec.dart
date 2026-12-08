import 'dart:convert';

import 'package:fun_app_landing_page/domain/group_registration/entities/group_registration_receipt.dart';
import 'package:fun_app_landing_page/domain/group_registration/referral_code.dart';

/// Serializes only the public invitation fields.
String encodeIssuedInvitation(GroupRegistrationReceipt receipt) => jsonEncode({
  'referralCode': receipt.referralCode,
  'synchronization': receipt.synchronization.name,
  'invitationLink': receipt.invitationLink.toString(),
});

/// Restores a receipt, or returns null for anything that is not exactly a
/// well-formed invitation: storage is untrusted input.
GroupRegistrationReceipt? decodeIssuedInvitation(String? value) {
  try {
    final decoded = value == null ? null : jsonDecode(value);

    if (decoded is Map<String, dynamic>) {
      final code = ReferralCode.tryParse(
        decoded['referralCode'] is String
            ? decoded['referralCode'] as String
            : null,
      );
      final link = Uri.tryParse(
        decoded['invitationLink'] is String
            ? decoded['invitationLink'] as String
            : '',
      );
      final synchronization = GroupSynchronization.values
          .where((value) => value.name == decoded['synchronization'])
          .firstOrNull;

      if (code != null &&
          synchronization != null &&
          link != null &&
          (link.scheme == 'https' || link.scheme == 'http') &&
          link.host.isNotEmpty &&
          link.userInfo.isEmpty &&
          link.fragment == '/here-and-now?group=${code.value}') {
        return GroupRegistrationReceipt(
          referralCode: code.value,
          synchronization: synchronization,
          invitationLink: link,
        );
      }
    }
  } on FormatException {
    // Treated as absent below.
  }

  return null;
}
