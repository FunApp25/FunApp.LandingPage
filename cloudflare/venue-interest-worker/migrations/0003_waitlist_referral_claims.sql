-- Durable lifecycle for a referred Here & Now registration.
--
-- The Worker records the member's intent BEFORE it submits to HubSpot, so a
-- crash, an ambiguous HubSpot outcome or a D1 outage after HubSpot accepts the
-- registration can never silently lose the referral: the claim stays
-- `pending` and is visible to operators.
--
-- Privacy: only the keyed email digest and the group id are stored, never an
-- email address. Claims are self-reported and confer no membership or rights.
--
-- state:   pending   intent recorded, association not yet written
--          applied   registrant and association written (set atomically)
--          abandoned the provider definitely declined, or an operator closed it
-- outcome: unknown   no provider outcome recorded (crash, or D1 down afterwards)
--          accepted  HubSpot confirmed (always accompanies `applied`)
--          rejected  HubSpot definitely did not process it
--          uncertain timeout, network error, 5xx: needs operator reconciliation

CREATE TABLE waitlist_referral_claims (
  email_hmac TEXT NOT NULL CHECK (length(email_hmac) = 64),
  group_id TEXT NOT NULL REFERENCES groups (id) ON DELETE RESTRICT,
  state TEXT NOT NULL DEFAULT 'pending'
    CHECK (state IN ('pending', 'applied', 'abandoned')),
  outcome TEXT NOT NULL DEFAULT 'unknown'
    CHECK (outcome IN ('unknown', 'accepted', 'rejected', 'uncertain')),
  attempts INTEGER NOT NULL DEFAULT 1,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL,
  applied_at INTEGER,
  PRIMARY KEY (email_hmac, group_id)
) STRICT, WITHOUT ROWID;

-- Operator reconciliation queue: unresolved claims, oldest first.
CREATE INDEX waitlist_referral_claims_pending_idx
  ON waitlist_referral_claims (created_at)
  WHERE state = 'pending';
