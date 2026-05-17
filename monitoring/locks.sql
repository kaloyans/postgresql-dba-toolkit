-- locks.sql
-- Detect blocking locks and lock wait chains
--
-- Usage: psql -d mydb -f monitoring/locks.sql

\echo '=== ACTIVE LOCKS ==='

SELECT
    pid,
    usename,
    pg_blocking_pids(pid)   AS blocked_by,
    wait_event_type,
    wait_event,
    state,
    round(extract(epoch FROM now() - query_start), 1) AS query_sec,
    left(query, 100)        AS query_snippet
FROM pg_stat_activity
WHERE cardinality(pg_blocking_pids(pid)) > 0
ORDER BY query_start;

\echo ''
\echo '=== LOCK WAIT CHAIN ==='

SELECT
    blocked.pid                         AS blocked_pid,
    blocked.usename                     AS blocked_user,
    blocking.pid                        AS blocking_pid,
    blocking.usename                    AS blocking_user,
    blocked_locks.locktype,
    blocked_locks.relation::regclass    AS locked_table,
    round(extract(epoch FROM now() - blocked.query_start), 1) AS wait_sec,
    left(blocked.query, 80)             AS blocked_query,
    left(blocking.query, 80)            AS blocking_query
FROM pg_catalog.pg_locks    AS blocked_locks
JOIN pg_catalog.pg_stat_activity AS blocked
    ON blocked.pid = blocked_locks.pid
JOIN pg_catalog.pg_locks    AS blocking_locks
    ON  blocking_locks.locktype = blocked_locks.locktype
    AND blocking_locks.relation IS NOT DISTINCT FROM blocked_locks.relation
    AND blocking_locks.granted = true
    AND blocking_locks.pid != blocked_locks.pid
JOIN pg_catalog.pg_stat_activity AS blocking
    ON blocking.pid = blocking_locks.pid
WHERE NOT blocked_locks.granted
ORDER BY wait_sec DESC;

-- To kill a blocking query:
-- SELECT pg_terminate_backend(<blocking_pid>);
