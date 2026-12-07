import 'package:fun_app_landing_page/data/group_registration/issued_group_invitation_codec.dart';
import 'package:fun_app_landing_page/domain/group_registration/entities/group_registration_receipt.dart';
import 'package:web/web.dart' as web;

const _storageKey = 'funapp.groupRegistration.issuedInvitation.v1';

/// Forgets the invitation remembered in the current browser tab.
void clearIssuedInvitation() {
  try {
    web.window.sessionStorage.removeItem(_storageKey);
  } on Object {
    // Storage can be unavailable under restrictive browser privacy settings.
  }
}

/// Reads the invitation remembered in the current browser tab.
GroupRegistrationReceipt? readIssuedInvitation() {
  try {
    return decodeIssuedInvitation(
      web.window.sessionStorage.getItem(_storageKey),
    );
  } on Object {
    return null;
  }
}

/// Remembers [receipt] for a reload of the current browser tab.
void saveIssuedInvitation(GroupRegistrationReceipt receipt) {
  try {
    web.window.sessionStorage.setItem(
      _storageKey,
      encodeIssuedInvitation(receipt),
    );
  } on Object {
    // Recovery is a convenience; a storage failure must not fail registration.
  }
}
