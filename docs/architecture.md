# Архитектура

## 5 контейнеров

Каждый компонент масштабируется, обновляется и изолируется независимо.

| Сервис | Образ | Роль |
|---|---|---|
| db | postgres:16-alpine | Пользователи, настройки, индекс файлов |
| redis | redis:7-alpine | Блокировки, PHP-сессии, кэш |
| app | nextcloud:35-fpm-alpine | PHP-код Nextcloud + PHP-FPM |
| web | nginx:alpine-slim | Reverse proxy, статика, security headers |
| cron | nextcloud:35-fpm-alpine | Фоновые задачи (entrypoint: /cron.sh) |

## Сеть

Compose создаёт внутреннюю DNS-сеть: имя сервиса = хост.
В конфиге Nextcloud адрес БД — `db`, redis — `redis`, PHP-FPM — `app:9000`.
Наружу только порт 8080 (staging) / 80+443 (prod).

## Хранение

Два класса данных разделены:
- **Метаданные** (кто, что, когда, права) — PostgreSQL, именованный том `db`
- **Файлы** — S3 Cloud.ru через external storage (mount `/s3-media`)
- **Код + конфиг** — том `nextcloud` (`/var/www/html`)

## Ключевые решения по S3 Cloud.ru

- `storageClass=STANDARD` — бакет по умолчанию STANDARD
- `use_path_style=true` — бакеты адресуются как `s3.cloud.ru/<bucket>`;


## Идемпотентность Ansible

- `changed_when` на command-задачах (docker compose up, occ)
- `notify` → handler (перезапуск docker только при смене daemon.json)