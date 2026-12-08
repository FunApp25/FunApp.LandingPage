import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final index = File('web/index.html').readAsStringSync();

  test('inlines the generated Flutter bootstrap through the template', () {
    expect(index, contains('{{flutter_bootstrap_js}}'));
    expect(index, isNot(contains('src="flutter_bootstrap.js"')));
  });

  test('keeps the exact metadata the staging preparation tool rewrites', () {
    expect(
      index,
      contains('<meta name="robots" content="index, follow">'),
    );
    expect(
      index,
      contains('<link rel="canonical" href="https://funapp.world/">'),
    );
    // Absolute production URLs elsewhere would survive staging preparation.
    expect(
      RegExp('https://funapp.world').allMatches(index),
      hasLength(1),
    );
  });

  test('describes the product consistently in HTML and the web manifest', () {
    final manifest = jsonDecode(
      File('web/manifest.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final description = RegExp(
      '<meta name="description" content="([^"]+)">',
    ).firstMatch(index)!.group(1);

    expect(description, manifest['description']);
    expect(description, isNot('The public website for Fun App.'));
    expect(index, contains('<meta property="og:description" content='));
  });

  test('provides a loading shell that Flutter removes on its first frame', () {
    expect(
      index,
      contains('<meta name="viewport" content="width=device-width'),
    );
    expect(index, contains('id="funapp-shell"'));
    expect(index, contains("'flutter-first-frame'"));
    expect(index, contains('prefers-reduced-motion: no-preference'));
  });
}
