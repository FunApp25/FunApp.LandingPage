/// Base exception for classified group data-source failures.
sealed class GroupDataSourceException implements Exception {
  /// Creates a classified group data-source exception.
  const GroupDataSourceException();
}

/// The group name was refused by server-side moderation; nothing was stored.
final class GroupNameNotAllowedException extends GroupDataSourceException {
  /// Creates a name-not-allowed exception.
  const GroupNameNotAllowedException();
}

/// The Worker rejected the submitted values.
final class GroupSubmissionRejectedException extends GroupDataSourceException {
  /// Creates a submission-rejected exception.
  const GroupSubmissionRejectedException();
}

/// The submission ID was reused with different details.
final class GroupSubmissionConflictException extends GroupDataSourceException {
  /// Creates a submission-conflict exception.
  const GroupSubmissionConflictException();
}

/// The Worker rate-limited the request.
final class GroupRateLimitedException extends GroupDataSourceException {
  /// Creates a rate-limited exception.
  const GroupRateLimitedException();
}

/// The Worker was unavailable, or the request outcome is unknown.
final class GroupServiceUnavailableException extends GroupDataSourceException {
  /// Creates an unavailable-service exception.
  const GroupServiceUnavailableException();
}

/// The invitation code is malformed, unknown or inactive.
final class GroupNotFoundException extends GroupDataSourceException {
  /// Creates a not-found exception.
  const GroupNotFoundException();
}

/// The response has no established classification or fails validation.
final class GroupUnexpectedDataSourceException
    extends GroupDataSourceException {
  /// Creates an unexpected-response exception.
  const GroupUnexpectedDataSourceException();
}
