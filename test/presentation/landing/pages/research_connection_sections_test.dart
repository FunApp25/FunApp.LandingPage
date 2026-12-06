import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fun_app_landing_page/presentation/core/theme/app_colors.dart';
import 'package:fun_app_landing_page/presentation/core/utils/app_assets.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/connection/connection_experience_section.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/problem/problem_statement_section.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/research/friendship_project_link.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/research/research_stat_card.dart';
import 'package:fun_app_landing_page/presentation/landing/sections/research/research_stats_section.dart';
import 'package:fun_app_landing_page/presentation/landing/shared/widgets/landing_mobile_carousel.dart';
import 'package:fun_app_landing_page/presentation/landing/theme/landing_text_styles.dart';

import '../landing_test_helpers.dart';

const _thirdStatDescription =
    'of 16-24 year olds say loneliness negatively affects their mental health';
const _fourthStatDescription =
    'of all young people find it difficult to move from screen to making '
    'friends IRL';
const _connectionBody =
    'You might be feeling lonely, you might have a jam-packed social life. '
    'Either way, making new friends, meeting new groups, joining new '
    'activities enriches life and makes it more enjoyable. So, what if the '
    'existing introductions app culture – where users are regarded as '
    'revenue – was replaced with the warm, welcoming, fun and respectful new '
    'world of introductions promised above. Where venues, clubs, groups and '
    'societies of all types, shapes and sizes around the country welcome you '
    'in. Where '
    'users meet one another face-to-face, enjoy the future of socialising and '
    'make new friends. Sound fun?';
const _connectionClosing =
    'Like so many others, you’re going to enjoy Fun App.';

