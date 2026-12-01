# Troubleshooting: решённые кейсы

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