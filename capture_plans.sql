-- Captures before/after EXPLAIN (ANALYZE, BUFFERS) into the report folders.
-- Run from the repo root:   psql -d ex603_data -f capture_plans.sql
-- Each query runs once untimed first (\o /dev/null) so before and after both start from a warm cache.

\pset pager off
\set QA 'SELECT s.song_id, s.title, COUNT(*) AS play_count FROM plays p JOIN songs s ON s.song_id = p.track_id WHERE p.user_id = 1 AND p.played_at >= ''2025-01-01'' AND p.played_at < ''2026-01-01'' GROUP BY s.song_id, s.title ORDER BY play_count DESC, s.song_id ASC LIMIT 20'
\set QB_OLD 'SELECT a.account_id, a.name, ROUND(SUM(p.play_duration_seconds) / 60.0, 1) AS minutes FROM accounts a JOIN plays p ON p.user_id = a.account_id WHERE DATE(p.played_at) BETWEEN ''2025-12-01'' AND ''2025-12-31'' GROUP BY a.account_id, a.name ORDER BY minutes DESC NULLS LAST, a.account_id ASC LIMIT 20'
\set QB_NEW 'SELECT a.account_id, a.name, ROUND(SUM(p.play_duration_seconds) / 60.0, 1) AS minutes FROM accounts a JOIN plays p ON p.user_id = a.account_id WHERE p.played_at >= ''2025-12-01'' AND p.played_at < ''2026-01-01'' GROUP BY a.account_id, a.name ORDER BY minutes DESC NULLS LAST, a.account_id ASC LIMIT 20'
\set QC 'SELECT p.played_at, s.title FROM plays p JOIN songs s ON s.song_id = p.track_id WHERE p.user_id = 1 ORDER BY p.played_at DESC LIMIT 50'

-- ---------- Starting point (matches the sprint's starting script) ----------
DROP INDEX IF EXISTS idx_plays_user_played_at;
DROP INDEX IF EXISTS idx_plays_played_at_covering;
CREATE INDEX IF NOT EXISTS idx_plays_played_at ON plays (played_at);
ANALYZE plays;
\qecho 'Indexes on plays before the fixes:'
SELECT indexname FROM pg_indexes WHERE tablename = 'plays' ORDER BY 1;

-- ---------- BEFORE ----------
\o /dev/null
:QA ;
\o report_a/before_plan.txt
\qecho '-- Report A BEFORE. Indexes on plays: primary key + idx_plays_played_at'
EXPLAIN (ANALYZE, BUFFERS) :QA ;
\o /dev/null
:QB_OLD ;
\o report_b/before_plan.txt
\qecho '-- Report B BEFORE (WHERE DATE(p.played_at) BETWEEN ...)'
EXPLAIN (ANALYZE, BUFFERS) :QB_OLD ;
\o /dev/null
:QC ;
\o report_c_bonus/before_plan.txt
\qecho '-- Report C BEFORE. Indexes on plays: primary key + idx_plays_played_at'
EXPLAIN (ANALYZE, BUFFERS) :QC ;
\o

-- ---------- Apply the kept indexes ----------
\i indexes.sql

-- ---------- AFTER ----------
\o /dev/null
:QA ;
\o report_a/after_plan.txt
\qecho '-- Report A AFTER. Added idx_plays_user_played_at (user_id, played_at) INCLUDE (track_id)'
EXPLAIN (ANALYZE, BUFFERS) :QA ;
\o /dev/null
:QB_NEW ;
\o report_b/after_plan.txt
\qecho '-- Report B AFTER (WHERE p.played_at >= ''2025-12-01'' AND p.played_at < ''2026-01-01''). idx_plays_played_at replaced by idx_plays_played_at_covering (played_at) INCLUDE (user_id, play_duration_seconds)'
EXPLAIN (ANALYZE, BUFFERS) :QB_NEW ;
\o /dev/null
:QC ;
\o report_c_bonus/after_plan.txt
\qecho '-- Report C AFTER. Same query, served by idx_plays_user_played_at'
EXPLAIN (ANALYZE, BUFFERS) :QC ;
\o

-- ---------- Sanity check: Report B rewrite returns identical results ----------
\qecho 'Report B rows that differ between old and new WHERE (expect 0 and 0):'
WITH o AS (SELECT a.account_id, ROUND(SUM(p.play_duration_seconds)/60.0,1) m FROM accounts a JOIN plays p ON p.user_id = a.account_id WHERE DATE(p.played_at) BETWEEN '2025-12-01' AND '2025-12-31' GROUP BY 1),
     n AS (SELECT a.account_id, ROUND(SUM(p.play_duration_seconds)/60.0,1) m FROM accounts a JOIN plays p ON p.user_id = a.account_id WHERE p.played_at >= '2025-12-01' AND p.played_at < '2026-01-01' GROUP BY 1)
SELECT (SELECT count(*) FROM (SELECT * FROM o EXCEPT SELECT * FROM n) x) AS only_in_old,
       (SELECT count(*) FROM (SELECT * FROM n EXCEPT SELECT * FROM o) y) AS only_in_new;
\qecho 'Indexes on plays after the fixes:'
SELECT indexname, pg_size_pretty(pg_relation_size(indexname::regclass)) AS size FROM pg_indexes WHERE tablename = 'plays' ORDER BY 1;
