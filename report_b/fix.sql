-- Report B: "Top Listeners This Month"
-- Problem 1: DATE(p.played_at) wraps the indexed column in a function, so the B-tree on
-- played_at can't be used (not SARGable). Postgres computes DATE() for all 3M rows and
-- filters, which forces a Seq Scan. It also can't estimate the row count well.
-- Fix 1: compare the raw column to a half-open range. Same rows (Dec 1 00:00 up to, but
-- not including, Jan 1 00:00), and now the played_at index does the filtering.
--
-- Problem 2: with only (played_at) indexed, Postgres finds December's ~123K plays in the
-- index but still has to read nearly every table page for user_id and duration, because
-- December's plays are scattered across the whole table.
-- Fix 2: replace idx_plays_played_at with a covering version that also stores user_id
-- and play_duration_seconds, so the report is answered from the index alone.

DROP INDEX IF EXISTS idx_plays_played_at;
CREATE INDEX IF NOT EXISTS idx_plays_played_at_covering
    ON plays (played_at) INCLUDE (user_id, play_duration_seconds);
VACUUM ANALYZE plays;

SELECT a.account_id, a.name,
       ROUND(SUM(p.play_duration_seconds) / 60.0, 1) AS minutes
FROM   accounts a
JOIN   plays p ON p.user_id = a.account_id
WHERE  p.played_at >= '2025-12-01'
  AND  p.played_at <  '2026-01-01'
GROUP  BY a.account_id, a.name
ORDER  BY minutes DESC NULLS LAST, a.account_id ASC
LIMIT  20;
