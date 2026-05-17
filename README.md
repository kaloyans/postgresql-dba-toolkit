# postgresql-dba-toolkit

> Production-grade PostgreSQL administration toolkit — backup automation, streaming replication, performance tuning, monitoring queries, and security hardening.

## Overview

```
┌─────────────────────────────────────────────────────────┐
│                  postgresql-dba-toolkit                  │
├──────────────┬──────────────┬──────────────┬────────────┤
│    Backup    │ Replication  │  Monitoring  │  Security  │
│  & Restore   │  Primary /   │  Slow queries│  Roles &   │
│  Automation  │  Replica     │  Bloat/Locks │  pg_hba    │
└──────────────┴──────────────┴──────────────┴────────────┘
```

## Structure

| Directory | Purpose |
|---|---|
| `backup/` | Automated backup scripts with retention and restore testing |
| `replication/` | Streaming replication setup — primary + replica |
| `monitoring/` | SQL queries for performance, bloat, locks, connections |
| `performance/` | postgresql.conf tuning + index analysis |
| `security/` | Role management, pg_hba, audit logging |
| `maintenance/` | VACUUM, ANALYZE, bloat cleanup automation |
| `docs/` | Architecture diagrams and operational runbooks |

## Quick Reference

```bash
# Run backup
./backup/pg_backup.sh

# Check slow queries (last 24h)
psql -f monitoring/slow_queries.sql

# Check table bloat
psql -f monitoring/bloat.sql

# Check active locks
psql -f monitoring/locks.sql
```

## Requirements

- PostgreSQL 14+ (tested on 15 and 16)
- Ubuntu 22.04 / Debian 12
- `pg_dump`, `pg_basebackup` available on PATH
- Passwordless `.pgpass` or environment variables for automation

## Related Repos

- [ansible-infrastructure-automation](https://github.com/kaloyans/ansible-infrastructure-automation) — deploy and configure PostgreSQL hosts
- [infra-monitoring-stack](https://github.com/kaloyans/infra-monitoring-stack) — Prometheus + Grafana dashboards (postgres_exporter)
- [incident-runbooks](https://github.com/kaloyans/incident-runbooks) — DB incident response procedures