void main() {
  testWidgets('Friendship Project is an exact keyboard-accessible link', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final opened = <Uri>[];
    await pumpLandingSection(
      tester,
      section: FriendshipProjectLink(
        style: LandingTextStyles.statsAttribution,
        onOpen: opened.add,
      ),
    );
    final link = find.byKey(const Key('friendshipProjectLink'));
    final data = tester.getSemantics(link).getSemanticsData();
    expect(data.flagsCollection.isLink, isTrue);
    expect(data.label, 'The Great Friendship Project');
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(opened, [Uri.parse('https://friendship-project.co.uk/')]);
    final text = tester.widget<Text>(find.text('The Great Friendship Project'));
    expect(text.style?.color, AppColors.warmOrange);
    expect(text.style?.decoration, TextDecoration.underline);
    expect(text.style?.decorationColor, AppColors.warmOrange);
    semantics.dispose();
  });

  testWidgets('renders authoritative English research and connection copy', (
    tester,
  ) async {
    await pumpLandingApp(tester);

    expect(find.text('THE PROBLEM'), findsOneWidget);
    final problemStatement = tester.widget<Text>(
      find.byKey(const Key('problemStatementText')),
    );
    expect(
      problemStatement.textSpan?.toPlainText(),
      'Widespread research highlights shocking statistics about a loneliness '
      'epidemic across the UK and the world, especially amongst young adults.',
    );

    expect(find.text('Did you know that in the UK'), findsOneWidget);
    for (final value in ['49%', '67%', '70%', '44%']) {
      expect(find.text(value), findsOneWidget);
    }
    for (final description in [
      'of 18-24 year old women feel lonely some or all of the time',
      'of 18-29 year olds feel lonely at least once a week',
      _thirdStatDescription,
      _fourthStatDescription,
    ]) {
      expect(find.text(description), findsOneWidget);
    }

    final attribution = tester.widget<Text>(
      find.byKey(const Key('researchStatsAttribution')),
    );
    expect(
      attribution.textSpan?.toPlainText(),
      contains('Recent UK research from Belonging Forum'),
    );
    expect(find.text('The Great Friendship Project'), findsOneWidget);
    expect(
      FriendshipProjectLink.destination.toString(),
      'https://friendship-project.co.uk/',
    );
    expect(
      LandingTextStyles.statsAttributionSource.color,
      LandingTextStyles.statsAttribution.color,
    );
    expect(
      LandingTextStyles.statsAttributionSource.fontWeight,
      FontWeight.w700,
    );
    expect(LandingTextStyles.statsAttributionSource.decoration, isNull);
    expect(LandingTextStyles.statValue.fontSize, 80);
    expect(LandingTextStyles.statValue.height, 88 / 80);

    expect(find.text('A DIFFERENT WAY TO CONNECT'), findsOneWidget);
    expect(
      find.text('Do you recognise any of these experiences?'),
      findsOneWidget,
    );
    expect(find.text(_connectionBody), findsOneWidget);
    expect(find.text(_connectionClosing), findsOneWidget);
  });

  for (final example in const [
    (
      locale: Locale('es'),
      problem: 'EL PROBLEMA',
      stats: '¿Sabías que en el Reino Unido?',
      connection: '¿Reconoces alguna de estas experiencias?',
      firstStat:
          'de las mujeres de 18 a 24 años se sienten solas algunas veces o '
          'todo el tiempo',
    ),
    (
      locale: Locale('cy'),
      problem: 'Y BROBLEM',
      stats: 'Oeddech chi’n gwybod hyn am y DU?',
      connection: 'Ydych chi’n adnabod unrhyw un o’r profiadau hyn?',
      firstStat:
          'o fenywod 18–24 oed yn teimlo’n unig rywfaint o’r amser neu '
          'drwy’r amser',
    ),
    (
      locale: Locale('be'),
      problem: 'ПРАБЛЕМА',
      stats: 'Ці ведалі вы, што ў Вялікабрытаніі?',
      connection: 'Ці знаёмыя вам якія-небудзь з гэтых сітуацый?',
      firstStat:
          'жанчын ва ўзросце 18–24 гадоў адчуваюць адзіноту часам або '
          'ўвесь час',
    ),
  ]) {
    testWidgets('renders representative ${example.locale.languageCode} copy', (
      tester,
    ) async {
      setTestSurface(tester, const Size(320, 568));
      await pumpLandingApp(tester, locale: example.locale);

      expect(find.text(example.problem), findsOneWidget);
      expect(find.text(example.stats), findsOneWidget);
      expect(find.text(example.connection), findsOneWidget);
      expect(find.text(example.firstStat), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('uses committed local Figma and verified brand assets', (
    tester,
  ) async {
    await pumpLandingApp(tester);

    expectSvgAsset(
      tester,
      const Key('problemEyebrowGlyph'),
      AppAssets.fiveDiagonalOvals,
    );
    expectSvgAsset(
      tester,
      const Key('connectionEyebrowGlyph'),
      AppAssets.roundedSparkleDiamond,
    );

    final image = tester.widget<Image>(
      find.byKey(const Key('connectionExperienceImage')),
    );
    expect(image.image, isA<AssetImage>());
    expect(
      (image.image as AssetImage).assetName,
      AppAssets.connectionGroup,
    );

    for (final asset in [
      AppAssets.fiveDiagonalOvals,
      AppAssets.roundedSparkleDiamond,
      AppAssets.connectionGroup,
    ]) {
      expect(asset, startsWith('assets/'));
      expect(asset, isNot(contains('figma.com')));
    }
  });

  testWidgets('reflows statistic cards and connection content by constraints', (
    tester,
  ) async {
    for (final example in const [
      (
        size: Size(320, 568),
        columns: 0,
        headingSize: 32.0,
        statementSize: 36.0,
        usesWideConnection: false,
      ),
      (
        size: Size(390, 844),
        columns: 0,
        headingSize: 32.0,
        statementSize: 36.0,
        usesWideConnection: false,
      ),
      (
        size: Size(768, 1024),
        columns: 2,
        headingSize: 40.0,
        statementSize: 42.0,
        usesWideConnection: false,
      ),
      (
        size: Size(900, 900),
        columns: 2,
        headingSize: 40.0,
        statementSize: 42.0,
        usesWideConnection: false,
      ),
      (
        size: Size(1024, 768),
        columns: 2,
        headingSize: 40.0,
        statementSize: 42.0,
        usesWideConnection: false,
      ),
      (
        size: Size(1200, 900),
        columns: 4,
        headingSize: 44.0,
        statementSize: 50.0,
        usesWideConnection: false,
      ),
      (
        size: Size(1440, 900),
        columns: 4,
        headingSize: 44.0,
        statementSize: 50.0,
        usesWideConnection: true,
      ),
    ]) {
      setTestSurface(tester, example.size);
      await pumpLandingApp(tester);

      if (example.columns == 0) {
        expect(
          find.descendant(
            of: find.byType(ResearchStatsSection),
            matching: find.byType(LandingMobileCarousel),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('researchStatsMobileLayout')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('researchStatsColumns1')), findsNothing);
      } else {
        expect(find.byType(ResearchStatCard), findsNWidgets(4));
        final grid = find.byKey(Key('researchStatsColumns${example.columns}'));
        expect(grid, findsOneWidget);
        expect(tester.widget<Wrap>(grid).children, hasLength(4));
        expect(
          find.descendant(
            of: find.byType(ResearchStatsSection),
            matching: find.byType(LandingMobileCarousel),
          ),
          findsNothing,
        );
      }
      expect(
        tester
            .widget<Text>(
              find.byKey(const Key('researchStatsHeadingText')),
            )
            .style
            ?.fontSize,
        example.headingSize,
      );
      expect(
        tester
            .widget<Text>(find.byKey(const Key('problemStatementText')))
            .textSpan
            ?.style
            ?.fontSize,
        example.statementSize,
      );
      final firstCardBounds = tester.widget<ConstrainedBox>(
        find.byKey(const Key('researchStatCardBounds-49%')),
      );
      expect(firstCardBounds.constraints.minHeight, 404);
      expect(
        find.byKey(
          Key(
            example.size.width < 600
                ? 'connectionMobileLayout'
                : example.usesWideConnection
                ? 'connectionWideLayout'
                : 'connectionStackedLayout',
          ),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      for (final section in [
        find.byType(ProblemStatementSection),
        find.byType(ResearchStatsSection),
        find.byType(ConnectionExperienceSection),
      ]) {
        expect(
          tester.getSize(section).width,
          lessThanOrEqualTo(example.size.width),
        );
      }
    }
  });

  testWidgets('aligns the Problem statement to the mobile Figma rhythm', (
    tester,
  ) async {
    setTestSurface(tester, const Size(390, 844));
    await pumpLandingApp(tester);

    final sectionRect = tester.getRect(find.byType(ProblemStatementSection));
    final contentRect = tester.getRect(
      find.byKey(const Key('problemStatementContent')),
    );
    final statement = tester.widget<Text>(
      find.byKey(const Key('problemStatementText')),
    );

    expect(contentRect.left - sectionRect.left, 16);
    expect(contentRect.right - sectionRect.right, -16);
    expect(contentRect.top - sectionRect.top, 80);
    expect(statement.textSpan?.style?.fontSize, 36);
    expect(statement.textSpan?.style?.height, closeTo(46 / 36, 0.0001));
    expect(tester.takeException(), isNull);
  });

  testWidgets('places research attribution after cards in both compositions', (
    tester,
  ) async {
    for (final size in const [Size(390, 844), Size(1440, 900)]) {
      setTestSurface(tester, size);
      await pumpLandingSection(
        tester,
        section: const ResearchStatsSection(),
      );
      await tester.pumpAndSettle();

      final cardsBottom = size.width < 600
          ? tester
                .getBottomLeft(
                  find.byKey(const Key('researchMobileCarouselBounds')),
                )
                .dy
          : tester
                .getBottomLeft(find.byKey(const Key('researchStatsColumns4')))
                .dy;
      final attributionTop = tester
          .getTopLeft(find.byKey(const Key('researchStatsAttribution')))
          .dy;

      expect(attributionTop, greaterThan(cardsBottom));
      expect(
        attributionTop - cardsBottom,
        size.width < 600 ? 40 : 16,
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('keeps the established Problem statement treatment at 600px', (
    tester,
  ) async {
    for (final example in const [
      (size: Size(599, 844), statementSize: 36.0),
      (size: Size(600, 844), statementSize: 42.0),
    ]) {
      setTestSurface(tester, example.size);
      await pumpLandingSection(
        tester,
        section: const ProblemStatementSection(),
      );

      expect(
        tester
            .widget<Text>(find.byKey(const Key('problemStatementText')))
            .textSpan
            ?.style
            ?.fontSize,
        example.statementSize,
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('exposes section, card, and image semantics in reading order', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpLandingApp(tester);

    expectHeaderSemantics(
      tester,
      const Key('problemStatementSemantics'),
      'Widespread research highlights shocking statistics about a loneliness '
      'epidemic across the UK and the world, especially amongst young '
      'adults.',
    );
    expectHeaderSemantics(
      tester,
      const Key('researchStatsHeadingSemantics'),
      'Did you know that in the UK',
    );
    expectHeaderSemantics(
      tester,
      const Key('connectionHeadingSemantics'),
      'Do you recognise any of these experiences?',
    );

    for (final value in ['49%', '67%', '70%', '44%']) {
      final cardSemantics = tester.widget<Semantics>(
        find.byKey(Key('researchStatCardSemantics-$value')),
      );
      expect(cardSemantics.container, isTrue);
      expect(cardSemantics.explicitChildNodes, isTrue);
    }

    final firstCardText = tester
        .widgetList<Text>(
          find.descendant(
            of: find.byType(ResearchStatCard).first,
            matching: find.byType(Text),
          ),
        )
        .map((text) => text.data)
        .toList();
    expect(
      firstCardText,
      orderedEquals([
        '49%',
        'of 18-24 year old women feel lonely some or all of the time',
      ]),
    );

    final imageSemantics = tester
        .getSemantics(find.byKey(const Key('connectionImageSemantics')))
        .getSemanticsData();
    expect(
      imageSemantics.label,
      'Four smiling people posing closely together outdoors.',
    );
    expect(imageSemantics.flagsCollection.isImage, isTrue);

    for (final key in const [
      Key('problemEyebrowGlyph'),
      Key('connectionEyebrowGlyph'),
    ]) {
      expect(
        tester.widget<SvgPicture>(find.byKey(key)).excludeFromSemantics,
        isTrue,
      );
    }
    semantics.dispose();
  });
}
