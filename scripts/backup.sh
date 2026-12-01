#!/bin/bash
set -e

BACKUP_DIR="/srv/nextcloud/backups"
DATE=$(date +%Y-%m-%d_%H-%M-%S)
COMPOSE_FILE="/srv/nextcloud/compose.yml"

echo "==> Начало резервного копирования Nextcloud ($DATE)"

mkdir -p "$BACKUP_DIR"

# 1. Создание бэкапа базы данных
echo "==> Создание бэкапа базы данных"
docker compose -f "$COMPOSE_FILE" exec -T db pg_dump -U nextcloud nextcloud > "$BACKUP_DIR/nc-db-$DATE.sql"

# 2. Бэкап конфигов
echo "==> Копирование конфигурационных файлов"
cp /srv/nextcloud/.env "$BACKUP_DIR/nc-env-$DATE.bak"
cp "$COMPOSE_FILE" "$BACKUP_DIR/nc-compose-$DATE.bak"

# 3. Бэкап config.php
echo "==> Сохранение config.php"
docker compose -f "$COMPOSE_FILE" exec -T app cat /var/www/html/config/config.php > "$BACKUP_DIR/nc-config-$DATE.php"

# 4. Очистка старых бэкапов
echo "==> Очистка устаревших бэкапов"
ls -t "$BACKUP_DIR"/nc-db-*.sql 2>/dev/null | tail -n +6 | xargs -r rm
ls -t "$BACKUP_DIR"/nc-env-*.bak 2>/dev/null | tail -n +6 | xargs -r rm
ls -t "$BACKUP_DIR"/nc-compose-*.bak 2>/dev/null | tail -n +6 | xargs -r rm
ls -t "$BACKUP_DIR"/nc-config-*.php 2>/dev/null | tail -n +6 | xargs -r rm

echo "==> Резервное копирование успешно завершено"
ls -lh "$BACKUP_DIR"