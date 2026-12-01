# Self-hosted Nextcloud на Docker + Ansible IaC

Личный production-ориентированный проект: полностью автоматизированное
развёртывание Nextcloud с внешним S3-хранилищем Cloud.ru,
IaC (Ansible) и отработанное аварийное восстановление.
Уход от SaaS решения на платформе Яндекс Диск.

## Цели проекта

- Full-stack self-hosted решение (Nextcloud + PostgreSQL + Redis + Nginx + cron)
- Инфраструктура как код: развёртывание одной командой с нуля
- Идемпотентность: повторный запуск не ломает систему
- Аварийное восстановление: отработанное восстановление с RTO ~ 7 минут
- Секреты только в Ansible Vault
- Двухконтурная архитектура: staging (локальная ВМ) → production (VPS)

## Архитектура

Control Node (WSL2)
  * ansible-playbook
  * nc-stage - (Ubuntu 26.04, Docker Compose, HTTP :8080, S3 bucket-stage)
  * nc-prod - (VPS Ubuntu 24.04, HTTPS, S3 bucket-prod)


Стек Nextcloud (5 контейнеров):
- `web` — nginx
- `app` — PHP-FPM + код Nextcloud
- `db` — PostgreSQL 16 (пользователи, настройки, индекс файлов)
- `redis` — кэш блокировок и PHP-сессий
- `cron` — фоновые задачи
- Файлы пользователей → S3 Cloud.ru

## Быстрый старт

Предусловия: чистая Ubuntu 24.04/26.04, SSH-ключ с control node,
passwordless sudo для ansible-пользователя.

```bash
# 1. Настройка секретов
cp docker/.env.example docker/.env
ansible-vault edit ansible/vault/secrets.yml

# 2. Старт
ansible-playbook ansible/playbooks/site.yml

# 3. Проверка
curl -I http://192.168.118.49:8080
```

## Развертывание и восстановление

| Операция | Команда |
|-------------|-------------|
| Развернуть/обновить стек    | `ansible-playbook ansible/playbooks/site.yml`  |
| Бэкап (БД + конфиги + config.php)    | `sudo /usr/local/bin/nc-backup.sh`    |
| Восстановление из последнего бэкапа   | `sudo /usr/local/bin/nc-restore.sh`  |

## Документация

* [Архитектура](docs/architecture.md)
* [Deployment](docs/deployment.md)
* [Backup & Restore](docs/backup-restore.md)
* [Troubleshooting](docs/troubleshooting.md)

## Безопасность

+ Пароли и ключи — только в Ansible Vault (ansible/vault/secrets.yml)
+ .env на хосте с правами 0600, владелец — ansible-пользователь
+ vault-pass.txt и .env исключены из git

## Стек технологий

Ansible · Docker Compose · Nextcloud 35 · PostgreSQL 16 · Redis 7 · Nginx ·
S3 (Cloud.ru) · AWS CLI · Ubuntu 24.04/26.04 · Let's Encrypt (prod)