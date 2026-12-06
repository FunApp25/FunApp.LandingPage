// Minimal structural D1 types, matching the hand-written RateLimiter style.
export interface D1Statement {
  bind(...values: unknown[]): D1Statement;
  first<T>(): Promise<T | null>;
  run(): Promise<{ meta: { changes: number } }>;
}

export interface D1Like {
  prepare(query: string): D1Statement;
  batch(statements: D1Statement[]): Promise<unknown[]>;
}

export type SyncState =
  | 'pending'
  | 'submitting'
  | 'synced'
  | 'failed'
  | 'rejected'
  | 'uncertain';

export interface StoredRegistration {
  groupId: string;
  referralCode: string;
  payloadHmac: string;
  syncState: SyncState;
}

export interface NewGroupRegistration {
  submissionId: string;
  organiserId: string;
  groupId: string;
  referralCode: string;
  groupName: string;
  nameScreening: 'clear' | 'review';
  emailHmac: string;
  payloadHmac: string;
  now: number;
}

export interface ResolvedGroup {
  referralCode: string;
  /** Present only once an operator has approved the name. */
  displayName: string | null;
}

/** Atomically creates organiser (if new), group and ledger row. */
export async function insertGroupRegistration(
  db: D1Like,
  group: NewGroupRegistration,
): Promise<void> {
  await db.batch([
    db
      .prepare(
        'INSERT INTO organisers (id, email_hmac, created_at) VALUES (?, ?, ?) ON CONFLICT (email_hmac) DO NOTHING',
      )
      .bind(group.organiserId, group.emailHmac, group.now),
    db
      .prepare(
        'INSERT INTO groups (id, referral_code, organiser_id, submitted_name, name_screening, created_at, updated_at) ' +
          'VALUES (?, ?, (SELECT id FROM organisers WHERE email_hmac = ?), ?, ?, ?, ?)',
      )
      .bind(
        group.groupId,
        group.referralCode,
        group.emailHmac,
        group.groupName,
        group.nameScreening,
        group.now,
        group.now,
      ),
    db
      .prepare(
        'INSERT INTO group_registrations (submission_id, group_id, payload_hmac, created_at, updated_at) ' +
          'VALUES (?, ?, ?, ?, ?)',
      )
      .bind(
        group.submissionId,
        group.groupId,
        group.payloadHmac,
        group.now,
        group.now,
      ),
  ]);
}

export function findRegistration(
  db: D1Like,
  submissionId: string,
): Promise<StoredRegistration | null> {
  return db
    .prepare(
      'SELECT g.id AS groupId, g.referral_code AS referralCode, r.payload_hmac AS payloadHmac, r.sync_state AS syncState ' +
        'FROM group_registrations r JOIN groups g ON g.id = r.group_id WHERE r.submission_id = ?',
    )
    .bind(submissionId)
    .first<StoredRegistration>();
}

/** Single-winner claim: only a pending/failed row can start a provider attempt. */
export async function claimSynchronization(
  db: D1Like,
  submissionId: string,
  now: number,
): Promise<boolean> {
  const result = await db
    .prepare(
      "UPDATE group_registrations SET sync_state = 'submitting', sync_attempts = sync_attempts + 1, " +
        'last_attempt_at = ?, updated_at = ? WHERE submission_id = ? AND sync_state IN (\'pending\', \'failed\')',
    )
    .bind(now, now, submissionId)
    .run();
  return result.meta.changes === 1;
}

export async function recordSynchronizationOutcome(
  db: D1Like,
  submissionId: string,
  state: 'synced' | 'failed' | 'rejected' | 'uncertain',
  now: number,
): Promise<void> {
  await db
    .prepare(
      'UPDATE group_registrations SET sync_state = ?, synced_at = ?, updated_at = ? ' +
        "WHERE submission_id = ? AND sync_state = 'submitting'",
    )
    .bind(state, state === 'synced' ? now : null, now, submissionId)
    .run();
}

/**
 * Resolves any active group's referral code. The display name is returned only
 * when an operator approved it; suspended, archived and unknown codes look alike.
 */
export function resolveActiveGroup(
  db: D1Like,
  referralCode: string,
): Promise<ResolvedGroup | null> {
  return db
    .prepare(
      'SELECT referral_code AS referralCode, ' +
        "CASE WHEN name_status = 'approved' THEN public_display_name END AS displayName FROM groups " +
        "WHERE referral_code = ? AND status = 'active'",
    )
    .bind(referralCode)
    .first<ResolvedGroup>();
}

/**
 * Persistence for the future waitlist association flow. The original referral
 * is written once at creation; a repeat call for the same registrant returns
 * the stored row and cannot change it.
 */
export async function recordWaitlistRegistrant(
  db: D1Like,
  registrant: {
    id: string;
    emailHmac: string;
    originalReferralCode?: string;
    now: number;
  },
): Promise<string> {
  await db
    .prepare(
      'INSERT INTO waitlist_registrants (id, email_hmac, original_referral_group_id, created_at) ' +
        "VALUES (?, ?, (SELECT id FROM groups WHERE referral_code = ? AND status = 'active'), ?) " +
        'ON CONFLICT (email_hmac) DO NOTHING',
    )
    .bind(
      registrant.id,
      registrant.emailHmac,
      registrant.originalReferralCode ?? null,
      registrant.now,
    )
    .run();
  const stored = await db
    .prepare('SELECT id FROM waitlist_registrants WHERE email_hmac = ?')
    .bind(registrant.emailHmac)
    .first<{ id: string }>();
  if (stored === null) {
    throw new Error('Registrant row missing after insert');
  }
  return stored.id;
}

