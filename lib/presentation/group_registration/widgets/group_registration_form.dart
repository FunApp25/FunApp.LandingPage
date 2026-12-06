import 'package:dartz/dartz.dart' show Either, Unit;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fun_app_landing_page/application/group_registration/group_registration_form_bloc/group_registration_form_bloc.dart';
import 'package:fun_app_landing_page/domain/core/failures/value_failure.dart';
import 'package:fun_app_landing_page/domain/group_registration/group_registration_failure.dart';
import 'package:fun_app_landing_page/domain/group_registration/group_registration_options.dart';
import 'package:fun_app_landing_page/l10n/app_localizations.dart';
import 'package:fun_app_landing_page/presentation/core/extensions/build_context_localizations_extension.dart';
import 'package:fun_app_landing_page/presentation/core/theme/app_colors.dart';
import 'package:fun_app_landing_page/presentation/core/theme/app_sizes.dart';
import 'package:fun_app_landing_page/presentation/core/theme/app_text_styles.dart';
import 'package:fun_app_landing_page/presentation/core/widgets/forms/branded_form_checkbox.dart';
import 'package:fun_app_landing_page/presentation/core/widgets/forms/branded_form_dropdown.dart';
import 'package:fun_app_landing_page/presentation/core/widgets/forms/branded_form_row.dart';
import 'package:fun_app_landing_page/presentation/core/widgets/forms/branded_form_text_field.dart';
import 'package:fun_app_landing_page/presentation/user_sign_up/widgets/user_sign_up_marketing_consent.dart';
import 'package:fun_app_landing_page/presentation/user_sign_up/widgets/user_sign_up_validation_message.dart';

/// Editable fields for the group registration workflow.
final class GroupRegistrationForm extends StatefulWidget {
  /// Creates the group form for the current [state].
  const GroupRegistrationForm({required this.state, super.key});

  /// Current application-owned form state.
  final GroupRegistrationFormState state;

  @override
  State<GroupRegistrationForm> createState() => _GroupRegistrationFormState();
}

final class _GroupRegistrationFormState extends State<GroupRegistrationForm> {
  final _groupNameController = TextEditingController();
  final _schoolController = TextEditingController();
  final _cityController = TextEditingController();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _roleController = TextEditingController();
  final _emailController = TextEditingController();
  final _groupNameFocus = FocusNode();
  final _schoolFocus = FocusNode();
  final _cityFocus = FocusNode();
  final _firstNameFocus = FocusNode();
  final _lastNameFocus = FocusNode();
  final _roleFocus = FocusNode();
  final _emailFocus = FocusNode();

  @override
  void didUpdateWidget(GroupRegistrationForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    final refusedName = widget.state.failure.fold(
      () => false,
      (failure) => failure is GroupNameNotAllowedFailure,
    );
    final wasRefused = oldWidget.state.failure.fold(
      () => false,
      (failure) => failure is GroupNameNotAllowedFailure,
    );

    if (refusedName && !wasRefused) {
      _groupNameFocus.requestFocus();
    } else if (widget.state.submitAttempts > oldWidget.state.submitAttempts &&
        !widget.state.registration.isValid) {
      _focusFirstInvalidTextField();
    }
  }

  @override
  void dispose() {
    for (final controller in [
      _groupNameController,
      _schoolController,
      _cityController,
      _firstNameController,
      _lastNameController,
      _roleController,
      _emailController,
    ]) {
      controller.dispose();
    }
    for (final node in [
      _groupNameFocus,
      _schoolFocus,
      _cityFocus,
      _firstNameFocus,
      _lastNameFocus,
      _roleFocus,
      _emailFocus,
    ]) {
      node.dispose();
    }
    super.dispose();
  }

  void _focusFirstInvalidTextField() {
    final registration = widget.state.registration;
    final invalid = <(bool, FocusNode)>[
      (registration.groupNameValidation.isLeft(), _groupNameFocus),
      (registration.schoolValidation.isLeft(), _schoolFocus),
      (registration.cityValidation.isLeft(), _cityFocus),
      (registration.firstNameValidation.isLeft(), _firstNameFocus),
      (registration.lastNameValidation.isLeft(), _lastNameFocus),
      (registration.roleValidation.isLeft(), _roleFocus),
      (registration.emailValidation.isLeft(), _emailFocus),
    ].where((entry) => entry.$1);

    if (invalid.isNotEmpty && registration.typeOfGroupValidation.isRight()) {
      invalid.first.$2.requestFocus();
    }
  }

  void _add(GroupRegistrationFormEvent event) =>
      context.read<GroupRegistrationFormBloc>().add(event);

  void _onTypeChanged(GroupType? type) {
    _add(GroupRegistrationFormEvent.typeOfGroupChanged(type));
    if (type != GroupType.universitySociety) {
      // Only a University society has a school; drop any stale value.
      _schoolController.clear();
      _add(const GroupRegistrationFormEvent.schoolChanged(''));
    }
  }

