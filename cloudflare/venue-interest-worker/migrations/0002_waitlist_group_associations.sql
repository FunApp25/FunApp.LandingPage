-- Waitlist registrants and their group links.
--
-- Associations are self-reported, not verified membership, and confer no
-- permissions. The original signup referral is recorded once and never changes;
-- later associations are separate rows.

CREATE TABLE waitlist_registrants (
  id TEXT PRIMARY KEY NOT NULL CHECK (length(id) = 36),
  email_hmac TEXT NOT NULL UNIQUE CHECK (length(email_hmac) = 64),
  original_referral_group_id TEXT REFERENCES groups (id) ON DELETE RESTRICT,
  created_at INTEGER NOT NULL
) STRICT;

CREATE INDEX waitlist_registrants_referral_idx
  ON waitlist_registrants (original_referral_group_id)
  WHERE original_referral_group_id IS NOT NULL;

CREATE TRIGGER waitlist_original_referral_immutable
BEFORE UPDATE OF original_referral_group_id ON waitlist_registrants
WHEN NEW.original_referral_group_id IS NOT OLD.original_referral_group_id
BEGIN
  SELECT RAISE(ABORT, 'original referral attribution is immutable');
END;

CREATE TABLE group_associations (
  registrant_id TEXT NOT NULL REFERENCES waitlist_registrants (id) ON DELETE CASCADE,
  group_id TEXT NOT NULL REFERENCES groups (id) ON DELETE RESTRICT,
  created_at INTEGER NOT NULL,
  PRIMARY KEY (registrant_id, group_id)
) STRICT, WITHOUT ROWID;

CREATE INDEX group_associations_group_idx ON group_associations (group_id);
