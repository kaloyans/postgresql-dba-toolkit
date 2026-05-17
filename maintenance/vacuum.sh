#!/usr/bin/env bash
# vacuum.sh — Manual VACUUM / VACUUM ANALYZE on bloated tables
#
# Use when autovacuum isn't keeping up (high dead tuple count).
# Identifies and vacuums the top N most bloated tables.
#
# Usage:
#   ./vacuum.sh -d mydb              # vacuum top 10 bloated tables
#   ./vacuum.sh -d mydb -n 5        # vacuum top 5
#   ./vacuum.sh -d mydb -t users    # vacuum specific table
#   ./vacuum.sh -d mydb --full      # VACUUM FULL (locks table — use carefully)

set -euo pipefail

PG_HOST="${PGHOST:-localhost}"
PG_PORT="${PGPORT:-5432}"
PG_USER="${PGUSER:-postgres}"
TARGET_DB=""
TARGET_TABLE=""
TOP_N=10
FULL_VACUUM=false

while getopts "d:t:n:-:" opt; do
  case $opt in
    d) TARGET_DB="$OPTARG" ;;
    t) TARGET_TABLE="$OPTARG" ;;
    n) TOP_N="$OPTARG" ;;
    -)
      case "$OPTARG" in
        full) FULL_VACUUM=true ;;
      esac
      ;;
  esac
done

log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"; }
die() { log "ERROR: $*"; exit 1; }

[[ -z "$TARGET_DB" ]] && die "Database required (-d)"

if [[ -n "$TARGET_TABLE" ]]; then
  log "Vacuuming table: $TARGET_TABLE in $TARGET_DB"
  CMD="VACUUM (ANALYZE, VERBOSE) $TARGET_TABLE;"
  $FULL_VACUUM && CMD="VACUUM (FULL, ANALYZE, VERBOSE) $TARGET_TABLE;"
  psql -h "$PG_HOST" -p "$PG_PORT" -U "$PG_USER" -d "$TARGET_DB" -c "$CMD"
else
  log "Finding top $TOP_N bloated tables in $TARGET_DB..."
  TABLES=$(psql -h "$PG_HOST" -p "$PG_PORT" -U "$PG_USER" -d "$TARGET_DB" -t -c "
    SELECT schemaname||'.'||relname
    FROM pg_stat_user_tables
    WHERE n_dead_tup > 1000
    ORDER BY n_dead_tup DESC
    LIMIT $TOP_N;
  ")

  while IFS= read -r table; do
    table=$(echo "$table" | xargs)
    [[ -z "$table" ]] && continue
    log "Vacuuming: $table"
    CMD="VACUUM (ANALYZE, VERBOSE) $table;"
    $FULL_VACUUM && CMD="VACUUM (FULL, ANALYZE, VERBOSE) $table;"
    psql -h "$PG_HOST" -p "$PG_PORT" -U "$PG_USER" -d "$TARGET_DB" -c "$CMD" 2>&1 \
      | grep -E "(INFO|ERROR|dead)" || true
    log "✓ Done: $table"
  done <<< "$TABLES"
fi

log "Vacuum complete."
