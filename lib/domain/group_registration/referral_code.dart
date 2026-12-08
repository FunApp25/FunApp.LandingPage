import 'package:freezed_annotation/freezed_annotation.dart';

final _referralCodePattern = RegExp(r'^[23456789A-HJ-NP-Z]{10}$');

/// A group invitation code in its canonical, upper-case form.
///
/// The format mirrors the Worker's generator; it is a usability check only.
/// The backend decides whether a well-formed code is active.
@immutable
final class ReferralCode {
  const ReferralCode._(this.value);

  /// Parses [input] case-insensitively, or returns null when it is not a code.
  static ReferralCode? tryParse(String? input) {
    final canonical = input?.trim().toUpperCase();

    if (canonical != null && _referralCodePattern.hasMatch(canonical)) {
      return ReferralCode._(canonical);
    } else {
      return null;
    }
  }

  /// Canonical 10-symbol code.
  final String value;

  @override
  bool operator ==(Object other) =>
      other is ReferralCode && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => value;
}
