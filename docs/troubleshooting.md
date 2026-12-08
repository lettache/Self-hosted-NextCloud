# Troubleshooting

## 1. S3: InvalidStorageClass при загрузке файла

**Симптом:** `Error executing "PutObject": InvalidStorageClass`

**Причина:** Nextcloud шлёт явный `X-Amz-Storage-Class: STANDARD`, а бакет создан с другим классом

**Тест:** `aws s3api put-object --storage-class STANDARD` — повторил ошибку

**Фикс:** в маунте Nextcloud выставить Storage Class = STANDARD

## 2. S3: HeadBucket 404 при указании имени бакета

**Симптом:** с UUID бакета работает, с именем `bucket-...` — 404 на `https://<имя>.s3.cloud.ru/`

**Причина:** virtual-hosted адресация требует доменного имени бакета, назначенного в ЛК

**Фикс:** включить `use_path_style=true` → запросы идут `https://s3.cloud.ru/<bucket>`

## 3. Ubuntu 26.04: apt-key удалён

**Симптом:** `Failed to find required executable "apt-key"`

**Причина:** в Ubuntu 26.04 apt-key физически удалён

**Фикс:** `get_url` для GPG-ключа + `deb822_repository`

## 4. Ansible: sudo interactive authentication required

**Причина:** become: true без пароля; passwordless sudo не настроен

**Фикс:** `/etc/sudoers.d/vlk` с NOPASSWD

## 5. Ansible Vault: Exec format error / Invalid vault password

**Причина 1:** `vault-pass.txt` имел бит +x → Ansible принял за скрипт

**Фикс:** `chmod -x`

## 6. 500 после restore: password authentication failed for "oc_admin"

**Причина:** config.php из бэкапа содержит dbuser от первой установки, а новая БД создана с POSTGRES_USER из .env

**Фикс:** sed-синхронизация dbuser/dbpassword в restore.sh

## 7. 503 после restore: Your data directory is invalid

**Причина:** удалён том - нет маркера `.ncdata` в data directory

**Фикс:** создать `.ncdata` с содержимым `# Nextcloud data directory`, chown www-data в restore.sh

## 8. 502 Bad Gateway и 404 при настройке Nginx + PHP-FPM в Docker

**Симптом:** Nginx отдаёт 502, в логах `recv() failed (104: Connection reset by peer) while reading response header from upstream`. После смены `proxy_pass` на `fastcgi_pass` появляется 404 от самого Nginx.

**Причина:** 

1. PHP-FPM понимает только протокол FastCGI, а не HTTP. Директива `proxy_pass http://app:9000` отправляет HTTP-запрос, который PHP-FPM не может обработать и сбрасывает соединение.
2. После исправления на `fastcgi_pass` возникала 404, так как отсутствовала явная директива `root` на уровне `server` и правильное правило `try_files` для маршрутизации запросов к `/index.php`.

**Фикс:**

- Использование `fastcgi_pass app:9000;`
- Явное указание `root /var/www/html;` в блоке `server`.
- Использование маршрутизации Nextcloud: `try_files $uri $uri/ /index.php$request_uri;` и корректных `fastcgi_param` (`SCRIPT_FILENAME`, `PATH_INFO`).

## 9. AWS CLI: SSL certificate verify failed на S3-совместимых хранилищах

**Симптом:** `SSL validation failed ... certificate verify failed: self-signed certificate in certificate chain`
**Причина:** Отсутствие/устаревание корневых сертификатов CA в системе или рассинхронизация времени (NTP).
**Фикс:** `export AWS_CA_BUNDLE=/etc/ssl/certs/ca-certificates.crt`

## 10. Nginx restart loop после добавления include для нового vhost

**Симптом:** `nextcloud-web ... Restarting (1)`, все сайты недоступны.
**Причина:** в `nginx.conf` указан `include /srv/nextcloud/web/nginx-uptime.conf;` —
это путь на ХОСТЕ. В контейнер смонтирован только `nginx.conf`, остальными
файлами он не видит → `open() failed (2: No such file or directory)` → emerg → exit 1.
**Фикс:** монтировать дополнительный конфиг как volume
`./web/nginx-uptime.conf:/etc/nginx/conf.d/uptime.conf:ro` и включить
`include /etc/nginx/conf.d/uptime.conf;`.
**Смежная грабля:** `proxy_pass http://127.0.0.1:3001` изнутри контейнера
обращается к loopback самого контейнера, а не хоста. Решение — общая
docker-сеть и обращение по имени сервиса (`http://uptime-kuma:3001`).
**Урок:** любой путь в конфиге контейнеризованного сервиса — это путь
ВНУТРИ контейнера. Проверяй `docker compose exec <svc> ls <path>` перед деплоем.