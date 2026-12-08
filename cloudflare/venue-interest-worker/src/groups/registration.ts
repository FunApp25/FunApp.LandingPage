import { moderateGroupName } from './moderation';
import {
  claimSynchronization,
  findRegistration,
  insertGroupRegistration,
  recordSynchronizationOutcome,
  type D1Like,
  type StoredRegistration,
} from './repository';

/**
 * Provider result classification. `failed` means the provider definitely did
 * not process the submission; `uncertain` means it may have.
 */
export type SyncOutcome = 'synced' | 'failed' | 'rejected' | 'uncertain';

export type RegistrationResult =
  | { kind: 'conflict' }
  | { kind: 'name_rejected' }
  | {
      kind: 'ok';
      created: boolean;
      referralCode: string;
      synchronization: 'complete' | 'pending';
    };

export interface RegistrationInput {
  submissionId: string;
  groupName: string;
  emailHmac: string;
  payloadHmac: string;
}

/**
 * Operator-facing signal about one synchronization attempt. It carries no
 * personal data. Emitted only when this request actually claimed the attempt
 * (or failed to), never when a replay finds an existing non-synced state.
 */
export type SynchronizationEvent =
  | { kind: 'outcome'; outcome: Exclude<SyncOutcome, 'synced'> }
  | { kind: 'claim_failed' }
  | { kind: 'outcome_not_recorded'; outcome: SyncOutcome };

export interface RegistrationDependencies {
  db: D1Like;
  now(): number;
  newId(): string;
  generateReferralCode(): string;
  /** Delivers to the CRM for this group code. Must not be called twice for one attempt. */
  submit(referralCode: string): Promise<SyncOutcome>;
  maxCodeAttempts?: number;
  observe?(submissionId: string, event: SynchronizationEvent): void;
}

export class GroupsStorageError extends Error {}

const defaultMaxCodeAttempts = 5;

/**
 * D1 is written first and is canonical. The CRM is called only after a
 * single-winner claim marks the attempt `submitting`, so a crash, timeout or
 * failed outcome write leaves a visible "outcome unknown" state that replays
 * never resubmit. Exactly-once delivery across D1 and HubSpot is not claimed.
 */
export async function registerGroup(
  deps: RegistrationDependencies,
  input: RegistrationInput,
): Promise<RegistrationResult> {
  try {
    let created = false;
    let registration = await findRegistration(deps.db, input.submissionId);

    // Moderate only a new registration so a replay is never re-judged.
    const verdict = registration === null ? moderateGroupName(input.groupName) : 'clear';

    if (verdict === 'reject') {
      return { kind: 'name_rejected' };
    } else if (registration === null) {
      const attempts = deps.maxCodeAttempts ?? defaultMaxCodeAttempts;

      for (let attempt = 0; registration === null && attempt < attempts; attempt++) {
        const referralCode = deps.generateReferralCode();
        const groupId = deps.newId();

        try {
          await insertGroupRegistration(deps.db, {
            ...input,
            nameScreening: verdict,
            organiserId: deps.newId(),
            groupId,
            referralCode,
            now: deps.now(),
          });
          created = true;
          registration = {
            groupId,
            referralCode,
            payloadHmac: input.payloadHmac,
            syncState: 'pending',
          };
        } catch (error) {
          if (isUniqueViolation(error)) {
            // Either a concurrent request won this submission or the code collided.
            registration = await findRegistration(deps.db, input.submissionId);
          } else {
            throw error;
          }
        }
      }
    }

    if (registration === null) {
      throw new GroupsStorageError('Referral code attempts exhausted');
    } else if (registration.payloadHmac !== input.payloadHmac) {
      return { kind: 'conflict' };
    } else {
      return {
        kind: 'ok',
        created,
        referralCode: registration.referralCode,
        synchronization: await synchronize(deps, input.submissionId, registration),
      };
    }
  } catch (error) {
    throw error instanceof GroupsStorageError
      ? error
      : new GroupsStorageError('Group storage failed');
  }
}

async function synchronize(
  deps: RegistrationDependencies,
  submissionId: string,
  registration: StoredRegistration,
): Promise<'complete' | 'pending'> {
  if (registration.syncState === 'synced') {
    return 'complete';
  } else if (
    registration.syncState !== 'pending' &&
    registration.syncState !== 'failed'
  ) {
    // submitting, uncertain and rejected are never resubmitted automatically.
    return 'pending';
  }

  let claimed: boolean;
  try {
    claimed = await claimSynchronization(deps.db, submissionId, deps.now());
  } catch {
    deps.observe?.(submissionId, { kind: 'claim_failed' });
    return 'pending';
  }

  if (claimed) {
    let outcome: SyncOutcome;
    try {
      outcome = await deps.submit(registration.referralCode);
    } catch {
      outcome = 'uncertain';
    }

    try {
      await recordSynchronizationOutcome(
        deps.db,
        submissionId,
        outcome,
        deps.now(),
      );
    } catch {
      // The row stays `submitting`, which later replays treat as uncertain.
      deps.observe?.(submissionId, { kind: 'outcome_not_recorded', outcome });
      return 'pending';
    }

    if (outcome === 'synced') {
      return 'complete';
    } else {
      deps.observe?.(submissionId, { kind: 'outcome', outcome });
      return 'pending';
    }
  } else {
    return 'pending';
  }
}

function isUniqueViolation(error: unknown): boolean {
  return error instanceof Error && error.message.includes('UNIQUE constraint failed');
}
