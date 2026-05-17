#!/usr/bin/env bash
# pg_backup.sh — Automated PostgreSQL backup with retention management
#
# Features:
#   - Full database dump per DB (pg_dump) or cluster (pg_basebackup)
#   - gzip compression
#   - Configurable retention (default: 7 days)
#   - Pre/post backup validation
#   - Logging with timestamps
#
# Usage:
#   ./pg_backup.sh                    # backup all databases
#   ./pg_backup.sh -d mydb            # backup specific database
#   ./pg_backup.sh -d mydb -r 14      # backup with 14-day retention
#
# Cron example (daily at 02:00):
#   0 2 * * * /opt/scripts/pg_backup.sh >> /var/log/pg_backup.log 2>&1

set -euo pipefail

# ── Configuration ────────────────────────────────────────────────────────────
BACKUP_DIR="${BACKUP_DIR:-/var/backups/postgresql}"
RETENTION_DAYS="${RETENTION_DAYS:-7}"
PG_HOST="${PGHOST:-localhost}"
PG_PORT="${PGPORT:-5432}"
PG_USER="${PGUSER:-postgres}"
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
LOG_FILE="${BACKUP_DIR}/backup_${TIMESTAMP}.log"
TARGET_DB=""

# ── Parse arguments ───────────────────────────────────────────────────────────
while getopts "d:r:h" opt; do
  case $opt in
    d) TARGET_DB="$OPTARG" ;;
    r) RETENTION_DAYS="$OPTARG" ;;
    h)
      echo "Usage: $0 [-d database] [-r retention_days]"
      exit 0
      ;;
    *) echo "Invalid option: -$OPTARG" >&2; exit 1 ;;
  esac
done

# ── Helpers ───────────────────────────────────────────────────────────────────
log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$LOG_FILE"; }
die() { log "ERROR: $*"; exit 1; }

check_dependencies() {
  for cmd in pg_dump psql gzip; do
    command -v "$cmd" &>/dev/null || die "$cmd not found in PATH"
  done
}

check_connection() {
  log "Testing PostgreSQL connection..."
  psql -h "$PG_HOST" -p "$PG_PORT" -U "$PG_USER" -c "SELECT version();" -t &>/dev/null \
    || die "Cannot connect to PostgreSQL at $PG_HOST:$PG_PORT"
  log "Connection OK"
}

get_databases() {
  psql -h "$PG_HOST" -p "$PG_PORT" -U "$PG_USER" -t -c \
    "SELECT datname FROM pg_database
     WHERE datistemplate = false
       AND datname NOT IN ('postgres')
     ORDER BY datname;"
}

backup_database() {
  local db="$1"
  local backup_file="${BACKUP_DIR}/${db}_${TIMESTAMP}.sql.gz"

  log "Backing up database: $db → $backup_file"

  pg_dump \
    -h "$PG_HOST" \
    -p "$PG_PORT" \
    -U "$PG_USER" \
    --format=plain \
    --no-owner \
    --no-privileges \
    --verbose \
    "$db" 2>>"$LOG_FILE" \
    | gzip -9 > "$backup_file"

  local size
  size=$(du -sh "$backup_file" | cut -f1)
  log "✓ $db — backup complete ($size)"

  # Validate: check gzip integrity
  gzip -t "$backup_file" || die "Backup file $backup_file is corrupt!"
  log "✓ $db — integrity check passed"
}

cleanup_old_backups() {
  log "Removing backups older than ${RETENTION_DAYS} days..."
  local count
  count=$(find "$BACKUP_DIR" -name "*.sql.gz" -mtime +"$RETENTION_DAYS" | wc -l)
  find "$BACKUP_DIR" -name "*.sql.gz" -mtime +"$RETENTION_DAYS" -delete
  log "Removed $count old backup file(s)"
}

# ── Main ──────────────────────────────────────────────────────────────────────
main() {
  mkdir -p "$BACKUP_DIR"
  log "═══════════════════════════════════════════"
  log "PostgreSQL Backup Started"
  log "Host: $PG_HOST:$PG_PORT | User: $PG_USER"
  log "Backup dir: $BACKUP_DIR | Retention: ${RETENTION_DAYS}d"
  log "═══════════════════════════════════════════"

  check_dependencies
  check_connection

  if [[ -n "$TARGET_DB" ]]; then
    backup_database "$TARGET_DB"
  else
    while IFS= read -r db; do
      db=$(echo "$db" | xargs)  # trim whitespace
      [[ -z "$db" ]] && continue
      backup_database "$db"
    done < <(get_databases)
  fi

  cleanup_old_backups

  log "═══════════════════════════════════════════"
  log "Backup complete. Log: $LOG_FILE"
  log "═══════════════════════════════════════════"
}

main "$@"
