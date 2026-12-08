import 'dart:async';
import 'dart:convert';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fun_app_landing_page/core/config/development_registration_transport.dart';
import 'package:fun_app_landing_page/data/group_registration/data_sources/group_registration_data_source_exception.dart';
import 'package:fun_app_landing_page/data/group_registration/data_sources/worker_group_registration_data_source.dart';
import 'package:fun_app_landing_page/data/group_registration/group_registration_repository.dart';
import 'package:fun_app_landing_page/data/group_registration/models/group_registration_dto.dart';
import 'package:fun_app_landing_page/data/group_registration/models/group_registration_request.dart';
import 'package:fun_app_landing_page/domain/core/value_objects/non_empty_single_line_text.dart';
import 'package:fun_app_landing_page/domain/group_registration/entities/group_registration.dart';
import 'package:fun_app_landing_page/domain/group_registration/entities/group_registration_receipt.dart';
import 'package:fun_app_landing_page/domain/group_registration/group_registration_failure.dart';
import 'package:fun_app_landing_page/domain/group_registration/group_registration_options.dart';
import 'package:fun_app_landing_page/domain/group_registration/referral_code.dart';
import 'package:http/http.dart' as http;

import '../../fixtures/group_registration/group_registration_test_support.dart';

const _submissionId = '0a0a0a0a-0a0a-4a0a-8a0a-0a0a0a0a0a0a';