/** Self-reported link to an active group; true when a new link was recorded. */
export async function addGroupAssociation(
  db: D1Like,
  registrantId: string,
  referralCode: string,
  now: number,
): Promise<boolean> {
  const result = await db
    .prepare(
      'INSERT OR IGNORE INTO group_associations (registrant_id, group_id, created_at) ' +
        "SELECT ?, id, ? FROM groups WHERE referral_code = ? AND status = 'active'",
    )
    .bind(registrantId, now, referralCode)
    .run();
  return result.meta.changes === 1;
}

export type ClaimOutcome = 'rejected' | 'uncertain';

/**
 * Records, before any provider call, that this member intends to be attributed
 * to an active group. Idempotent for a retry of the same email and group.
 * Returns false for a code that is unknown or not active, in which case
 * nothing is recorded.
 *
 * A retry of a claim that is still `pending` means the earlier attempt never
 * reached a definite outcome (timeout, crash, or an attempt still in flight),
 * so HubSpot may hold the contact: the outcome becomes `uncertain` and stays
 * that way until the claim is applied or an operator closes it. Only a claim
 * that was definitely `abandoned` is reopened with a clean `unknown` outcome.
 */
export async function recordReferralClaim(
  db: D1Like,
  claim: { emailHmac: string; referralCode: string; now: number },
): Promise<boolean> {
  const result = await db
    .prepare(
      'INSERT INTO waitlist_referral_claims (email_hmac, group_id, created_at, updated_at) ' +
        "SELECT ?, id, ?, ? FROM groups WHERE referral_code = ? AND status = 'active' " +
        'ON CONFLICT (email_hmac, group_id) DO UPDATE SET ' +
        "attempts = attempts + 1, updated_at = excluded.updated_at, " +
        "outcome = CASE WHEN state = 'applied' THEN outcome " +
        "WHEN state = 'abandoned' THEN 'unknown' ELSE 'uncertain' END, " +
        "state = CASE WHEN state = 'abandoned' THEN 'pending' ELSE state END",
    )
    .bind(claim.emailHmac, claim.now, claim.now, claim.referralCode)
    .run();
  return result.meta.changes === 1;
}

/**
 * Writes the registrant, the self-reported association and the `applied`
 * state in one batch, after HubSpot confirmed the registration. The claim is
 * marked `applied` only if the association really exists, so a group that was
 * suspended in the meantime leaves it `pending` instead of reporting a link
 * that was not made. Returns the claim's resulting state.
 */
export async function applyReferralClaim(
  db: D1Like,
  claim: { emailHmac: string; referralCode: string; registrantId: string; now: number },
): Promise<'applied' | 'pending' | 'abandoned' | null> {
  const activeGroup = "(SELECT id FROM groups WHERE referral_code = ? AND status = 'active')";
  await db.batch([
    db
      .prepare(
        'INSERT INTO waitlist_registrants (id, email_hmac, original_referral_group_id, created_at) ' +
          `SELECT ?, ?, id, ? FROM groups WHERE referral_code = ? AND status = 'active' ` +
          'ON CONFLICT (email_hmac) DO NOTHING',
      )
      .bind(claim.registrantId, claim.emailHmac, claim.now, claim.referralCode),
    db
      .prepare(
        'INSERT OR IGNORE INTO group_associations (registrant_id, group_id, created_at) ' +
          'SELECT w.id, g.id, ? FROM waitlist_registrants w, groups g ' +
          "WHERE w.email_hmac = ? AND g.referral_code = ? AND g.status = 'active'",
      )
      .bind(claim.now, claim.emailHmac, claim.referralCode),
    db
      .prepare(
        "UPDATE waitlist_referral_claims SET state = 'applied', outcome = 'accepted', " +
          'applied_at = ?, updated_at = ? ' +
          `WHERE email_hmac = ? AND group_id = ${activeGroup} AND state <> 'applied' ` +
          'AND EXISTS (SELECT 1 FROM group_associations a JOIN waitlist_registrants w ON w.id = a.registrant_id ' +
          `WHERE w.email_hmac = ? AND a.group_id = ${activeGroup})`,
      )
      .bind(
        claim.now,
        claim.now,
        claim.emailHmac,
        claim.referralCode,
        claim.emailHmac,
        claim.referralCode,
      ),
  ]);
  const row = await db
    .prepare(
      'SELECT c.state AS state FROM waitlist_referral_claims c JOIN groups g ON g.id = c.group_id ' +
        'WHERE c.email_hmac = ? AND g.referral_code = ?',
    )
    .bind(claim.emailHmac, claim.referralCode)
    .first<{ state: 'applied' | 'pending' | 'abandoned' }>();
  return row?.state ?? null;
}

/**
 * Best-effort record of a provider outcome that did not confirm the registration.
 *
 * A definite refusal (`rejected`) abandons the claim only when no earlier
 * attempt may have succeeded (`outcome = 'unknown'` on a first attempt). If an
 * earlier attempt was uncertain, the claim stays `pending` and `uncertain` so
 * it remains in the operator queue.
 */
export async function recordReferralClaimOutcome(
  db: D1Like,
  claim: { emailHmac: string; referralCode: string; outcome: ClaimOutcome; now: number },
): Promise<void> {
  await db
    .prepare(
      'UPDATE waitlist_referral_claims SET updated_at = ?, ' +
        "outcome = CASE WHEN ? = 'rejected' AND outcome <> 'unknown' THEN outcome ELSE ? END, " +
        "state = CASE WHEN ? = 'rejected' AND outcome = 'unknown' THEN 'abandoned' ELSE state END " +
        "WHERE email_hmac = ? AND state = 'pending' " +
        'AND group_id = (SELECT id FROM groups WHERE referral_code = ?)',
    )
    .bind(
      claim.now,
      claim.outcome,
      claim.outcome,
      claim.outcome,
      claim.emailHmac,
      claim.referralCode,
    )
    .run();
}
