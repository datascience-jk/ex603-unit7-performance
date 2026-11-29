# EX 603 Unit 7: Query Performance Sprint (Cadence "Year in Music")

**Name:** Jonathan Kahng
**Teammates:** None. Completed solo (non-attendee option), same pre-work, reports and deliverables.

Fixes for three slow reports on the Unit 7 scale-up dataset (`plays` about 3,000,226 rows) in `ex603_data`, with before and after `EXPLAIN (ANALYZE, BUFFERS)` plans from my own database.

| Report | Root cause | Fix | Plan change |
|---|---|---|---|
| A: Top Songs This Year | No index matched `user_id =` plus the `played_at` range, so plays got a full scan | Composite covering index `(user_id, played_at) INCLUDE (track_id)` | Seq Scan to Index Only Scan |
| B: Top Listeners This Month | `DATE(played_at)` wraps the indexed column, so it isn't SARGable | Half-open range on the raw column, plus a covering `(played_at) INCLUDE (user_id, play_duration_seconds)` index replacing `idx_plays_played_at` | Seq Scan to Index Only Scan on `idx_plays_played_at_covering` |
| C (bonus): Recent Listening | Walked the global timeline index, filtering out other listeners | Reuses Report A's index (no new index) | Index Scan Backward on `idx_plays_played_at` to Index Only Scan Backward on `idx_plays_user_played_at` |

## Layout

```
report_a/         before_plan.txt  fix.sql  after_plan.txt
report_b/         before_plan.txt  fix.sql  after_plan.txt
report_c_bonus/   before_plan.txt  fix.sql  after_plan.txt
indexes.sql               every index kept, one reason each
schema_recommendation.md  region design decision
capture_plans.sql         regenerates all six plan files
```

## Reproduce

After loading the Unit 7 data, run from the repo root:

```
psql -d ex603_data -f capture_plans.sql
```

The script resets to the sprint starting point (only `idx_plays_played_at`), captures the before plans, applies `indexes.sql`, captures the after plans, and checks that Report B's rewrite returns the same rows.
