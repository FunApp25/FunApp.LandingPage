import 'dart:async';
import 'dart:convert';

import 'package:fun_app_landing_page/core/config/development_registration_transport.dart';
import 'package:fun_app_landing_page/data/group_registration/data_sources/group_registration_data_source_exception.dart';
import 'package:fun_app_landing_page/data/group_registration/data_sources/group_registration_data_source_interface.dart';
import 'package:fun_app_landing_page/data/group_registration/models/group_registration_dto.dart';
import 'package:fun_app_landing_page/data/group_registration/models/group_registration_request.dart';
import 'package:fun_app_landing_page/domain/group_registration/referral_code.dart';
import 'package:http/http.dart' as http;

/// Exact first-party group registration endpoint.
const groupRegistrationEndpointPath = '/api/registrations/society';

/// Exact first-party group lookup path prefix.
const groupLookupEndpointPathPrefix = '/api/groups/';

/// Maximum duration of one group registration submission.
const defaultGroupRegistrationTimeout = Duration(seconds: 15);

/// Maximum duration of one invitation lookup.
const defaultGroupLookupTimeout = Duration(seconds: 10);

/// Largest accepted response body, far above the Worker's tiny JSON replies.
const int _maxResponseBytes = 4 * 1024;

/// Group data source backed by Fun App's first-party Worker.
final class WorkerGroupRegistrationDataSource
    implements GroupRegistrationDataSourceInterface {
  /// Creates a Worker-backed source with an injected client and trusted origin.
  factory WorkerGroupRegistrationDataSource({
    required http.Client client,
    required RegistrationWorkerConfig config,
    Duration submissionTimeout = defaultGroupRegistrationTimeout,
    Duration lookupTimeout = defaultGroupLookupTimeout,
  }) => WorkerGroupRegistrationDataSource._(
    client,
    config,
    submissionTimeout,
    lookupTimeout,
  );

  const WorkerGroupRegistrationDataSource._(
    this._client,
    this._config,
    this._submissionTimeout,
    this._lookupTimeout,
  );

  final http.Client _client;
  final RegistrationWorkerConfig _config;
  final Duration _submissionTimeout;
  final Duration _lookupTimeout;

  @override
  Uri get publicOrigin => _config.publicOrigin;

  @override
  Future<GroupRegistrationAcknowledgement> registerGroup(
    GroupRegistrationDto registration,
  ) async {
    final response = await _send(
      'POST',
      _config.endpoint(groupRegistrationEndpointPath),
      _submissionTimeout,
      body: jsonEncode(
        GroupRegistrationRequest.fromDto(registration).toJson(),
      ),
    );

    return switch (response.statusCode) {
      200 || 201 => _acknowledgement(response, expectComplete: true),
      202 => _acknowledgement(response, expectComplete: false),
      400 =>
        _errorCode(response) == 'group_name_not_allowed'
            ? throw const GroupNameNotAllowedException()
            : throw const GroupSubmissionRejectedException(),
      409 => throw const GroupSubmissionConflictException(),
      429 => throw const GroupRateLimitedException(),
      500 || 503 => throw const GroupServiceUnavailableException(),
      _ => throw const GroupUnexpectedDataSourceException(),
    };
  }

  @override
  Future<GroupLookupResult> resolveGroup(String referralCode) async {
    final response = await _send(
      'GET',
      _config.endpoint(
        '$groupLookupEndpointPathPrefix${Uri.encodeComponent(referralCode)}',
      ),
      _lookupTimeout,
    );

    return switch (response.statusCode) {
      200 => _lookupResult(response, requestedCode: referralCode),
      400 || 404 => throw const GroupNotFoundException(),
      429 || 500 || 503 => throw const GroupServiceUnavailableException(),
      _ => throw const GroupUnexpectedDataSourceException(),
    };
  }

  /// Sends one request with a hard timeout and returns the bounded body.
  ///
  /// Any transport failure is an unknown outcome and is never retried here.
  Future<({int statusCode, String body})> _send(
    String method,
    Uri url,
    Duration timeout, {
    String? body,
  }) async {
    final abortCompleter = Completer<void>();
    final timer = Timer(timeout, abortCompleter.complete);
    final request = http.AbortableRequest(
      method,
      url,
      abortTrigger: abortCompleter.future,
    );

    if (body != null) {
      request
        ..headers['Content-Type'] = 'application/json'
        ..body = body;
    }

    try {
      final response = await _client.send(request);
      final bytes = <int>[];
      await for (final chunk in response.stream) {
        if (bytes.length <= _maxResponseBytes) {
          bytes.addAll(chunk);
        }
      }

      return (
        statusCode: response.statusCode,
        body: bytes.length > _maxResponseBytes
            ? ''
            : utf8.decode(bytes, allowMalformed: true),
      );
    } on http.RequestAbortedException {
      throw const GroupServiceUnavailableException();
    } on http.ClientException {
      throw const GroupServiceUnavailableException();
    } finally {
      timer.cancel();
    }
  }

  GroupRegistrationAcknowledgement _acknowledgement(
    ({int statusCode, String body}) response, {
    required bool expectComplete,
  }) {
    final json = _jsonObject(response.body);
    final rawCode = json?['referralCode'];
    final referralCode = ReferralCode.tryParse(
      rawCode is String ? rawCode : null,
    );
    final synchronization = json?['synchronization'];

    if (referralCode != null &&
        synchronization == (expectComplete ? 'complete' : 'pending')) {
      return (
        referralCode: referralCode.value,
        isSynchronized: expectComplete,
      );
    } else {
      throw const GroupUnexpectedDataSourceException();
    }
  }

  GroupLookupResult _lookupResult(
    ({int statusCode, String body}) response, {
    required String requestedCode,
  }) {
    final json = _jsonObject(response.body);
    final rawCode = json?['referralCode'];
    final referralCode = ReferralCode.tryParse(
      rawCode is String ? rawCode : null,
    );
    final displayName = json?['displayName'];

    if (referralCode != null &&
        referralCode.value == requestedCode &&
        (displayName == null || displayName is String)) {
      final name = (displayName as String?)?.trim();

      return (
        referralCode: referralCode.value,
        displayName: name == null || name.isEmpty ? null : name,
      );
    } else {
      throw const GroupUnexpectedDataSourceException();
    }
  }

  String? _errorCode(({int statusCode, String body}) response) {
    final code = _jsonObject(response.body)?['code'];
    return code is String ? code : null;
  }

  Map<String, Object?>? _jsonObject(String body) {
    try {
      final decoded = jsonDecode(body);
      return decoded is Map<String, Object?> ? decoded : null;
    } on FormatException {
      return null;
    }
  }
}
