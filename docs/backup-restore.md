# Backup & Restore Runbook

## Что бэкапим и почему

| Объект | Инструмент | Зачем |
|---|---|---|
| PostgreSQL | `pg_dump` | Пользователи, настройки, индекс файлов, маунты S3 |
| `.env` | `cp` | Пароли для старта контейнеров |
| `compose.yml` | `cp` | Определение стека |
| `config.php` | `docker cp` из app | Настройки S3, instanceid, trusted_domains |

## Бэкап

```bash
sudo /usr/local/bin/nc-backup.sh
# Ротация: хранится 5 последних комплектов
```

## Тест восстановления из бэкапа


```bash
# Полное уничтожение контейнеров с volume
ssh vlk@<IP> 
sudo docker compose down -v

# Запуск скрипта restore
sudo /usr/local/bin/nc-restore.sh
```

Порядок внутри скрипта:

1. down -v — уничтожение контейнеров и томов
2. Восстановление .env, запуск стека (создаёт чистую БД)
3. sleep 40 — ожидание инициализации
4. mkdir -p /var/www/html/config + создание .ncdata
5. docker cp config.php из бэкапа
6. sed-синхронизация dbuser/dbpassword в config.php с текущим .env (иначе Nextcloud пытается попасть под user: oc_admin, а в БД — nextcloud)
7. DROP SCHEMA public CASCADE; CREATE SCHEMA public; + psql < dump.sql
8. redis-cli FLUSHALL
9. restart app

