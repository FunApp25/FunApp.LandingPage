part of 'group_registration_form_bloc.dart';

/// Raw form intents for the group registration workflow.
@freezed
sealed class GroupRegistrationFormEvent with _$GroupRegistrationFormEvent {
  /// Selects or clears the type of group.
  const factory GroupRegistrationFormEvent.typeOfGroupChanged(
    GroupType? typeOfGroup,
  ) = _TypeOfGroupChanged;

  /// Updates the required group name.
  const factory GroupRegistrationFormEvent.groupNameChanged(String groupName) =
      _GroupNameChanged;

  /// Updates the university or school; blank means absent.
  const factory GroupRegistrationFormEvent.schoolChanged(String school) =
      _SchoolChanged;

  /// Updates the optional city or town; blank means absent.
  const factory GroupRegistrationFormEvent.cityChanged(String city) =
      _CityChanged;

  /// Updates the required first name.
  const factory GroupRegistrationFormEvent.firstNameChanged(String firstName) =
      _FirstNameChanged;

  /// Updates the required last name.
  const factory GroupRegistrationFormEvent.lastNameChanged(String lastName) =
      _LastNameChanged;

  /// Updates the required organiser role.
  const factory GroupRegistrationFormEvent.roleChanged(String role) =
      _RoleChanged;

  /// Updates the required email address.
  const factory GroupRegistrationFormEvent.emailChanged(String email) =
      _EmailChanged;

  /// Selects or clears the optional approximate membership.
  const factory GroupRegistrationFormEvent.approximateMembersChanged(
    ApproximateMembership? approximateMembers,
  ) = _ApproximateMembersChanged;

  /// Adds or removes one intended use.
  const factory GroupRegistrationFormEvent.intendedUseToggled(
    GroupIntendedUse use, {
    required bool selected,
  }) = _IntendedUseToggled;

  /// Updates the optional marketing opt-in (true or false).
  const factory GroupRegistrationFormEvent.marketingConsentChanged({
    required bool marketingConsent,
  }) = _MarketingConsentChanged;

  /// Starts a fresh registration after one was issued an invitation.
  const factory GroupRegistrationFormEvent.anotherRequested() =
      _AnotherRequested;

  /// Attempts to submit the current draft.
  const factory GroupRegistrationFormEvent.submitted() = _Submitted;
}
