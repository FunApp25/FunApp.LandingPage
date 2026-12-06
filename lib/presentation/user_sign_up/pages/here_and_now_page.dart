import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fun_app_landing_page/application/group_registration/group_invitation_cubit/group_invitation_cubit.dart';
import 'package:fun_app_landing_page/application/user_registration/here_and_now_registration_form_bloc/here_and_now_registration_form_bloc.dart';
import 'package:fun_app_landing_page/core/injection/injection.dart';
import 'package:fun_app_landing_page/presentation/core/routing/app_route_dependencies.dart';
import 'package:fun_app_landing_page/presentation/user_sign_up/models/user_sign_up.dart';
import 'package:fun_app_landing_page/presentation/user_sign_up/widgets/user_sign_up_page.dart';

/// Creates one Here & Now form BLoC for a route lifecycle.
typedef HereAndNowRegistrationFormBlocFactory =
    HereAndNowRegistrationFormBloc Function();

/// Creates one group invitation cubit for a route lifecycle.
typedef GroupInvitationCubitFactory = GroupInvitationCubit Function();

/// Dedicated Here & Now membership waitlist route.
@RoutePage()
final class HereAndNowPage extends StatelessWidget {
  /// Creates the Here & Now waitlist page.
  const HereAndNowPage({
    @QueryParam('group') this.groupCode,
    this.createBloc,
    this.createInvitationCubit,
    super.key,
  });

  /// Canonical internal route for the Here & Now waitlist.
  static const routeName = '/here-and-now';

  /// Group invitation code from the member's link, when any.
  final String? groupCode;

  /// Optional BLoC factory override for presentation tests.
  final HereAndNowRegistrationFormBlocFactory? createBloc;

  /// Optional invitation cubit factory override for presentation tests.
  final GroupInvitationCubitFactory? createInvitationCubit;

  @override
  Widget build(BuildContext context) {
    final dependencies = AppRouteDependencies.maybeOf(context);
    final blocFactory =
        createBloc ??
        dependencies?.createHereAndNowRegistrationFormBloc ??
        createDefaultHereAndNowRegistrationFormBloc;

    final invitationFactory =
        createInvitationCubit ??
        dependencies?.createGroupInvitationCubit ??
        createDefaultGroupInvitationCubit;

    return MultiBlocProvider(
      key: ValueKey(groupCode),
      providers: [
        BlocProvider(create: (_) => blocFactory()),
        BlocProvider(
          create: (_) {
            final cubit = invitationFactory();
            unawaited(cubit.resolve(groupCode));
            return cubit;
          },
        ),
      ],
      child: BlocListener<GroupInvitationCubit, GroupInvitationState>(
        // Only a selected invitation is ever submitted; removal clears it.
        listenWhen: (previous, current) =>
            previous.selectedCode != current.selectedCode,
        listener: (context, state) =>
            context.read<HereAndNowRegistrationFormBloc>().add(
              HereAndNowRegistrationFormEvent.referralCodeChanged(
                state.selectedCode,
              ),
            ),
        child:
            BlocSelector<
              HereAndNowRegistrationFormBloc,
              HereAndNowRegistrationFormState,
              bool
            >(
              selector: _submissionSucceeded,
              builder: (context, submissionSucceeded) => UserSignUpPage(
                experience: UserSignUpExperience.hereAndNow,
                showConfirmedSuccess: submissionSucceeded,
              ),
            ),
      ),
    );
  }

  bool _submissionSucceeded(HereAndNowRegistrationFormState state) =>
      state.submissionResult.fold(
        () => false,
        (result) => result.isRight(),
      );
}
