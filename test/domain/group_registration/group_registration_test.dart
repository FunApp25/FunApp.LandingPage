import 'dart:math';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fun_app_landing_page/domain/core/failures/value_failure.dart';
import 'package:fun_app_landing_page/domain/core/submission_id.dart';
import 'package:fun_app_landing_page/domain/core/value_objects/email_address.dart';
import 'package:fun_app_landing_page/domain/core/value_objects/non_empty_single_line_text.dart';
import 'package:fun_app_landing_page/domain/core/value_objects/personal_name.dart';
import 'package:fun_app_landing_page/domain/group_registration/entities/group_registration.dart';
import 'package:fun_app_landing_page/domain/group_registration/group_registration_options.dart';
import 'package:fun_app_landing_page/domain/group_registration/referral_code.dart';

import '../../fixtures/group_registration/group_registration_test_support.dart';

void main() {
  group('canonical option values match the Worker contract', () {
    test('group types', () {
      expect(
        GroupType.values.map((type) => type.value),
        [
          'University society',
          'Sports club',
          'Fitness group',
          'Hobby club',
          'Community group',
          'Volunteering group',
          'Faith or cultural group',
          'Social group',
          'Other',
        ],
      );
    });

    test('approximate membership', () {
      expect(
        ApproximateMembership.values.map((value) => value.value),
        ['1-5', '5-25', '25-50', '50-100', '100-500', '500-1000', '1000+'],
      );
    });

    test('intended uses', () {
      expect(
        GroupIntendedUse.values.map((use) => use.value),
        [
          'Run events',
          'Find new members',
          'Promote socials',
          'Venue discounts',
        ],
      );
    });
  });

  group('GroupRegistration validation', () {
    test('an empty draft fails on the group type first', () {
      final draft = GroupRegistration.empty();

      expect(draft.isValid, isFalse);
      expect(draft.typeOfGroupValidation.isLeft(), isTrue);
    });

    test(
      'a complete non-university group is valid with optional fields absent',
      () {
        expect(validGroup().isValid, isTrue);
      },
    );

    for (final (name, edit)
        in <(String, GroupRegistration Function(GroupRegistration))>[
          ('type', (r) => r.copyWith(typeOfGroup: none())),
          (
            'group name',
            (r) => r.copyWith(groupName: NonEmptySingleLineText(' ')),
          ),
          ('first name', (r) => r.copyWith(firstName: PersonalName(''))),
          ('last name', (r) => r.copyWith(lastName: PersonalName(''))),
          ('role', (r) => r.copyWith(role: NonEmptySingleLineText(''))),
          ('email', (r) => r.copyWith(email: EmailAddress('not-an-email'))),
        ]) {
      test('requires $name', () {
        expect(edit(validGroup()).isValid, isFalse);
      });
    }

    test('requires a school only for a University society', () {
      final university = validGroup(type: GroupType.universitySociety);

      expect(university.isValid, isTrue);
      expect(university.copyWith(school: none()).isValid, isFalse);
      expect(
        university.copyWith(school: some(NonEmptySingleLineText(''))).isValid,
        isFalse,
      );
      expect(validGroup().copyWith(school: none()).isValid, isTrue);
    });

    test('a stale invalid school does not block a non-university group', () {
      final stale = validGroup().copyWith(
        school: some(NonEmptySingleLineText('')),
      );

      expect(stale.isValid, isTrue);
    });

    test(
      'rejects multi-line text and over-long values at the Worker limits',
      () {
        final base = validGroup();

        expect(
          base.copyWith(groupName: NonEmptySingleLineText('a\nb')).isValid,
          isFalse,
        );
        expect(
          base.copyWith(groupName: NonEmptySingleLineText('a' * 120)).isValid,
          isTrue,
        );
        expect(
          base.copyWith(groupName: NonEmptySingleLineText('a' * 121)).isValid,
          isFalse,
        );
        expect(
          base.copyWith(city: some(NonEmptySingleLineText('c' * 257))).isValid,
          isFalse,
        );
        expect(
          base.copyWith(role: NonEmptySingleLineText('r' * 257)).isValid,
          isFalse,
        );
        final tooLong = base.copyWith(
          email: EmailAddress(
            'a@${'b' * 63}.${'c' * 63}.${'d' * 63}.${'e' * 63}.com',
          ),
        );
        expect(tooLong.emailValidation.isLeft(), isTrue);
        expect(
          tooLong.emailValidation.fold((f) => f, (_) => null),
          isA<TooLong<dynamic>>(),
        );
      },
    );

    test(
      'marketing consent can be true or false without affecting validity',
      () {
        expect(validGroup().copyWith(marketingConsent: true).isValid, isTrue);
        expect(validGroup().copyWith(marketingConsent: false).isValid, isTrue);
      },
    );

    test('empty preselects a type when asked', () {
      expect(
        GroupRegistration.empty(typeOfGroup: GroupType.universitySociety)
            .typeOfGroup,
        some(GroupType.universitySociety),
      );
    });
  });

  group('ReferralCode', () {
    test('canonicalizes case and whitespace', () {
      expect(ReferralCode.tryParse(' abcdefghjk ')?.value, validCode);
    });

    for (final input in [
      null,
      '',
      'short',
      'ABCDEFGHJ0',
      'ABCDEFGHJI',
      'ABCDEFGHJKL',
      'ABCDEFGH-K',
    ]) {
      test('rejects ${input ?? 'null'}', () {
        expect(ReferralCode.tryParse(input), isNull);
      });
    }
  });

  group('newSubmissionId', () {
    test('is a version 4 UUID and differs between calls', () {
      final pattern = RegExp(
        // The UUID pattern cannot be split without obscuring it.
        // ignore: lines_longer_than_80_chars
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      );
      final ids = {for (var i = 0; i < 50; i++) newSubmissionId()};

      expect(ids, hasLength(50));
      expect(ids.every(pattern.hasMatch), isTrue);
    });

    test('is deterministic for a seeded source', () {
      expect(
        newSubmissionId(random: Random(1)),
        newSubmissionId(random: Random(1)),
      );
    });
  });
}
