import 'package:bloc/bloc.dart';
import 'package:dartz/dartz.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:fun_app_landing_page/domain/core/submission_id.dart';
import 'package:fun_app_landing_page/domain/core/value_objects/email_address.dart';
import 'package:fun_app_landing_page/domain/core/value_objects/non_empty_single_line_text.dart';
import 'package:fun_app_landing_page/domain/core/value_objects/personal_name.dart';
import 'package:fun_app_landing_page/domain/group_registration/entities/group_registration.dart';
import 'package:fun_app_landing_page/domain/group_registration/entities/group_registration_receipt.dart';
import 'package:fun_app_landing_page/domain/group_registration/group_registration_failure.dart';
import 'package:fun_app_landing_page/domain/group_registration/group_registration_options.dart';
import 'package:fun_app_landing_page/domain/group_registration/group_registration_repository_interface.dart';
import 'package:fun_app_landing_page/domain/group_registration/issued_group_invitation_store_interface.dart';

part 'group_registration_form_bloc.freezed.dart';
part 'group_registration_form_event.dart';
part 'group_registration_form_state.dart';

/// Owns the group registration draft and its idempotent submission workflow.
///
/// One submission ID identifies one logical registration. A retry of the same
/// draft reuses it, so a timeout can never create a second group. A new ID is
/// issued only when the organiser changes the draft after an attempt whose
/// outcome may have been stored; reusing the ID would then be a conflict.
class GroupRegistrationFormBloc
    extends Bloc<GroupRegistrationFormEvent, GroupRegistrationFormState> {
  /// Creates a BLoC, optionally preselecting [initialTypeOfGroup].
  GroupRegistrationFormBloc(
    this._repository, {
    GroupType? initialTypeOfGroup,
    String Function()? generateSubmissionId,
    IssuedGroupInvitationStoreInterface? store,
  }) : _generateSubmissionId = generateSubmissionId ?? newSubmissionId,
       _initialTypeOfGroup = initialTypeOfGroup,
       _store = store,
       super(
         _initialState(
           initialTypeOfGroup,
           generateSubmissionId ?? newSubmissionId,
           store,
         ),
       ) {
    on<_TypeOfGroupChanged>(
      (event, emit) => _change(
        emit,
        state.registration.copyWith(typeOfGroup: optionOf(event.typeOfGroup)),
      ),
    );
    on<_GroupNameChanged>(
      (event, emit) => _change(
        emit,
        state.registration.copyWith(
          groupName: NonEmptySingleLineText(event.groupName),
        ),
      ),
    );
    on<_SchoolChanged>(
      (event, emit) => _change(
        emit,
        state.registration.copyWith(school: _optionalText(event.school)),
      ),
    );
    on<_CityChanged>(
      (event, emit) => _change(
        emit,
        state.registration.copyWith(city: _optionalText(event.city)),
      ),
    );
    on<_FirstNameChanged>(
      (event, emit) => _change(
        emit,
        state.registration.copyWith(firstName: PersonalName(event.firstName)),
      ),
    );
    on<_LastNameChanged>(
      (event, emit) => _change(
        emit,
        state.registration.copyWith(lastName: PersonalName(event.lastName)),
      ),
    );
    on<_RoleChanged>(
      (event, emit) => _change(
        emit,
        state.registration.copyWith(role: NonEmptySingleLineText(event.role)),
      ),
    );
    on<_EmailChanged>(
      (event, emit) => _change(
        emit,
        state.registration.copyWith(email: EmailAddress(event.email)),
      ),
    );
    on<_ApproximateMembersChanged>(
      (event, emit) => _change(
        emit,
        state.registration.copyWith(
          approximateMembers: optionOf(event.approximateMembers),
        ),
      ),
    );
    on<_IntendedUseToggled>(
      (event, emit) => _change(
        emit,
        state.registration.copyWith(
          intendedUses: {
            for (final use in state.registration.intendedUses)
              if (use != event.use) use,
            if (event.selected) event.use,
          },
        ),
      ),
    );
    on<_MarketingConsentChanged>(
      (event, emit) => _change(
        emit,
        state.registration.copyWith(marketingConsent: event.marketingConsent),
      ),
    );
    on<_Submitted>(_onSubmitted);
    on<_AnotherRequested>(_onAnotherRequested);
  }

  final GroupRegistrationRepositoryInterface _repository;
  final String Function() _generateSubmissionId;
  final GroupType? _initialTypeOfGroup;
  final IssuedGroupInvitationStoreInterface? _store;

  /// A reload of the same tab shows the invitation issued earlier, so an
  /// issued code is never lost; otherwise the form starts empty.
  static GroupRegistrationFormState _initialState(
    GroupType? initialTypeOfGroup,
    String Function() generateSubmissionId,
    IssuedGroupInvitationStoreInterface? store,
  ) {
    final restored = store?.read();
    final initial = GroupRegistrationFormState.initial(
      registration: GroupRegistration.empty(typeOfGroup: initialTypeOfGroup),
      submissionId: generateSubmissionId(),
    );

    return restored == null
        ? initial
        : initial.copyWith(submissionResult: some(right(restored)));
  }

  void _onAnotherRequested(
    _AnotherRequested event,
    Emitter<GroupRegistrationFormState> emit,
  ) {
    _store?.clear();
    emit(
      _initialState(_initialTypeOfGroup, _generateSubmissionId, null),
    );
  }

  Future<void> _onSubmitted(
    _Submitted event,
    Emitter<GroupRegistrationFormState> emit,
  ) async {
    if (!state.isSubmitting && !state.isSucceeded) {
      final attemptedState = state.copyWith(
        hasAttemptedSubmit: true,
        submitAttempts: state.submitAttempts + 1,
        submissionResult: none(),
      );

      if (state.registration.isValid) {
        final draft = state.registration;
        final canReuseId =
            state.lastAttempt.isNone() ||
            state.lastAttempt == some(draft) ||
            state.lastAttemptWasDefinitelyNotStored;
        final submissionId = canReuseId
            ? state.submissionId
            : _generateSubmissionId();
        emit(
          attemptedState.copyWith(
            isSubmitting: true,
            submissionId: submissionId,
          ),
        );

        final result = await _repository.registerGroup(
          submissionId: submissionId,
          registration: draft,
        );

        result.map(
          (receipt) => _store?.save(receipt),
        );
        emit(
          state.copyWith(
            isSubmitting: false,
            submissionResult: some(result),
            lastAttempt: some(draft),
            // Only a definite refusal proves nothing was stored.
            lastAttemptWasDefinitelyNotStored: result.fold(
              (failure) =>
                  failure is GroupNameNotAllowedFailure ||
                  failure is GroupSubmissionRejectedFailure,
              (_) => false,
            ),
          ),
        );
      } else {
        emit(attemptedState);
      }
    }
  }

  void _change(
    Emitter<GroupRegistrationFormState> emit,
    GroupRegistration registration,
  ) => emit(
    state.copyWith(
      registration: registration,
      submissionResult: state.isSucceeded ? state.submissionResult : none(),
    ),
  );

  Option<NonEmptySingleLineText> _optionalText(String input) =>
      input.trim().isEmpty ? none() : some(NonEmptySingleLineText(input));
}
