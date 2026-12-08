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

/// Approximate member counts exactly as the HubSpot `numemployees` property
/// defines them; the value is also the label shown to the organiser.
enum ApproximateMembership {
  /// 1-5 members.
  oneToFive('1-5'),

  /// 5-25 members.
  fiveToTwentyFive('5-25'),

  /// 25-50 members.
  twentyFiveToFifty('25-50'),

  /// 50-100 members.
  fiftyToHundred('50-100'),

  /// 100-500 members.
  hundredToFiveHundred('100-500'),

  /// 500-1000 members.
  fiveHundredToThousand('500-1000'),

  /// 1000 or more members.
  thousandPlus('1000+');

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