  String _typeLabel(AppLocalizations l10n, GroupType type) => switch (type) {
    GroupType.universitySociety => l10n.groupTypeUniversitySociety,
    GroupType.sportsClub => l10n.groupTypeSportsClub,
    GroupType.fitnessGroup => l10n.groupTypeFitnessGroup,
    GroupType.hobbyClub => l10n.groupTypeHobbyClub,
    GroupType.communityGroup => l10n.groupTypeCommunityGroup,
    GroupType.volunteeringGroup => l10n.groupTypeVolunteeringGroup,
    GroupType.faithOrCulturalGroup => l10n.groupTypeFaithOrCulturalGroup,
    GroupType.socialGroup => l10n.groupTypeSocialGroup,
    GroupType.other => l10n.groupTypeOther,
  };

  String _membershipLabel(
    AppLocalizations l10n,
    ApproximateMembership value,
  ) => switch (value) {
    ApproximateMembership.underTwentyFive => l10n.groupMembershipUnder25,
    ApproximateMembership.twentyFiveToHundred => l10n.groupMembership25To100,
    ApproximateMembership.hundredToThreeHundred => l10n.groupMembership100To300,
    ApproximateMembership.threeHundredPlus => l10n.groupMembership300Plus,
  };

  String _useLabel(AppLocalizations l10n, GroupIntendedUse use) =>
      switch (use) {
        GroupIntendedUse.runEvents => l10n.groupUseRunEvents,
        GroupIntendedUse.findNewMembers => l10n.groupUseFindMembers,
        GroupIntendedUse.promoteSocials => l10n.groupUsePromoteSocials,
        GroupIntendedUse.venueDiscounts => l10n.groupUseVenueDiscounts,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = widget.state;
    final registration = state.registration;
    final showErrors = state.hasAttemptedSubmit;
    final nameRefused = state.failure.fold(
      () => false,
      (failure) => failure is GroupNameNotAllowedFailure,
    );

    String? error(Either<ValueFailure<dynamic>, Unit> validation) =>
        showErrors ? userSignUpValidationMessage(l10n, validation) : null;

    Widget text({
      required String name,
      required TextEditingController controller,
      required FocusNode focusNode,
      required String label,
      required String hint,
      required String? errorText,
      required GroupRegistrationFormEvent Function(String) event,
      bool required = false,
      TextInputType? keyboardType,
      Iterable<String>? autofillHints,
    }) => BrandedFormTextField(
      fieldKey: Key('groupRegistration${name}Field'),
      controller: controller,
      focusNode: focusNode,
      label: label,
      semanticLabel: required
          ? l10n.userSignUpRequiredFieldSemantics(label)
          : l10n.userSignUpOptionalFieldSemantics(label),
      hint: hint,
      required: required,
      errorText: errorText,
      keyboardType: keyboardType,
      autofillHints: autofillHints,
      onChanged: (value) => _add(event(value)),
    );

    final fields = <Widget>[
      BrandedFormDropdown<GroupType>(
        fieldKey: const Key('groupRegistrationTypeField'),
        label: l10n.groupTypeLabel,
        semanticLabel: l10n.userSignUpRequiredFieldSemantics(
          l10n.groupTypeLabel,
        ),
        placeholder: l10n.groupTypePlaceholder,
        required: true,
        errorText: error(registration.typeOfGroupValidation),
        value: registration.typeOfGroup.toNullable(),
        options: [
          for (final type in GroupType.values)
            (value: type, label: _typeLabel(l10n, type)),
        ],
        optionKeys: {
          for (final type in GroupType.values)
            type: Key('groupRegistrationType-${type.name}'),
        },
        onChanged: _onTypeChanged,
      ),
      text(
        name: 'Name',
        controller: _groupNameController,
        focusNode: _groupNameFocus,
        label: l10n.groupNameLabel,
        hint: l10n.groupNamePlaceholder,
        required: true,
        errorText: nameRefused
            ? l10n.groupNameNotAllowed
            : error(registration.groupNameValidation),
        event: GroupRegistrationFormEvent.groupNameChanged,
      ),
      text(
        name: 'City',
        controller: _cityController,
        focusNode: _cityFocus,
        label: l10n.groupCityLabel,
        hint: l10n.groupCityPlaceholder,
        errorText: error(registration.cityValidation),
        event: GroupRegistrationFormEvent.cityChanged,
      ),
      if (registration.requiresSchool)
        text(
          name: 'School',
          controller: _schoolController,
          focusNode: _schoolFocus,
          label: l10n.groupSchoolLabel,
          hint: l10n.groupSchoolPlaceholder,
          required: true,
          errorText: error(registration.schoolValidation),
          event: GroupRegistrationFormEvent.schoolChanged,
        ),
      text(
        name: 'FirstName',
        controller: _firstNameController,
        focusNode: _firstNameFocus,
        label: l10n.groupFirstNameLabel,
        hint: l10n.userSignUpFirstNamePlaceholder,
        required: true,
        errorText: error(registration.firstNameValidation),
        keyboardType: TextInputType.name,
        autofillHints: const [AutofillHints.givenName],
        event: GroupRegistrationFormEvent.firstNameChanged,
      ),
      text(
        name: 'LastName',
        controller: _lastNameController,
        focusNode: _lastNameFocus,
        label: l10n.groupLastNameLabel,
        hint: l10n.userSignUpLastNamePlaceholder,
        required: true,
        errorText: error(registration.lastNameValidation),
        keyboardType: TextInputType.name,
        autofillHints: const [AutofillHints.familyName],
        event: GroupRegistrationFormEvent.lastNameChanged,
      ),
      text(
        name: 'Role',
        controller: _roleController,
        focusNode: _roleFocus,
        label: l10n.groupRoleLabel,
        hint: l10n.groupRolePlaceholder,
        required: true,
        errorText: error(registration.roleValidation),
        event: GroupRegistrationFormEvent.roleChanged,
      ),
      text(
        name: 'Email',
        controller: _emailController,
        focusNode: _emailFocus,
        label: l10n.userSignUpEmailLabel,
        hint: l10n.userSignUpEmailPlaceholder,
        required: true,
        errorText: error(registration.emailValidation),
        keyboardType: TextInputType.emailAddress,
        autofillHints: const [AutofillHints.email],
        event: GroupRegistrationFormEvent.emailChanged,
      ),
      BrandedFormDropdown<ApproximateMembership>(
        fieldKey: const Key('groupRegistrationMembershipField'),
        label: l10n.groupMembershipLabel,
        semanticLabel: l10n.userSignUpOptionalFieldSemantics(
          l10n.groupMembershipLabel,
        ),
        placeholder: l10n.groupMembershipPlaceholder,
        allowClear: true,
        clearOptionKey: const Key('groupRegistrationMembershipClear'),
        value: registration.approximateMembers.toNullable(),
        options: [
          for (final value in ApproximateMembership.values)
            (value: value, label: _membershipLabel(l10n, value)),
        ],
        optionKeys: {
          for (final value in ApproximateMembership.values)
            value: Key('groupRegistrationMembership-${value.name}'),
        },
        onChanged: (value) =>
            _add(GroupRegistrationFormEvent.approximateMembersChanged(value)),
      ),
    ];

    return LayoutBuilder(
      key: const Key('groupRegistrationForm'),
      builder: (context, constraints) {
        final twoColumns = constraints.maxWidth >= 760;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (
              var index = 0;
              index < fields.length;
              index += twoColumns ? 2 : 1
            ) ...[
              if (index > 0) const SizedBox(height: 16),
              BrandedFormRow(
                rowKey: Key('groupRegistrationRow${index ~/ 2}'),
                columnKey: Key('groupRegistrationColumn$index'),
                horizontal: twoColumns,
                leading: fields[index],
                trailing: twoColumns && index + 1 < fields.length
                    ? fields[index + 1]
                    : null,
              ),
            ],
            const SizedBox(height: 24),
            Semantics(
              key: const Key('groupRegistrationIntendedUses'),
              container: true,
              explicitChildNodes: true,
              label: l10n.groupIntendedUsesLabel,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.groupIntendedUsesLabel,
                    style: AppTextStyles.bodyFontStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      height: 16 / 12,
                      color: AppColors.warmCharcoal,
                    ),
                  ),
                  const SizedBox(height: 4),
                  DecoratedBox(
                    key: const Key('groupRegistrationIntendedUsesPanel'),
                    decoration: BoxDecoration(
                      color: AppColors.lightForeground,
                      borderRadius: BorderRadius.circular(AppSizes.cardRadius),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final use in GroupIntendedUse.values)
                            BrandedFormCheckbox(
                              semanticKey: Key('groupUse-${use.name}'),
                              focusKey: Key('groupUseFocus-${use.name}'),
                              visualKey: Key('groupUseVisual-${use.name}'),
                              label: _useLabel(l10n, use),
                              value: registration.intendedUses.contains(use),
                              onChanged: (selected) => _add(
                                GroupRegistrationFormEvent.intendedUseToggled(
                                  use,
                                  selected: selected,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            UserSignUpMarketingConsent(
              semanticId: 'group',
              label: l10n.userSignUpHereAndNowMarketingConsent,
              value: registration.marketingConsent,
              onChanged: (value) => _add(
                GroupRegistrationFormEvent.marketingConsentChanged(
                  marketingConsent: value,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
