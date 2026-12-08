/// Group categories exactly as the registration Worker validates them.
enum GroupType {
  /// A university society; the only type that requires a school.
  universitySociety('University society'),

  /// A sports club.
  sportsClub('Sports club'),

  /// A fitness group.
  fitnessGroup('Fitness group'),

  /// A hobby club.
  hobbyClub('Hobby club'),

  /// A community group.
  communityGroup('Community group'),

  /// A volunteering group.
  volunteeringGroup('Volunteering group'),

  /// A faith or cultural group.
  faithOrCulturalGroup('Faith or cultural group'),

  /// A social group.
  socialGroup('Social group'),

  /// Any other kind of group.
  other('Other');

  const GroupType(this.value);

  /// Canonical value sent to the Worker and stored in the CRM.
  final String value;
}

/// Approximate membership ranges exactly as the Worker validates them.
enum ApproximateMembership {
  /// Fewer than 25 members.
  underTwentyFive('Under 25'),

  /// 25 to 100 members.
  twentyFiveToHundred('25 to 100'),

  /// 100 to 300 members.
  hundredToThreeHundred('100 to 300'),

  /// More than 300 members.
  threeHundredPlus('300 plus');

  const ApproximateMembership(this.value);

  /// Canonical value sent to the Worker and stored in the CRM.
  final String value;
}

/// Intended Fun App uses exactly as the Worker validates them.
enum GroupIntendedUse {
  /// Running events.
  runEvents('Run events'),

  /// Finding new members.
  findNewMembers('Find new members'),

  /// Promoting socials.
  promoteSocials('Promote socials'),

  /// Venue discounts.
  venueDiscounts('Venue discounts');

  const GroupIntendedUse(this.value);

  /// Canonical value sent to the Worker and stored in the CRM.
  final String value;
}
