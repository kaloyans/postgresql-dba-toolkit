#!/usr/bin/env bash
# setup-replication.sh — Configure PostgreSQL streaming replication
#
# Run this on the PRIMARY server first, then on the REPLICA.
#
# Usage:
#   On primary:  ./setup-replication.sh primary
#   On replica:  ./setup-replication.sh replica --primary-host 10.0.2.11

set -euo pipefail

ROLE="${1:-}"
PRIMARY_HOST=""
REPLICATION_USER="replicator"
REPLICATION_SLOT="replica_01"
PG_DATA="${PGDATA:-/var/lib/postgresql/15/main}"
PG_USER="${PGUSER:-postgres}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    primary|replica) ROLE="$1" ;;
    --primary-host)  PRIMARY_HOST="$2"; shift ;;
  esac
  shift
done

log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] [$ROLE] $*"; }
die() { log "ERROR: $*"; exit 1; }

setup_primary() {
  log "Configuring PRIMARY server..."

  # Create replication user
  psql -U "$PG_USER" -c "
    DO \$\$
    BEGIN
      IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = '$REPLICATION_USER') THEN
        CREATE ROLE $REPLICATION_USER WITH REPLICATION LOGIN PASSWORD 'CHANGE_ME_STRONG_PASSWORD';
      END IF;
    END
    \$\$;
  "
  log "✓ Replication user created: $REPLICATION_USER"

  # Create replication slot
  psql -U "$PG_USER" -c "
    SELECT pg_create_physical_replication_slot('$REPLICATION_SLOT')
    WHERE NOT EXISTS (
      SELECT FROM pg_replication_slots WHERE slot_name = '$REPLICATION_SLOT'
    );
  "
  log "✓ Replication slot created: $REPLICATION_SLOT"

  # Reload pg_hba.conf changes
  psql -U "$PG_USER" -c "SELECT pg_reload_conf();"
  log "✓ Configuration reloaded"
  log ""
  log "Next steps:"
  log "  1. Add to pg_hba.conf: host replication $REPLICATION_USER <replica_ip>/32 scram-sha-256"
  log "  2. Verify postgresql.conf settings (see replication/primary.conf)"
  log "  3. Run this script on the replica with: ./setup-replication.sh replica --primary-host $(hostname -I | awk '{print $1}')"
}

setup_replica() {
  [[ -z "$PRIMARY_HOST" ]] && die "Primary host required (--primary-host)"

  log "Configuring REPLICA server (primary: $PRIMARY_HOST)..."

  # Stop PostgreSQL
  systemctl stop postgresql || true

  # Clear data directory
  log "Clearing data directory: $PG_DATA"
  rm -rf "${PG_DATA:?}"/*

  # Base backup from primary
  log "Running pg_basebackup from $PRIMARY_HOST..."
  pg_basebackup \
    -h "$PRIMARY_HOST" \
    -U "$REPLICATION_USER" \
    -D "$PG_DATA" \
    -P \
    -Xs \
    -R \
    --slot="$REPLICATION_SLOT"

  log "✓ Base backup complete"

  # Fix permissions
  chown -R postgres:postgres "$PG_DATA"
  chmod 700 "$PG_DATA"

  # Start PostgreSQL
  systemctl start postgresql
  log "✓ Replica started"

  sleep 3

  # Verify replication
  psql -U "$PG_USER" -c "SELECT * FROM pg_stat_wal_receiver;" | grep -q "streaming" \
    && log "✓ Streaming replication active" \
    || log "WARNING: Check pg_stat_wal_receiver — replication may not be active"
}

case "$ROLE" in
  primary) setup_primary ;;
  replica) setup_replica ;;
  *)
    echo "Usage: $0 {primary|replica} [--primary-host HOST]"
    exit 1
    ;;
esac
