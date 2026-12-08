// 32 symbols (no 0, 1, I or O) so one masked random byte maps uniformly.
const alphabet = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';
export const referralCodeLength = 10;
const referralCodePattern = /^[23456789A-HJ-NP-Z]{10}$/;

/** Returns a 50-bit code from the platform CSPRNG. */
export function generateReferralCode(): string {
  const bytes = crypto.getRandomValues(new Uint8Array(referralCodeLength));
  return Array.from(bytes, (byte) => alphabet[byte & 31]).join('');
}

/** Case-insensitive canonicalization; null for anything that is not a code. */
export function normalizeReferralCode(value: string): string | null {
  const canonical = value.toUpperCase();
  return referralCodePattern.test(canonical) ? canonical : null;
}
