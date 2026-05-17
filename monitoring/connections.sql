-- connections.sql
-- Monitor active connections, idle sessions, and connection pool health
--
-- Usage: psql -d mydb -f monitoring/connections.sql

\echo '=== CONNECTION SUMMARY ==='

SELECT
    count(*)                                    AS total,
    count(*) FILTER (WHERE state = 'active')    AS active,
    count(*) FILTER (WHERE state = 'idle')      AS idle,
    count(*) FILTER (WHERE state = 'idle in transaction') AS idle_in_tx,
    count(*) FILTER (WHERE wait_event_type IS NOT NULL)   AS waiting,
    (SELECT setting::int FROM pg_settings WHERE name = 'max_connections') AS max_connections,
    round(count(*) * 100.0 /
        (SELECT setting::int FROM pg_settings WHERE name = 'max_connections'), 1) AS used_pct
FROM pg_stat_activity
WHERE pid <> pg_backend_pid();

\echo ''
\echo '=== CONNECTIONS BY DATABASE AND USER ==='

SELECT
    datname     AS database,
    usename     AS username,
    state,
    count(*)    AS connections
FROM pg_stat_activity
WHERE pid <> pg_backend_pid()
GROUP BY datname, usename, state
ORDER BY connections DESC;

\echo ''
\echo '=== LONG-RUNNING QUERIES (> 5 minutes) ==='

SELECT
    pid,
    usename,
    datname,
    state,
    round(extract(epoch FROM now() - query_start) / 60, 1) AS minutes,
    wait_event_type,
    wait_event,
    left(query, 100) AS query_snippet
FROM pg_stat_activity
WHERE state != 'idle'
  AND query_start < now() - interval '5 minutes'
  AND pid <> pg_backend_pid()
ORDER BY query_start;

\echo ''
\echo '=== IDLE IN TRANSACTION > 2 minutes (potential problem sessions) ==='

SELECT
    pid,
    usename,
    datname,
    round(extract(epoch FROM now() - state_change) / 60, 1) AS idle_tx_minutes,
    left(query, 100) AS last_query
FROM pg_stat_activity
WHERE state = 'idle in transaction'
  AND state_change < now() - interval '2 minutes'
ORDER BY state_change;
