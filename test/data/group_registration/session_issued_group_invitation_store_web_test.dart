@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:fun_app_landing_page/data/group_registration/session_issued_group_invitation_store.dart';
import 'package:web/web.dart' as web;

import '../../fixtures/group_registration/group_registration_test_support.dart';

void main() {
  const key = 'funapp.groupRegistration.issuedInvitation.v1';
  const store = SessionIssuedGroupInvitationStore();

  setUp(store.clear);
  tearDown(store.clear);

  test('saves, reads and clears the invitation in session storage', () {
    expect(store.read(), isNull);

    store.save(receipt());

    expect(store.read(), receipt());
    expect(web.window.sessionStorage.getItem(key), isNotNull);
    expect(web.window.localStorage.getItem(key), isNull);

    store.clear();

    expect(store.read(), isNull);
  });

  test('ignores tampered storage', () {
    web.window.sessionStorage.setItem(key, '{"referralCode":"nope"}');

    expect(store.read(), isNull);
  });
}
