# PostgreSQL Operations Runbook

## Quick Reference

| Issue | First Check | Script |
|---|---|---|
| Slow queries | `monitoring/slow_queries.sql` | — |
| Table bloat | `monitoring/bloat.sql` | `maintenance/vacuum.sh` |
| Blocking locks | `monitoring/locks.sql` | `SELECT pg_terminate_backend(pid)` |
| Too many connections | `monitoring/connections.sql` | Restart PgBouncer |
| Replication lag | `monitoring/replication_status.sql` | Check network / disk I/O |
| High CPU | `monitoring/slow_queries.sql` | Look for missing indexes |

---

## Common Procedures

### Kill a blocking query
```sql
-- Find the blocking PID
SELECT pid, query FROM pg_stat_activity WHERE pid = ANY(pg_blocking_pids(<blocked_pid>));

-- Terminate it
SELECT pg_terminate_backend(<blocking_pid>);
```

### Identify missing index
```sql
-- Run EXPLAIN ANALYZE on the slow query
EXPLAIN (ANALYZE, BUFFERS, FORMAT TEXT) SELECT ...;
-- Look for: Seq Scan on large tables → candidate for index
```

### Emergency: too many connections
```bash
# Bounce PgBouncer (no app downtime)
systemctl restart pgbouncer

# If no PgBouncer — kill idle connections
psql -c "SELECT pg_terminate_backend(pid)
         FROM pg_stat_activity
         WHERE state = 'idle'
           AND query_start < now() - interval '10 minutes';"
```

### Manual backup before risky migration
```bash
./backup/pg_backup.sh -d myapp
# Verify
ls -lh /var/backups/postgresql/myapp_*.sql.gz
```

### Promote replica to primary (failover)
```bash
# On replica server:
pg_ctl promote -D /var/lib/postgresql/15/main
# OR
touch /tmp/postgresql.trigger.5432   # if trigger_file is configured
```

---

## Health Check Queries

```sql
-- Database size
SELECT datname, pg_size_pretty(pg_database_size(datname)) FROM pg_database ORDER BY 2 DESC;

-- Cache hit ratio (should be > 99%)
SELECT round(blks_hit * 100.0 / NULLIF(blks_hit + blks_read, 0), 2) AS cache_hit_pct
FROM pg_stat_database WHERE datname = current_database();

-- Transaction rate
SELECT datname, xact_commit + xact_rollback AS total_tx,
       round(xact_rollback * 100.0 / NULLIF(xact_commit + xact_rollback, 0), 2) AS rollback_pct
FROM pg_stat_database WHERE datname NOT IN ('template0','template1');
```
