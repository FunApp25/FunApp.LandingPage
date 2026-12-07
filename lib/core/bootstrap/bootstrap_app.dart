import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:fun_app_landing_page/core/config/app_environment.dart';
import 'package:fun_app_landing_page/core/injection/injection.dart';
import 'package:fun_app_landing_page/presentation/core/app_widget.dart';
import 'package:fun_app_landing_page/presentation/core/utils/app_assets.dart';
import 'package:google_fonts/google_fonts.dart';

const _manropeLicenseAssetPath = 'assets/fonts/manrope/OFL.txt';
const _instrumentSerifLicenseAssetPath =
    'assets/fonts/instrument_serif/OFL.txt';

/// Configures locally bundled Google Fonts before any typography is resolved.
void configureBundledGoogleFonts() {
  GoogleFonts.config.allowRuntimeFetching = false;

  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString(
      'assets/fonts/roboto/LICENSE.txt',
    );
    yield LicenseEntryWithLineBreaks(<String>['Roboto'], license);
  });
  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString(_manropeLicenseAssetPath);
    yield LicenseEntryWithLineBreaks(<String>['Manrope'], license);
  });
  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString(
      _instrumentSerifLicenseAssetPath,
    );
    yield LicenseEntryWithLineBreaks(<String>['Instrument Serif'], license);
  });
}

// Failure guard only: a stalled asset request must never keep the HTML loading
// shell in place; the application starts normally once this elapses.
const _firstFrameAssetTimeout = Duration(seconds: 5);

// Matches the mobile hero composition breakpoint in `HeroSection`.
const _mobileHeroMaxWidth = 600;

SemanticsHandle? _webSemanticsHandle;

/// Keeps Flutter's semantics tree on for the lifetime of the page.
///
/// Flutter Web otherwise builds it only after a user activates its hidden
/// accessibility placeholder, which keyboard and screen-reader users have to
/// discover first. The handle is intentionally never disposed, and repeated
/// calls reuse it.
SemanticsHandle enableWebSemantics() =>
    _webSemanticsHandle ??= SemanticsBinding.instance.ensureSemantics();

/// Loads the brand fonts and landing hero artwork before the first frame.
///
/// Flutter reports its first frame before these assets arrive, which would
/// otherwise reveal fallback-font text and an empty hero. Loading them while
/// the HTML loading shell is still visible makes that first frame usable.
Future<void> preloadFirstFrameAssets() async {
  // Same families and styles that `AppTextStyles` resolves on first build.
  for (final weight in <FontWeight>[
    FontWeight.w400,
    FontWeight.w500,
    FontWeight.w600,
    FontWeight.w700,
  ]) {
    GoogleFonts.manrope(fontWeight: weight);
  }
  GoogleFonts.instrumentSerif();
  GoogleFonts.instrumentSerif(fontStyle: FontStyle.italic);

  final view = ui.PlatformDispatcher.instance.views.firstOrNull;
  final usesMobileComposition =
      view != null &&
      view.physicalSize.width / view.devicePixelRatio < _mobileHeroMaxWidth;
  final heroAsset =
      Uri.parse(ui.PlatformDispatcher.instance.defaultRouteName).path == '/'
      ? (usesMobileComposition
            ? AppAssets.heroPeopleMobile
            : AppAssets.heroPeople)
      : null;

  try {
    await Future.wait<void>(<Future<void>>[
      GoogleFonts.pendingFonts(),
      if (heroAsset != null) _precacheAsset(heroAsset),
      // The header logo and mobile menu icon are the other first-view assets.
      const SvgAssetLoader(AppAssets.funAppLogoV2).loadBytes(null),
      if (usesMobileComposition)
        const SvgAssetLoader(AppAssets.mobileMenu).loadBytes(null),
    ]).timeout(_firstFrameAssetTimeout);
  } on Object catch (_) {
    // Preloading is an optimisation; the application still starts.
  }
}

Future<void> _precacheAsset(String assetPath) {
  final completer = Completer<void>();
  final stream = AssetImage(assetPath).resolve(ImageConfiguration.empty);
  late final ImageStreamListener listener;
  listener = ImageStreamListener(
    (_, _) {
      stream.removeListener(listener);
      if (!completer.isCompleted) {
        completer.complete();
      }
    },
    onError: (_, _) {
      stream.removeListener(listener);
      if (!completer.isCompleted) {
        completer.complete();
      }
    },
  );
  stream.addListener(listener);

  return completer.future;
}

/// Configures dependencies and starts the Fun App landing-page application.
Future<void> bootstrapApp({
  required AppEnvironment environment,
}) async {
  WidgetsFlutterBinding.ensureInitialized();
  enableWebSemantics();
  configureBundledGoogleFonts();
  configureDependencies(environment);
  await preloadFirstFrameAssets();
  runApp(
    const FunAppLandingPageApp(),
  );
}
