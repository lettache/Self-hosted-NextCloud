#!/bin/bash
set -e

BACKUP_DIR="/srv/nextcloud/backups"
COMPOSE_FILE="/srv/nextcloud/compose.yml"

# Найти последний бэкап
LATEST_DB=$(ls -t "$BACKUP_DIR"/nc-db-*.sql 2>/dev/null | head -1)
LATEST_ENV=$(ls -t "$BACKUP_DIR"/nc-env-*.bak 2>/dev/null | head -1)
LATEST_CONFIG=$(ls -t "$BACKUP_DIR"/nc-config-*.php 2>/dev/null | head -1)

if [ -z "$LATEST_DB" ] || [ -z "$LATEST_ENV" ]; then
    echo "ERROR: Бэкапы не найдены в $BACKUP_DIR"
    exit 1
fi

echo "==> Восстановление из бэкапа: $LATEST_DB"

# 1. Полное удаление
cd /srv/nextcloud
docker compose -f "$COMPOSE_FILE" down -v

# 2. Возврат конфигов
cp "$LATEST_ENV" /srv/nextcloud/.env
cp "$LATEST_DB" /tmp/restore-db.sql

# 3. Запуск стека
echo "==> Запуск стека"
docker compose -f "$COMPOSE_FILE" up -d
echo "==> Ожидание инициализации"
sleep 40

# 4. Создание файла .ncdata в директории данных
echo "==> Создание файла .ncdata в директории данных"
docker compose -f "$COMPOSE_FILE" exec -T app sh -c "echo '# Nextcloud data directory' > /var/www/html/data/.ncdata"
docker compose -f "$COMPOSE_FILE" exec -T app chown www-data:www-data /var/www/html/data/.ncdata

# 5. Подмена config.php из бэкапа
if [ -n "$LATEST_CONFIG" ]; then
    echo "==> Восстановление config.php из бэкапа"
    docker compose -f "$COMPOSE_FILE" cp "$LATEST_CONFIG" app:/var/www/html/config/config.php
    docker compose -f "$COMPOSE_FILE" exec -T app chown www-data:www-data /var/www/html/config/config.php

    echo "==> Синхронизация учётных данных БД в config.php"
    
    # Извлекаем актуальные значения из .env
    DB_USER=$(grep '^POSTGRES_USER=' /srv/nextcloud/.env | cut -d= -f2 | tr -d '"' | tr -d "'")
    DB_PASS=$(grep '^POSTGRES_PASSWORD=' /srv/nextcloud/.env | cut -d= -f2 | tr -d '"' | tr -d "'")
    DB_NAME=$(grep '^POSTGRES_DB=' /srv/nextcloud/.env | cut -d= -f2 | tr -d '"' | tr -d "'")
    
    # Экранируем спецсимволы для sed
    DB_PASS_ESCAPED=$(printf '%s\n' "$DB_PASS" | sed 's/[&/\]/\\&/g')
    
    # Заменяем dbuser, dbpassword и dbname в config.php
    docker compose -f "$COMPOSE_FILE" exec -T app sh -c "
        sed -i \"s/'dbuser' => '[^']*'/'dbuser' => '$DB_USER'/g\" /var/www/html/config/config.php
        sed -i \"s/'dbpassword' => '[^']*'/'dbpassword' => '$DB_PASS_ESCAPED'/g\" /var/www/html/config/config.php
        sed -i \"s/'dbname' => '[^']*'/'dbname' => '$DB_NAME'/g\" /var/www/html/config/config.php
    "
    
    echo "==> config.php восстановлен и синхронизирован с .env"
else
    echo "==> WARNING: Бэкап config.php не найден"
fi

# 6. Восстановление базы данных, очистить пустую схему БД и залить дамп
echo "==> Восстановление базы данных"
docker compose -f "$COMPOSE_FILE" exec -T db psql -U nextcloud -d nextcloud -c "DROP SCHEMA public CASCADE; CREATE SCHEMA public;"
docker compose -f "$COMPOSE_FILE" exec -T db psql -U nextcloud -d nextcloud < /tmp/restore-db.sql

# 7. Очистка кэша Redis
echo "==> Очистка кэша Redis"
docker compose -f "$COMPOSE_FILE" exec redis redis-cli FLUSHALL

# 8. Перезапуск контейнера app для применения всех изменений
echo "==> Перезапуск контейнера app"
docker compose -f "$COMPOSE_FILE" restart app

echo "==> Восстановление завершено!"
rm -f /tmp/restore-db.sql