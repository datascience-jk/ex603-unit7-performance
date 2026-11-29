-- Every index I am keeping on plays (the primary key index is created by its constraint).
-- No overlaps: the two indexes lead with different columns, so neither is a prefix of the other.

-- Replaced: the starting idx_plays_played_at is superseded by the covering version below,
-- which has the same key column, so keeping both would overlap.
DROP INDEX IF EXISTS idx_plays_played_at;

-- Time range across all listeners, carrying user_id and duration so Report B never touches the table (Index Only Scan).
CREATE INDEX IF NOT EXISTS idx_plays_played_at_covering
    ON plays (played_at) INCLUDE (user_id, play_duration_seconds);

-- One listener's plays in time order, covering track_id (Report A range, Report C newest-first, both Index Only Scans).
CREATE INDEX IF NOT EXISTS idx_plays_user_played_at
    ON plays (user_id, played_at) INCLUDE (track_id);

-- Not kept: a standalone index on plays (user_id) would be redundant, because
-- idx_plays_user_played_at already starts with user_id and serves the same lookups.

VACUUM ANALYZE plays;  -- refreshes statistics and the visibility map so index-only scans skip the table
