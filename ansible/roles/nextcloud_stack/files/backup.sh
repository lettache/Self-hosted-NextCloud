#!/bin/bash
set -euo pipefail

# === Конфигурация ===
BACKUP_LOCAL_DIR="/tmp/nextcloud-backup-$$"
BACKUP_REMOTE="s3://bucket-nc-backups"
COMPOSE_FILE="/srv/nextcloud/compose.yml"
DATE=$(date +%Y-%m-%d_%H-%M-%S)
RETENTION_COUNT=7
BACKUP_PASSPHRASE_FILE="/root/.backup-passphrase"

# === Функции ===
log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"; }
cleanup() { 
    log "==> Очистка временных файлов..."
    rm -rf "$BACKUP_LOCAL_DIR" "/tmp/nc-backup-${DATE}.tar.gz"
}
trap cleanup EXIT

# === Проверки ===
if [ ! -f "$BACKUP_PASSPHRASE_FILE" ]; then
    log "ERROR: Файл с паролем шифрования не найден: $BACKUP_PASSPHRASE_FILE"
    exit 1
fi

if ! command -v gpg &> /dev/null; then
    log "ERROR: gpg не установлен. Установите: apt install gnupg"
    exit 1
fi

# === Подготовка ===
log "==> Начало резервного копирования Nextcloud ($DATE)"
mkdir -p "$BACKUP_LOCAL_DIR"

# === 1. Дамп базы данных ===
log "==> Создание дампа PostgreSQL..."
docker compose -f "$COMPOSE_FILE" exec -T db pg_dump -U nextcloud nextcloud > "$BACKUP_LOCAL_DIR/nc-db.sql"

# === 2. Копирование конфигов ===
log "==> Копирование конфигурационных файлов..."
cp /srv/nextcloud/.env "$BACKUP_LOCAL_DIR/"
cp "$COMPOSE_FILE" "$BACKUP_LOCAL_DIR/"
docker compose -f "$COMPOSE_FILE" exec -T app cat /var/www/html/config/config.php > "$BACKUP_LOCAL_DIR/config.php"

# === 3. Создание архива (ИСПРАВЛЕНО: создаем в /tmp, чтобы tar не архивировал сам себя) ===
log "==> Создание tar-архива..."
ARCHIVE_NAME="nc-backup-${DATE}.tar.gz"
tar -czf "/tmp/$ARCHIVE_NAME" -C "$BACKUP_LOCAL_DIR" .

# === 4. Шифрование архива (AES256) ===
log "==> Шифрование архива (AES256)..."
ENCRYPTED_NAME="${ARCHIVE_NAME}.gpg"
gpg --batch --yes --symmetric --cipher-algo AES256 \
    --passphrase-file "$BACKUP_PASSPHRASE_FILE" \
    --output "$BACKUP_LOCAL_DIR/$ENCRYPTED_NAME" \
    "/tmp/$ARCHIVE_NAME"

# Удаляем нешифрованный архив в целях безопасности
rm -f "/tmp/$ARCHIVE_NAME"

# === 5. Загрузка в S3 ===
log "==> Загрузка в S3: $BACKUP_REMOTE/$ENCRYPTED_NAME"
aws s3 cp "$BACKUP_LOCAL_DIR/$ENCRYPTED_NAME" "$BACKUP_REMOTE/$ENCRYPTED_NAME"

# === 6. Ротация старых бэкапов в S3 ===
log "==> Ротация бэкапов в S3 (сохраняем последние $RETENTION_COUNT)..."
aws s3 ls "$BACKUP_REMOTE/" | awk '{print $4}' | grep "^nc-backup-.*\.gpg$" | sort | head -n -$RETENTION_COUNT | while read -r old_backup; do
    if [ -n "$old_backup" ]; then
        log "    Удаление устаревшего бэкапа: $old_backup"
        aws s3 rm "$BACKUP_REMOTE/$old_backup"
    fi
done

# === 7. Финальная проверка ===
log "==> Последние бэкапы в S3:"
aws s3 ls "$BACKUP_REMOTE/" | grep "nc-backup" | tail -n 5

log "==> ✅ Резервное копирование успешно завершено!"
EOF

sudo chmod +x /usr/local/bin/nc-backup.sh