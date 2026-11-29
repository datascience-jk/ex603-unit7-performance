-- Bonus Report C: "Your Recent Listening"
-- Problem: with only idx_plays_played_at, Postgres walks the whole table's timeline
-- backward from the newest play and throws away every play that isn't user 1's
-- until it finds 50 of them, fetching a heap row for each.
-- Fix: no new index. idx_plays_user_played_at from Report A already holds all three
-- columns this query needs from plays (user_id, played_at as keys, track_id as
-- INCLUDE). Its entries for user 1 are already sorted by played_at, so Postgres
-- reads them backward and stops after 50 (Index Only Scan Backward, no sort).
-- The query is unchanged.

SELECT p.played_at, s.title
FROM   plays p
JOIN   songs s ON s.song_id = p.track_id
WHERE  p.user_id = 1
ORDER  BY p.played_at DESC
LIMIT  50;
