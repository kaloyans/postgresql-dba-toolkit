-- replication_status.sql
-- Monitor streaming replication lag and slot health
--
-- Run on PRIMARY:  psql -f monitoring/replication_status.sql
-- Run on REPLICA:  psql -f monitoring/replication_status.sql

\echo '=== REPLICATION SLOTS (run on PRIMARY) ==='

SELECT
    slot_name,
    plugin,
    slot_type,
    active,
    active_pid,
    pg_size_pretty(
        pg_wal_lsn_diff(pg_current_wal_lsn(), restart_lsn)
    )                       AS retained_wal,
    pg_size_pretty(
        pg_wal_lsn_diff(pg_current_wal_lsn(), confirmed_flush_lsn)
    )                       AS replication_lag
FROM pg_replication_slots;

\echo ''
\echo '=== REPLICATION SENDERS (run on PRIMARY) ==='

SELECT
    pid,
    usename,
    application_name,
    client_addr,
    state,
    sent_lsn,
    write_lsn,
    flush_lsn,
    replay_lsn,
    pg_size_pretty(
        pg_wal_lsn_diff(sent_lsn, replay_lsn)
    )                       AS replay_lag,
    sync_state
FROM pg_stat_replication;

\echo ''
\echo '=== WAL RECEIVER STATUS (run on REPLICA) ==='

SELECT
    status,
    receive_start_lsn,
    received_lsn,
    last_msg_send_time,
    last_msg_receipt_time,
    round(extract(epoch FROM
        (now() - last_msg_receipt_time)), 2)   AS seconds_since_last_msg,
    sender_host,
    sender_port,
    slot_name
FROM pg_stat_wal_receiver;
