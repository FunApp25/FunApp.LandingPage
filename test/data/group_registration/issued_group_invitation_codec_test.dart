import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:fun_app_landing_page/data/group_registration/issued_group_invitation_codec.dart';
import 'package:fun_app_landing_page/domain/group_registration/entities/group_registration_receipt.dart';

import '../../fixtures/group_registration/group_registration_test_support.dart';

void main() {
  test('round-trips an invitation and stores only public fields', () {
    final encoded = encodeIssuedInvitation(receipt());

    expect(
      (jsonDecode(encoded) as Map<String, dynamic>).keys,
      unorderedEquals(['referralCode', 'synchronization', 'invitationLink']),
    );
    expect(decodeIssuedInvitation(encoded), receipt());
  });

  test('preserves a pending synchronization', () {
    final pending = receipt(synchronization: GroupSynchronization.pending);

    expect(
      decodeIssuedInvitation(encodeIssuedInvitation(pending))?.synchronization,
      GroupSynchronization.pending,
    );
  });

  String entry({
    Object? code = validCode,
    Object? sync = 'complete',
    Object? link = 'https://funapp.world/#/here-and-now?group=$validCode',
  }) => jsonEncode({
    'referralCode': code,
    'synchronization': sync,
    'invitationLink': link,
  });

  for (final (name, value) in <(String, String?)>[
    ('null', null),
    ('empty', ''),
    ('not JSON', '{'),
    ('a JSON array', '[]'),
    ('a malformed code', entry(code: 'short')),
    ('a non-string code', entry(code: 5)),
    ('an unknown synchronization', entry(sync: 'confirmed')),
    ('a missing synchronization', entry(sync: null)),
    (
      'a link for another code',
      entry(link: 'https://funapp.world/#/here-and-now?group=ZZZZZZZZZZ'),
    ),
    (
      'a link to another route',
      entry(link: 'https://funapp.world/#/privacy?group=$validCode'),
    ),
    ('a script link', entry(link: 'javascript:alert(1)')),
    (
      'a link with credentials',
      entry(
        link: 'https://user:pw@funapp.world/#/here-and-now?group=$validCode',
      ),
    ),
    (
      'a link with no host',
      entry(link: 'https:///#/here-and-now?group=$validCode'),
    ),
    ('a non-string link', entry(link: 7)),
  ]) {
    test('discards $name', () {
      expect(decodeIssuedInvitation(value), isNull);
    });
  }

  test('canonicalizes a lower-case stored code', () {
    final restored = decodeIssuedInvitation(
      entry(code: validCode.toLowerCase()),
    );

    expect(restored?.referralCode, validCode);
  });
}
