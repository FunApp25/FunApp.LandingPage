import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fun_app_landing_page/application/group_registration/group_registration_form_bloc/group_registration_form_bloc.dart';
import 'package:fun_app_landing_page/domain/group_registration/group_registration_failure.dart';
import 'package:fun_app_landing_page/presentation/core/extensions/build_context_localizations_extension.dart';
import 'package:fun_app_landing_page/presentation/core/theme/app_colors.dart';
import 'package:fun_app_landing_page/presentation/group_registration/widgets/group_registration_form.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/venue/venue_lead_action_footer.dart';
import 'package:fun_app_landing_page/presentation/legal/widgets/legal_document_links.dart';

/// Connects the group form to its BLoC and owns submission status messages.
final class GroupRegistrationFormRegion extends StatelessWidget {
  /// Creates the group form region.
  const GroupRegistrationFormRegion({super.key});

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<GroupRegistrationFormBloc, GroupRegistrationFormState>(
        builder: (context, state) {
          final l10n = context.l10n;
          // A refused name is reported on the name field, not here.
          final message = state.failure.fold<String?>(
            () => null,
            (failure) => switch (failure) {
              GroupNameNotAllowedFailure() => null,
              GroupSubmissionRejectedFailure() => l10n.groupSubmissionRejected,
              GroupSubmissionConflictFailure() => l10n.groupSubmissionConflict,
              GroupRateLimitedFailure() => l10n.groupSubmissionRateLimited,
              GroupServiceUnavailableFailure() ||
              GroupUnexpectedFailure() => l10n.groupSubmissionFailure,
            },
          );

          return Column(
            key: const Key('groupRegistrationFormRegion'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GroupRegistrationForm(state: state),
              LayoutBuilder(
                builder: (context, constraints) =>
                    SizedBox(height: constraints.maxWidth < 600 ? 40 : 64),
              ),
              const LegalDocumentLinks(),
              const SizedBox(height: 16),
              VenueLeadActionFooter(
                keyPrefix: 'groupRegistration',
                isSubmitting: state.isSubmitting,
                hasSubmissionFailure: message != null,
                failureMessage: message,
                submitLabel: l10n.groupSubmit,
                bookingBackgroundColor: AppColors.lightForeground,
                onSubmit: () => context.read<GroupRegistrationFormBloc>().add(
                  const GroupRegistrationFormEvent.submitted(),
                ),
              ),
            ],
          );
        },
      );
}