void main() {
  group('request contract', () {
    test(
      'sends the exact required-only schema with marketingConsent false',
      () {
        final body = _request(validGroup());

        expect(body, {
          'submissionId': _submissionId,
          'typeOfGroup': 'Sports club',
          'groupName': 'Synthetic Hiking Club',
          'firstName': 'Alex',
          'lastName': 'Morgan',
          'role': 'Chair',
          'email': 'organiser@example.com',
          'marketingConsent': false,
        });
      },
    );

    test(
      'sends every optional field with canonical values in stable order',
      () {
        final body = _request(
          validGroup(type: GroupType.universitySociety).copyWith(
            city: some(NonEmptySingleLineText('Leeds')),
            approximateMembers: some(
              ApproximateMembership.hundredToFiveHundred,
            ),
            intendedUses: {
              GroupIntendedUse.venueDiscounts,
              GroupIntendedUse.runEvents,
            },
            marketingConsent: true,
          ),
        );

        expect(body, {
          'submissionId': _submissionId,
          'typeOfGroup': 'University society',
          'groupName': 'Synthetic Hiking Club',
          'school': 'Synthetic University',
          'city': 'Leeds',
          'firstName': 'Alex',
          'lastName': 'Morgan',
          'role': 'Chair',
          'email': 'organiser@example.com',
          'approximateMembers': '100-500',
          'intendedUses': ['Run events', 'Venue discounts'],
          'marketingConsent': true,
        });
      },
    );

    test('never sends a stale school for a non-university group', () {
      final body = _request(
        validGroup().copyWith(
          school: some(NonEmptySingleLineText('Left over from a switch')),
        ),
      );

      expect(body, isNot(contains('school')));
    });

    test('the Worker body limit leaves room for the largest valid form', () {
      final body = jsonEncode(
        _request(
          validGroup(type: GroupType.universitySociety).copyWith(
            groupName: NonEmptySingleLineText('g' * 120),
            school: some(NonEmptySingleLineText('s' * 256)),
            city: some(NonEmptySingleLineText('c' * 256)),
            role: NonEmptySingleLineText('r' * 256),
          ),
        ),
      );

      expect(utf8.encode(body).length, lessThan(16 * 1024));
    });
  });

  group('registration responses', () {
    for (final (status, body, synchronized) in [
      (201, {'referralCode': validCode, 'synchronization': 'complete'}, true),
      (200, {'referralCode': validCode, 'synchronization': 'complete'}, true),
      (202, {'referralCode': validCode, 'synchronization': 'pending'}, false),
    ]) {
      test(
        '$status maps to ${synchronized ? 'complete' : 'pending'}',
        () async {
          final result = await _source(
            (request) => _json(status, body),
          ).registerGroup(_dto());

          expect(result, (
            referralCode: validCode,
            isSynchronized: synchronized,
          ));
        },
      );
    }

    test('a pending 202 is never reported as synchronized', () async {
      final source = _source(
        (_) => _json(202, {
          'referralCode': validCode,
          'synchronization': 'complete',
        }),
      );

      await expectLater(
        source.registerGroup(_dto()),
        throwsA(isA<GroupUnexpectedDataSourceException>()),
      );
    });

    for (final body in [
      <String, Object?>{},
      {'referralCode': 'short', 'synchronization': 'complete'},
      {'referralCode': validCode, 'synchronization': 'maybe'},
      {'referralCode': 7, 'synchronization': 'complete'},
    ]) {
      test('rejects an invalid success body $body', () async {
        await expectLater(
          _source((_) => _json(201, body)).registerGroup(_dto()),
          throwsA(isA<GroupUnexpectedDataSourceException>()),
        );
      });
    }

    test('rejects a non-JSON success body', () async {
      await expectLater(
        _source(
          (_) => http.StreamedResponse(
            Stream.value(utf8.encode('<html>')),
            201,
          ),
        ).registerGroup(_dto()),
        throwsA(isA<GroupUnexpectedDataSourceException>()),
      );
    });

    for (final (status, code, matcher) in <(int, String?, Matcher)>[
      (400, 'group_name_not_allowed', isA<GroupNameNotAllowedException>()),
      (400, 'invalid_request', isA<GroupSubmissionRejectedException>()),
      (400, null, isA<GroupSubmissionRejectedException>()),
      (409, 'submission_conflict', isA<GroupSubmissionConflictException>()),
      (429, 'rate_limited', isA<GroupRateLimitedException>()),
      (500, 'unexpected', isA<GroupServiceUnavailableException>()),
      (503, 'service_unavailable', isA<GroupServiceUnavailableException>()),
      (418, null, isA<GroupUnexpectedDataSourceException>()),
    ]) {
      test('maps $status ${code ?? ''} to a classified exception', () async {
        await expectLater(
          _source(
            (_) => _json(status, {'code': code, 'requestId': 'r'}),
          ).registerGroup(_dto()),
          throwsA(matcher),
        );
      });
    }

    test(
      'a network failure or timeout is an unknown outcome, never retried',
      () async {
        var calls = 0;
        final failing = _source((_) {
          calls++;
          throw http.ClientException('offline');
        });
        await expectLater(
          failing.registerGroup(_dto()),
          throwsA(isA<GroupServiceUnavailableException>()),
        );
        expect(calls, 1);

        final hanging = _source(
          (request) async {
            await (request as http.AbortableRequest).abortTrigger;
            throw http.RequestAbortedException(request.url);
          },
          submissionTimeout: const Duration(milliseconds: 10),
        );
        await expectLater(
          hanging.registerGroup(_dto()),
          throwsA(isA<GroupServiceUnavailableException>()),
        );
      },
    );

    test(
      'posts JSON to the exact endpoint with no personal data in the URL',
      () async {
        late http.BaseRequest seen;
        await _source((request) {
          seen = request;
          return _json(201, {
            'referralCode': validCode,
            'synchronization': 'complete',
          });
        }).registerGroup(_dto());

        expect(seen.method, 'POST');
        expect(
          seen.url.toString(),
          'https://staging.funapp.world/api/registrations/society',
        );
        expect(seen.url.hasQuery, isFalse);
        expect(seen.headers['Content-Type'], 'application/json');
      },
    );
  });

  group('lookup', () {
    test('returns an approved name', () async {
      late Uri seen;
      final result = await _source((request) {
        seen = request.url;
        return _json(200, {
          'referralCode': validCode,
          'displayName': ' Hiking Society ',
        });
      }).resolveGroup(validCode);

      expect(
        seen.toString(),
        'https://staging.funapp.world/api/groups/$validCode',
      );
      expect(result, (referralCode: validCode, displayName: 'Hiking Society'));
    });

    test('treats a null or blank name as unapproved', () async {
      for (final name in [null, '', '  ']) {
        final result = await _source(
          (_) => _json(200, {'referralCode': validCode, 'displayName': name}),
        ).resolveGroup(validCode);

        expect(result.displayName, isNull);
      }
    });

    for (final status in [400, 404]) {
      test('$status is an invalid code', () async {
        await expectLater(
          _source((_) => _json(status, {'code': 'x'})).resolveGroup(validCode),
          throwsA(isA<GroupNotFoundException>()),
        );
      });
    }

    for (final status in [429, 500, 503]) {
      test('$status is a transient failure', () async {
        await expectLater(
          _source((_) => _json(status, {'code': 'x'})).resolveGroup(validCode),
          throwsA(isA<GroupServiceUnavailableException>()),
        );
      });
    }

    for (final body in [
      <String, Object?>{},
      {'referralCode': 'ZZZZZZZZZZ', 'displayName': null},
      {'referralCode': validCode, 'displayName': 5},
    ]) {
      test('does not trust a mismatched or malformed body $body', () async {
        await expectLater(
          _source((_) => _json(200, body)).resolveGroup(validCode),
          throwsA(isA<GroupUnexpectedDataSourceException>()),
        );
      });
    }

    test('a network failure is transient', () async {
      await expectLater(
        _source((_) => throw http.ClientException('offline'))
            .resolveGroup(validCode),
        throwsA(isA<GroupServiceUnavailableException>()),
      );
    });
  });

  group('repository', () {
    GroupRegistrationRepository repository(
      http.StreamedResponse Function(http.BaseRequest) handler, {
      RegistrationWorkerConfig? config,
    }) => GroupRegistrationRepository(_source(handler, config: config));

    test(
      'returns a complete receipt with the configured-origin invitation link',
      () async {
        final result =
            await repository(
              (_) => _json(201, {
                'referralCode': validCode,
                'synchronization': 'complete',
              }),
            ).registerGroup(
              submissionId: _submissionId,
              registration: validGroup(),
            );

        final receipt = result.getOrElse(
          () => throw StateError('expected right'),
        );
        expect(receipt.synchronization, GroupSynchronization.complete);
        expect(
          receipt.invitationLink.toString(),
          'https://staging.funapp.world/#/here-and-now?group=$validCode',
        );
      },
    );

    test('keeps the issued code and says pending for a 202', () async {
      final result =
          await repository(
            (_) => _json(202, {
              'referralCode': validCode,
              'synchronization': 'pending',
            }),
          ).registerGroup(
            submissionId: _submissionId,
            registration: validGroup(),
          );

      final receipt = result.getOrElse(
        () => throw StateError('expected right'),
      );
      expect(receipt.synchronization, GroupSynchronization.pending);
      expect(receipt.referralCode, validCode);
    });

    test(
      'local development links point at the Flutter dev origin, not the Worker',
      () async {
        final result =
            await repository(
              (_) => _json(201, {
                'referralCode': validCode,
                'synchronization': 'complete',
              }),
              config: LocalRegistrationWorkerConfig(
                baseUrl: 'http://localhost:8787',
              ),
            ).registerGroup(
              submissionId: _submissionId,
              registration: validGroup(),
            );

        expect(
          result
              .getOrElse(() => throw StateError('expected right'))
              .invitationLink
              .toString(),
          'http://localhost:7357/#/here-and-now?group=$validCode',
        );
      },
    );

    test('staging links stay on the staging origin', () async {
      final result =
          await repository(
            (_) => _json(201, {
              'referralCode': validCode,
              'synchronization': 'complete',
            }),
            config: StagingRegistrationWorkerConfig(),
          ).registerGroup(
            submissionId: _submissionId,
            registration: validGroup(),
          );

      expect(
        result
            .getOrElse(() => throw StateError('expected right'))
            .invitationLink
            .host,
        'staging.funapp.world',
      );
    });

    for (final (status, code, failure)
        in <(int, String, GroupRegistrationFailure)>[
          (
            400,
            'group_name_not_allowed',
            const GroupRegistrationFailure.groupNameNotAllowed(),
          ),
          (
            400,
            'invalid_request',
            const GroupRegistrationFailure.submissionRejected(),
          ),
          (
            409,
            'submission_conflict',
            const GroupRegistrationFailure.submissionConflict(),
          ),
          (429, 'rate_limited', const GroupRegistrationFailure.rateLimited()),
          (
            500,
            'unexpected',
            const GroupRegistrationFailure.serviceUnavailable(),
          ),
          (
            503,
            'service_unavailable',
            const GroupRegistrationFailure.serviceUnavailable(),
          ),
          (418, 'x', const GroupRegistrationFailure.unexpected()),
        ]) {
      test('maps $status $code to $failure', () async {
        final result =
            await repository(
              (_) => _json(status, {'code': code, 'requestId': 'r'}),
            ).registerGroup(
              submissionId: _submissionId,
              registration: validGroup(),
            );

        expect(
          result,
          left<GroupRegistrationFailure, GroupRegistrationReceipt>(failure),
        );
      });
    }

    test('refuses an invalid draft without any request', () async {
      var called = false;
      final result =
          await repository((_) {
            called = true;
            return _json(201, {});
          }).registerGroup(
            submissionId: _submissionId,
            registration: validGroup().copyWith(
              groupName: NonEmptySingleLineText(''),
            ),
          );

      expect(called, isFalse);
      expect(result.isLeft(), isTrue);
    });

    test(
      'resolves invalid and transient invitation failures distinctly',
      () async {
        final code = ReferralCode.tryParse(validCode)!;

        expect(
          (await repository((_) => _json(404, {})).resolveInvitation(code))
              .swap()
              .toOption(),
          some(GroupInvitationFailure.invalid),
        );
        expect(
          (await repository((_) => _json(503, {})).resolveInvitation(code))
              .swap()
              .toOption(),
          some(GroupInvitationFailure.unavailable),
        );
        expect(
          (await repository(
            (_) => throw http.ClientException('offline'),
          ).resolveInvitation(code)).swap().toOption(),
          some(GroupInvitationFailure.unavailable),
        );
      },
    );

    test(
      'an approved name is exposed and an unapproved one is absent',
      () async {
        final code = ReferralCode.tryParse(validCode)!;
        final named = await repository(
          (_) => _json(200, {
            'referralCode': validCode,
            'displayName': 'Hiking Society',
          }),
        ).resolveInvitation(code);
        final pending = await repository(
          (_) => _json(200, {'referralCode': validCode, 'displayName': null}),
        ).resolveInvitation(code);

        expect(
          named.toOption().bind((g) => g.displayName),
          some('Hiking Society'),
        );
        expect(
          pending.toOption().map((g) => g.displayName),
          some(none<String>()),
        );
      },
    );
  });

  group('configuration', () {
    test('local public origin must be loopback without a path', () {
      expect(
        () => LocalRegistrationWorkerConfig(
          baseUrl: 'http://localhost:8787',
          publicOrigin: 'https://funapp.world',
        ),
        throwsArgumentError,
      );
      expect(
        () => LocalRegistrationWorkerConfig(
          baseUrl: 'http://localhost:8787',
          publicOrigin: 'http://localhost:7357/app',
        ),
        throwsArgumentError,
      );
      expect(
        LocalRegistrationWorkerConfig(
          baseUrl: 'http://localhost:8787',
          publicOrigin: 'http://127.0.0.1:9000',
        ).publicOrigin.toString(),
        'http://127.0.0.1:9000',
      );
    });

    test('staging and the default local origin are fixed', () {
      expect(
        StagingRegistrationWorkerConfig().publicOrigin.toString(),
        'https://staging.funapp.world',
      );
      expect(
        LocalRegistrationWorkerConfig(baseUrl: 'http://localhost:8787')
            .publicOrigin
            .toString(),
        'http://localhost:7357',
      );
    });
  });
}

Map<String, Object> _request(GroupRegistration registration) =>
    GroupRegistrationRequest.fromDto(
      GroupRegistrationDto.fromValidDomain(
        submissionId: _submissionId,
        registration: registration,
      ),
    ).toJson();

GroupRegistrationDto _dto() => GroupRegistrationDto.fromValidDomain(
  submissionId: _submissionId,
  registration: validGroup(),
);

http.StreamedResponse _json(int status, Object? body) =>
    http.StreamedResponse(Stream.value(utf8.encode(jsonEncode(body))), status);

WorkerGroupRegistrationDataSource _source(
  FutureOr<http.StreamedResponse> Function(http.BaseRequest request) handler, {
  RegistrationWorkerConfig? config,
  Duration submissionTimeout = const Duration(seconds: 5),
}) => WorkerGroupRegistrationDataSource(
  client: _Client(handler),
  config: config ?? StagingRegistrationWorkerConfig(),
  submissionTimeout: submissionTimeout,
);

final class _Client extends http.BaseClient {
  _Client(this._handler);

  final FutureOr<http.StreamedResponse> Function(http.BaseRequest) _handler;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      _handler(request);
}
