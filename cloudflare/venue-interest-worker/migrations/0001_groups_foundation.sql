-- Fun App groups and societies: canonical group identity and referral codes.
--
-- Privacy: no names or email addresses are stored here. Email-derived
-- identifiers are keyed HMAC-SHA-256 hex digests computed by the Worker.
-- D1 migrations are forward-only; see README "Groups D1 database" for rollback.

CREATE TABLE organisers (
  id TEXT PRIMARY KEY NOT NULL CHECK (length(id) = 36),
  email_hmac TEXT NOT NULL UNIQUE CHECK (length(email_hmac) = 64),
  created_at INTEGER NOT NULL
) STRICT;

-- One organiser may own many independent groups.
CREATE TABLE groups (
  id TEXT PRIMARY KEY NOT NULL CHECK (length(id) = 36),
  referral_code TEXT NOT NULL UNIQUE CHECK (length(referral_code) = 10),
  organiser_id TEXT NOT NULL REFERENCES organisers (id) ON DELETE RESTRICT,
  submitted_name TEXT NOT NULL CHECK (length(submitted_name) BETWEEN 1 AND 120),
  -- Referral validity is independent of name moderation: any active group's
  -- code works, whether or not its name has been approved.
  status TEXT NOT NULL DEFAULT 'active'
    CHECK (status IN ('active', 'suspended', 'archived')),
  -- Automated lexical screen result at registration ('reject' is never stored).
  name_screening TEXT NOT NULL CHECK (name_screening IN ('clear', 'review')),
  -- Operator review of the name. Only an approved name is ever public.
  name_status TEXT NOT NULL DEFAULT 'pending'
    CHECK (name_status IN ('pending', 'approved', 'rejected')),
  name_reviewed_at INTEGER,
  -- Set only on approval (may differ from submitted_name, e.g. capitalisation).
  public_display_name TEXT CHECK (
    public_display_name IS NULL OR length(public_display_name) BETWEEN 1 AND 120
  ),
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL,
  CHECK ((name_status = 'approved') = (public_display_name IS NOT NULL)),
  CHECK (name_status = 'pending' OR name_reviewed_at IS NOT NULL)
) STRICT;

CREATE INDEX groups_organiser_idx ON groups (organiser_id);

-- Operator review queue: unreviewed names, flagged ones first, oldest first.
CREATE INDEX groups_name_review_idx
  ON groups (name_screening DESC, created_at)
  WHERE name_status = 'pending';

CREATE TRIGGER groups_identity_immutable
BEFORE UPDATE OF id, referral_code ON groups
BEGIN
  SELECT RAISE(ABORT, 'group id and referral code are permanent');
END;

-- Idempotency and HubSpot synchronization ledger for each group registration.
-- sync_state: pending (never attempted), submitting (attempt claimed, outcome
-- unknown), synced, failed (provider definitely declined; retryable),
-- rejected (provider validation failure; needs operator action) and uncertain
-- (outcome unknown; reconciled by an operator, never blindly retried).
CREATE TABLE group_registrations (
  submission_id TEXT PRIMARY KEY NOT NULL CHECK (length(submission_id) = 36),
  group_id TEXT NOT NULL UNIQUE REFERENCES groups (id) ON DELETE RESTRICT,
  payload_hmac TEXT NOT NULL CHECK (length(payload_hmac) = 64),
  sync_state TEXT NOT NULL DEFAULT 'pending'
    CHECK (sync_state IN ('pending', 'submitting', 'synced', 'failed', 'rejected', 'uncertain')),
  sync_attempts INTEGER NOT NULL DEFAULT 0,
  last_attempt_at INTEGER,
  synced_at INTEGER,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
) STRICT;

CREATE INDEX group_registrations_unsynced_idx
  ON group_registrations (sync_state, updated_at)
  WHERE sync_state <> 'synced';
