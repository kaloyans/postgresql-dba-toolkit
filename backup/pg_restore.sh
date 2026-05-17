#!/usr/bin/env bash
# pg_restore.sh — Restore a PostgreSQL database from a .sql.gz backup
#
# Usage:
#   ./pg_restore.sh -f /var/backups/postgresql/mydb_20240101_020000.sql.gz -d mydb
#   ./pg_restore.sh -f mydb_20240101.sql.gz -d mydb_restored  # restore to new DB

set -euo pipefail

PG_HOST="${PGHOST:-localhost}"
PG_PORT="${PGPORT:-5432}"
PG_USER="${PGUSER:-postgres}"
BACKUP_FILE=""
TARGET_DB=""

while getopts "f:d:h" opt; do
  case $opt in
    f) BACKUP_FILE="$OPTARG" ;;
    d) TARGET_DB="$OPTARG" ;;
    h)
      echo "Usage: $0 -f backup_file.sql.gz -d target_database"
      exit 0
      ;;
    *) echo "Invalid option" >&2; exit 1 ;;
  esac
done

log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"; }
die() { log "ERROR: $*"; exit 1; }

[[ -z "$BACKUP_FILE" ]] && die "Backup file required (-f)"
[[ -z "$TARGET_DB" ]]   && die "Target database required (-d)"
[[ -f "$BACKUP_FILE" ]] || die "File not found: $BACKUP_FILE"

log "Validating backup file integrity..."
gzip -t "$BACKUP_FILE" || die "Backup file is corrupt"
log "✓ Integrity check passed"

# Drop and recreate target DB
log "Recreating database: $TARGET_DB"
psql -h "$PG_HOST" -p "$PG_PORT" -U "$PG_USER" -c \
  "DROP DATABASE IF EXISTS \"$TARGET_DB\";" postgres
psql -h "$PG_HOST" -p "$PG_PORT" -U "$PG_USER" -c \
  "CREATE DATABASE \"$TARGET_DB\";" postgres

log "Restoring $BACKUP_FILE → $TARGET_DB"
gunzip -c "$BACKUP_FILE" | psql \
  -h "$PG_HOST" \
  -p "$PG_PORT" \
  -U "$PG_USER" \
  -d "$TARGET_DB" \
  -v ON_ERROR_STOP=1

log "✓ Restore complete: $TARGET_DB"

# Quick validation — count tables
TABLE_COUNT=$(psql -h "$PG_HOST" -p "$PG_PORT" -U "$PG_USER" -d "$TARGET_DB" -t -c \
  "SELECT count(*) FROM information_schema.tables WHERE table_schema = 'public';")
log "✓ Tables in restored DB: $(echo "$TABLE_COUNT" | xargs)"
