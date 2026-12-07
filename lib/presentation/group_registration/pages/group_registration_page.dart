import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fun_app_landing_page/application/group_registration/group_registration_form_bloc/group_registration_form_bloc.dart';
import 'package:fun_app_landing_page/core/injection/injection.dart';
import 'package:fun_app_landing_page/domain/group_registration/group_registration_options.dart';
import 'package:fun_app_landing_page/presentation/core/extensions/build_context_localizations_extension.dart';
import 'package:fun_app_landing_page/presentation/core/routing/app_route_dependencies.dart';
import 'package:fun_app_landing_page/presentation/core/routing/app_router.dart';
import 'package:fun_app_landing_page/presentation/core/theme/app_colors.dart';
import 'package:fun_app_landing_page/presentation/core/theme/app_sizes.dart';
import 'package:fun_app_landing_page/presentation/core/theme/app_text_styles.dart';
import 'package:fun_app_landing_page/presentation/core/utils/app_assets.dart';
import 'package:fun_app_landing_page/presentation/core/widgets/viewport_footer_scroll_view.dart';
import 'package:fun_app_landing_page/presentation/group_registration/widgets/group_registration_form_region.dart';
import 'package:fun_app_landing_page/presentation/group_registration/widgets/group_registration_success.dart';
import 'package:fun_app_landing_page/presentation/landing/navigation/landing_section_target.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/footer/landing_footer.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/header/landing_header.dart';
import 'package:fun_app_landing_page/presentation/landing/shared/widgets/section_eyebrow.dart';
import 'package:fun_app_landing_page/presentation/landing/theme/landing_motion.dart';
import 'package:fun_app_landing_page/presentation/landing/theme/landing_text_styles.dart';
import 'package:fun_app_landing_page/presentation/user_sign_up/models/user_sign_up.dart';
import 'package:fun_app_landing_page/presentation/user_sign_up/utils/open_user_sign_up_experience.dart';

/// Creates one group registration BLoC for a route lifecycle.
typedef GroupRegistrationFormBlocFactory = GroupRegistrationFormBloc Function(
  GroupType? initialTypeOfGroup,
);

/// Standard group registration route.
@RoutePage()
final class GroupsPage extends StatelessWidget {
  /// Creates the standard group registration page.
  const GroupsPage({this.createBloc, super.key});

  /// Canonical internal route for standard group registration.
  static const routeName = '/groups';

  /// Optional BLoC factory override for presentation tests.
  final GroupRegistrationFormBlocFactory? createBloc;

  @override
  Widget build(BuildContext context) => _GroupRegistrationRoute(
    createBloc: createBloc,
    initialTypeOfGroup: null,
  );
}

/// Group registration route with `University society` preselected.
@RoutePage()
final class SocietiesPage extends StatelessWidget {
  /// Creates the society registration page.
  const SocietiesPage({this.createBloc, super.key});

  /// Canonical internal route for society registration.
  static const routeName = '/societies';

  /// Optional BLoC factory override for presentation tests.
  final GroupRegistrationFormBlocFactory? createBloc;

  @override
  Widget build(BuildContext context) => _GroupRegistrationRoute(
    createBloc: createBloc,
    initialTypeOfGroup: GroupType.universitySociety,
  );
}

final class _GroupRegistrationRoute extends StatelessWidget {
  const _GroupRegistrationRoute({
    required this.createBloc,
    required this.initialTypeOfGroup,
  });

  final GroupRegistrationFormBlocFactory? createBloc;
  final GroupType? initialTypeOfGroup;

  @override
  Widget build(BuildContext context) {
    final blocFactory =
        createBloc ??
        AppRouteDependencies.maybeOf(context)
            ?.createGroupRegistrationFormBloc ??
        createDefaultGroupRegistrationFormBloc;

    return BlocProvider(
      create: (_) => blocFactory(initialTypeOfGroup),
      child: const _GroupRegistrationView(),
    );
  }
}

final class _GroupRegistrationView extends StatefulWidget {
  const _GroupRegistrationView();

