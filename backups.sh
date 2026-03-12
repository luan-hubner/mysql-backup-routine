#!/bin/bash

# config
MYCNF="/home/your_user/.my.cnf"
BACKUP_ROOT="/home/your_user/backups"
LOG_FILE="$BACKUP_ROOT/backup.log"

# databases to backup
DATABASES=(
  "test_database"
)

DATE_FOLDER=$(date +"%d%m%Y")
TIME_STAMP=$(date +"%d%m%Y_%H%M")
BACKUP_DIR="$BACKUP_ROOT/${DATE_FOLDER}"

mkdir -p "$BACKUP_DIR"

log() {
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

# backup pipeline
log "🚀 starting backups"

SUCCESS=0
FAIL=0

for DB in "${DATABASES[@]}"; do
  OUTPUT_FILE="$BACKUP_DIR/${DB}_${TIME_STAMP}.sql"

  log "📦 creating backup: $DB → $OUTPUT_FILE"

  mysqldump \
    --defaults-file="$MYCNF" \
    --defaults-group-suffix=_local \
    --single-transaction \
    --routines \
    --triggers \
    "$DB" > "$OUTPUT_FILE" 2>> "$LOG_FILE"

  if [ $? -eq 0 ]; then
    # compress
    gzip "$OUTPUT_FILE"
    log "✅ $DB completed successfully → ${OUTPUT_FILE}.gz"
    ((SUCCESS++))
  else
    log "❌ ERROR backing up $DB"
    rm -f "$OUTPUT_FILE"
    ((FAIL++))
  fi
done

log "backups finalized | ✅ success: $SUCCESS | ⚠️ failures: $FAIL"

# cleanup (keep last 30 days) 
find "$BACKUP_ROOT" -mindepth 1 -maxdepth 1 -type d -mtime +30 -exec rm -rf {} \;
log "🗑 folders older than 30 days removed"

log "🏁 all done"
exit 0