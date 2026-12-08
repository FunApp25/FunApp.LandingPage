part of 'group_registration_form_bloc.dart';

/// Editable group draft, submission identity and settled submission result.
@freezed
abstract class GroupRegistrationFormState with _$GroupRegistrationFormState {
  /// Creates a [GroupRegistrationFormState].
  const factory GroupRegistrationFormState({
    required GroupRegistration registration,

    /// Idempotency key of the current logical submission.
    required String submissionId,
    required bool hasAttemptedSubmit,

    /// Counts submit intents so the UI can react to every invalid attempt.
    required int submitAttempts,
    required bool isSubmitting,
    required Option<Either<GroupRegistrationFailure, GroupRegistrationReceipt>>
    submissionResult,

    /// The draft most recently sent, when any.
    required Option<GroupRegistration> lastAttempt,
    required bool lastAttemptWasDefinitelyNotStored,
  }) = _GroupRegistrationFormState;

  const GroupRegistrationFormState._();

  /// Creates the initial incomplete form state.
  factory GroupRegistrationFormState.initial({
    required GroupRegistration registration,
    required String submissionId,
  }) => GroupRegistrationFormState(
    registration: registration,
    submissionId: submissionId,
    hasAttemptedSubmit: false,
    submitAttempts: 0,
    isSubmitting: false,
    submissionResult: none(),
    lastAttempt: none(),
    lastAttemptWasDefinitelyNotStored: false,
  );

  /// Whether the registration was stored and a receipt is available.
  bool get isSucceeded => submissionResult.fold(
    () => false,
    (result) => result.isRight(),
  );

  /// The stored registration's receipt, when any.
  Option<GroupRegistrationReceipt> get receipt =>
      submissionResult.bind((result) => result.fold((_) => none(), some));

  /// The latest settled failure, when any.
  Option<GroupRegistrationFailure> get failure =>
      submissionResult.bind((result) => result.fold(some, (_) => none()));

  /// Whether the latest attempt was refused by group-name moderation.
  bool get isGroupNameRefused => failure.fold(
    () => false,
    (failure) => failure is GroupNameNotAllowedFailure,
  );
}
