-- slow_queries.sql
-- Top 20 slowest queries from pg_stat_statements (last reset)
-- Requires: CREATE EXTENSION pg_stat_statements;
--
-- Usage: psql -d mydb -f monitoring/slow_queries.sql

\echo '=== TOP 20 SLOW QUERIES ==='

SELECT
    round(total_exec_time::numeric, 2)          AS total_ms,
    calls,
    round(mean_exec_time::numeric, 2)           AS avg_ms,
    round(stddev_exec_time::numeric, 2)         AS stddev_ms,
    round((100 * total_exec_time /
        sum(total_exec_time) OVER ())::numeric, 2) AS pct_total,
    rows,
    round(rows::numeric / calls, 2)             AS rows_per_call,
    left(query, 120)                            AS query_snippet
FROM pg_stat_statements
WHERE calls > 5
ORDER BY mean_exec_time DESC
LIMIT 20;

\echo ''
\echo '=== QUERIES WITH MOST TOTAL TIME ==='

SELECT
    round(total_exec_time::numeric, 2)          AS total_ms,
    calls,
    round(mean_exec_time::numeric, 2)           AS avg_ms,
    left(query, 120)                            AS query_snippet
FROM pg_stat_statements
ORDER BY total_exec_time DESC
LIMIT 10;

\echo ''
\echo '=== HIGH ROW COUNT QUERIES (potential full scans) ==='

SELECT
    calls,
    round(rows::numeric / calls, 2)             AS avg_rows,
    round(mean_exec_time::numeric, 2)           AS avg_ms,
    left(query, 120)                            AS query_snippet
FROM pg_stat_statements
WHERE calls > 5
  AND rows / calls > 10000
ORDER BY rows / calls DESC
LIMIT 10;
