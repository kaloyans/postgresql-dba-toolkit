-- bloat.sql
-- Detect table and index bloat — dead tuples, wasted space
-- Run after heavy write/delete workloads to identify VACUUM candidates
--
-- Usage: psql -d mydb -f monitoring/bloat.sql

\echo '=== TABLE BLOAT — Dead Tuples ==='

SELECT
    schemaname,
    relname                                         AS table_name,
    n_live_tup                                      AS live_rows,
    n_dead_tup                                      AS dead_rows,
    round(n_dead_tup::numeric /
        NULLIF(n_live_tup + n_dead_tup, 0) * 100, 2) AS dead_pct,
    pg_size_pretty(pg_total_relation_size(relid))   AS total_size,
    last_vacuum,
    last_autovacuum,
    last_analyze
FROM pg_stat_user_tables
WHERE n_dead_tup > 1000
ORDER BY n_dead_tup DESC
LIMIT 20;

\echo ''
\echo '=== TABLES NEVER VACUUMED OR ANALYZED ==='

SELECT
    schemaname,
    relname AS table_name,
    n_live_tup,
    last_vacuum,
    last_autovacuum,
    last_analyze
FROM pg_stat_user_tables
WHERE last_vacuum IS NULL
  AND last_autovacuum IS NULL
ORDER BY n_live_tup DESC
LIMIT 10;

\echo ''
\echo '=== LARGEST TABLES ==='

SELECT
    schemaname,
    tablename,
    pg_size_pretty(pg_total_relation_size(schemaname||'.'||tablename)) AS total_size,
    pg_size_pretty(pg_relation_size(schemaname||'.'||tablename))       AS table_size,
    pg_size_pretty(pg_indexes_size(schemaname||'.'||tablename))        AS index_size
FROM pg_tables
WHERE schemaname NOT IN ('pg_catalog', 'information_schema')
ORDER BY pg_total_relation_size(schemaname||'.'||tablename) DESC
LIMIT 15;
