import 'package:bloc/bloc.dart';
import 'package:dartz/dartz.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:fun_app_landing_page/domain/group_registration/entities/group_invitation.dart';
import 'package:fun_app_landing_page/domain/group_registration/group_registration_failure.dart';
import 'package:fun_app_landing_page/domain/group_registration/group_registration_repository_interface.dart';
import 'package:fun_app_landing_page/domain/group_registration/referral_code.dart';

part 'group_invitation_cubit.freezed.dart';
part 'group_invitation_state.dart';

/// Resolves a group invitation link and lets the member remove it.
///
/// Only [GroupInvitationState.selectedCode] may be submitted with a Here & Now
/// registration. A failed lookup never selects a code.
class GroupInvitationCubit extends Cubit<GroupInvitationState> {
  /// Creates a cubit backed by a provider-neutral repository.
  GroupInvitationCubit(this._repository)
    : super(const GroupInvitationState.absent());

  final GroupRegistrationRepositoryInterface _repository;

  /// Resolves [rawCode] from the link; null or blank means no invitation.
  Future<void> resolve(String? rawCode) async {
    if (rawCode != null && rawCode.trim().isNotEmpty) {
      final code = ReferralCode.tryParse(rawCode);

      if (code == null) {
        emit(const GroupInvitationState.invalid());
      } else {
        emit(GroupInvitationState.resolving(code));
        final result = await _repository.resolveInvitation(code);

        // The member may have removed the invitation, or left the page,
        // while it resolved.
        if (!isClosed && state is GroupInvitationResolving) {
          emit(
            result.fold(
              (failure) => failure == GroupInvitationFailure.invalid
                  ? const GroupInvitationState.invalid()
                  : GroupInvitationState.unavailable(code),
              GroupInvitationState.selected,
            ),
          );
        }
      }
    }
  }

  /// Retries a lookup that failed transiently.
  Future<void> retry() async {
    if (state case GroupInvitationUnavailable(:final code)) {
      await resolve(code.value);
    }
  }

  /// Removes the association, so no code is submitted.
  void remove() => emit(const GroupInvitationState.removed());
}
