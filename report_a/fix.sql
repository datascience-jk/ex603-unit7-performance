-- Report A: "Your Top Songs This Year"
-- Problem: the only index on plays was idx_plays_played_at, and a full year matches
-- every row, so the planner read all of plays (Seq Scan) and threw away the other
-- listeners' plays. The filter is user_id = (equality) plus a played_at range.
-- Fix: a composite index with the equality column first and the range column second,
-- so Postgres jumps straight to one listener's plays for the year. track_id rides
-- along via INCLUDE, so the scan never visits the table (Index Only Scan).
-- The query itself is unchanged. It was already SARGable.

CREATE INDEX IF NOT EXISTS idx_plays_user_played_at
    ON plays (user_id, played_at) INCLUDE (track_id);
ANALYZE plays;

SELECT s.song_id, s.title, COUNT(*) AS play_count
FROM   plays p
JOIN   songs s ON s.song_id = p.track_id
WHERE  p.user_id = 1
  AND  p.played_at >= '2025-01-01'
  AND  p.played_at <  '2026-01-01'
GROUP  BY s.song_id, s.title
ORDER  BY play_count DESC, s.song_id ASC
LIMIT  20;