  @override
  State<_GroupRegistrationView> createState() => _GroupRegistrationViewState();
}

final class _GroupRegistrationViewState extends State<_GroupRegistrationView> {
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToTop() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: LandingMotion.standardDuration,
        curve: LandingMotion.standardCurve,
      );
    }
  }

  void _openLandingSection(LandingSectionTarget target) {
    unawaited(context.router.push(LandingRoute(initialSection: target)));
  }

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<GroupRegistrationFormBloc, GroupRegistrationFormState>(
        listenWhen: (previous, current) =>
            !previous.isSucceeded && current.isSucceeded,
        listener: (context, _) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _scrollController.hasClients) {
              _scrollController.jumpTo(0);
            }
          });
        },
        buildWhen: (previous, current) =>
            previous.isSubmitting != current.isSubmitting ||
            previous.isSucceeded != current.isSucceeded ||
            previous.receipt != current.receipt,
        builder: (context, state) => PopScope<void>(
          canPop: !state.isSubmitting,
          child: Scaffold(
            key: const Key('groupRegistrationPage'),
            backgroundColor: AppColors.lightForeground,
            body: SafeArea(
              child: Column(
                children: [
                  LandingHeader(
                    onLogoSelected: () =>
                        _openLandingSection(LandingSectionTarget.ourBelief),
                    onOurBeliefSelected: () =>
                        _openLandingSection(LandingSectionTarget.ourBelief),
                    onMembershipSelected: () =>
                        _openLandingSection(LandingSectionTarget.membership),
                    onFoundingFriendsSelected: () => _openLandingSection(
                      LandingSectionTarget.foundingFriends,
                    ),
                    onVenuesSelected: () =>
                        _openLandingSection(LandingSectionTarget.venues),
                    onGroupsSelected: _scrollToTop,
                    onContactSelected: () => openUserSignUpExperience(
                      context,
                      UserSignUpExperience.hereAndNow,
                    ),
                  ),
                  Expanded(
                    child: ViewportFooterScrollView(
                      scrollKey: const Key('groupRegistrationScrollView'),
                      controller: _scrollController,
                      content: _GroupRegistrationMain(state: state),
                      footer: LandingFooter(
                        onLogoSelected: () =>
                            _openLandingSection(LandingSectionTarget.ourBelief),
                        onOurBeliefSelected: () =>
                            _openLandingSection(LandingSectionTarget.ourBelief),
                        onMembershipSelected: () => _openLandingSection(
                          LandingSectionTarget.membership,
                        ),
                        onFoundingFriendsSelected: () => _openLandingSection(
                          LandingSectionTarget.foundingFriends,
                        ),
                        onVenuesSelected: () =>
                            _openLandingSection(LandingSectionTarget.venues),
                        onPrivacyNoticeSelected: () => unawaited(
                          context.router.push(PrivacyNoticeRoute()),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

final class _GroupRegistrationMain extends StatelessWidget {
  const _GroupRegistrationMain({required this.state});

  final GroupRegistrationFormState state;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final availableWidth = constraints.hasBoundedWidth
          ? constraints.maxWidth
          : AppSizes.desktopPageWidth;
      final mobile = availableWidth < 600;
      final outerGutter = mobile
          ? AppSizes.mobileLandingPageGutter
          : AppSizes.pageGutterFor(availableWidth);
      final receipt = state.receipt.toNullable();

      return ColoredBox(
        color: AppColors.lightForeground,
        child: Padding(
          key: const Key('groupRegistrationOuterWrapper'),
          padding: EdgeInsets.only(
            left: outerGutter,
            top: mobile ? 16 : 20,
            right: outerGutter,
            bottom: mobile ? 16 : 40,
          ),
          child: DecoratedBox(
            key: const Key('groupRegistrationCard'),
            decoration: BoxDecoration(
              color: AppColors.beigeAccent,
              borderRadius: BorderRadius.circular(AppSizes.cardRadius),
            ),
            child: receipt != null
                ? GroupRegistrationSuccess(
                    receipt: receipt,
                    mobile: mobile,
                    onRegisterAnother: () =>
                        context.read<GroupRegistrationFormBloc>().add(
                          const GroupRegistrationFormEvent.anotherRequested(),
                        ),
                  )
                : Padding(
                    padding: EdgeInsets.fromLTRB(
                      mobile ? 16 : 40,
                      mobile ? 80 : 128,
                      mobile ? 16 : 40,
                      mobile ? 80 : 128,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        key: const Key('groupRegistrationContent'),
                        constraints: const BoxConstraints(maxWidth: 1016),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Center(
                              child: _GroupRegistrationIntroduction(
                                mobile: mobile,
                              ),
                            ),
                            SizedBox(height: mobile ? 40 : 64),
                            const GroupRegistrationFormRegion(),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        ),
      );
    },
  );
}

final class _GroupRegistrationIntroduction extends StatelessWidget {
  const _GroupRegistrationIntroduction({required this.mobile});

  final bool mobile;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final headingStyle = LandingTextStyles.heroHeadline.copyWith(
      fontSize: mobile ? 36 : 60,
      height: mobile ? 46 / 36 : 70 / 60,
      letterSpacing: mobile ? -1.08 : -1.8,
    );
    final introStyle = AppTextStyles.bodyFontStyle(
      fontSize: mobile ? 16 : 18,
      fontWeight: FontWeight.w500,
      height: mobile ? 24 / 16 : 26 / 18,
      letterSpacing: mobile ? 0.32 : 0.36,
      color: AppColors.bodyGray,
    );

    return ConstrainedBox(
      key: const Key('groupRegistrationIntroduction'),
      constraints: const BoxConstraints(maxWidth: 600),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionEyebrow(
            label: l10n.groupPageEyebrow.toUpperCase(),
            glyphAsset: mobile
                ? AppAssets.venuePageEyebrowMobile
                : AppAssets.heroEyebrowGlyph,
            foregroundColor: AppColors.blueMain,
            glyphSize: Size(18, mobile ? 16 : 12),
            alignment: MainAxisAlignment.center,
            crossAxisAlignment: mobile
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            spacing: mobile ? 8 : 10,
            textAlign: mobile ? TextAlign.start : TextAlign.center,
          ),
          const SizedBox(height: 14),
          Semantics(
            header: true,
            headingLevel: 1,
            child: _withEmphasis(
              text: l10n.groupPageHeading,
              emphasis: l10n.groupPageHeadingEmphasis,
              style: headingStyle,
              emphasisStyle: LandingTextStyles.heroHeadlineEmphasis.copyWith(
                fontSize: headingStyle.fontSize,
                height: headingStyle.height,
                letterSpacing: headingStyle.letterSpacing,
              ),
              key: const Key('groupRegistrationHeading'),
            ),
          ),
          SizedBox(height: mobile ? 14 : 16),
          _withEmphasis(
            text: l10n.groupPageIntro,
            emphasis: l10n.groupPageIntroEmphasis,
            style: introStyle,
            emphasisStyle: introStyle.copyWith(
              fontWeight: FontWeight.w800,
              color: AppColors.warmCharcoal,
            ),
            key: const Key('groupRegistrationIntro'),
          ),
        ],
      ),
    );
  }
}

/// Centered text whose first [emphasis] occurrence uses [emphasisStyle].
Widget _withEmphasis({
  required String text,
  required String emphasis,
  required TextStyle style,
  required TextStyle emphasisStyle,
  required Key key,
}) {
  final start = text.indexOf(emphasis);

  return Text.rich(
    key: key,
    textAlign: TextAlign.center,
    start < 0
        ? TextSpan(text: text, style: style)
        : TextSpan(
            style: style,
            children: [
              TextSpan(text: text.substring(0, start)),
              TextSpan(text: emphasis, style: emphasisStyle),
              TextSpan(text: text.substring(start + emphasis.length)),
            ],
          ),
  );
}
