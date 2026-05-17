-- indexes.sql
-- Index analysis: unused, duplicate, missing, and bloated indexes
--
-- Usage: psql -d mydb -f performance/indexes.sql

\echo '=== UNUSED INDEXES (candidates for removal) ==='
\echo 'NOTE: Reset pg_stat_user_indexes after each deploy. Review before dropping.'

SELECT
    schemaname,
    relname         AS table_name,
    indexrelname    AS index_name,
    idx_scan        AS times_used,
    pg_size_pretty(pg_relation_size(indexrelid)) AS index_size
FROM pg_stat_user_indexes
JOIN pg_index USING (indexrelid)
WHERE idx_scan = 0
  AND NOT indisunique
  AND NOT indisprimary
ORDER BY pg_relation_size(indexrelid) DESC;

\echo ''
\echo '=== DUPLICATE INDEXES ==='

SELECT
    indrelid::regclass  AS table_name,
    array_agg(indexrelid::regclass) AS duplicate_indexes,
    pg_size_pretty(sum(pg_relation_size(indexrelid))) AS wasted_size
FROM pg_index
GROUP BY indrelid, indkey
HAVING count(*) > 1
ORDER BY sum(pg_relation_size(indexrelid)) DESC;

\echo ''
\echo '=== MISSING INDEXES (high seq scan tables) ==='

SELECT
    relname             AS table_name,
    seq_scan,
    idx_scan,
    n_live_tup          AS row_count,
    pg_size_pretty(pg_relation_size(relid)) AS table_size,
    round(seq_scan::numeric / NULLIF(seq_scan + idx_scan, 0) * 100, 1) AS seq_pct
FROM pg_stat_user_tables
WHERE seq_scan > 100
  AND n_live_tup > 10000
  AND seq_scan > idx_scan
ORDER BY seq_scan DESC
LIMIT 20;

\echo ''
\echo '=== INDEX HIT RATE (should be > 99%) ==='

SELECT
    relname         AS table_name,
    round(
        idx_blks_hit::numeric / NULLIF(idx_blks_hit + idx_blks_read, 0) * 100, 2
    )               AS index_hit_rate_pct,
    idx_blks_hit    AS cache_hits,
    idx_blks_read   AS disk_reads
FROM pg_statio_user_indexes
WHERE idx_blks_hit + idx_blks_read > 0
ORDER BY index_hit_rate_pct ASC
LIMIT 20;
