# Deployment

## Предусловия control node (WSL2)

```bash
# Ansible через pipx (изолированный venv, не засоряет систему)
pipx install ansible-core

# Пароль vault
echo -n '<vault-password>' > ansible/vault-pass.txt
chmod 600 ansible/vault-pass.txt

# Заполнить vault
ansible-vault create ansible/vault/secrets.yml

postgres_password: 
nextcloud_admin_password:
s3_access_key:
s3_secret_key:
```

## Предусловия managed node (ВМ)

```bash
# Пользователь + группа sudo
adduser vlk && usermod -aG sudo vlk

# Passwordless sudo
visudo -f /etc/sudoers.d/vlk

vlk ALL=(ALL) NOPASSWD: ALL

# Часовой пояс
timedatectl set-timezone Europe/Moscow

# SSH-ключ с control node
ssh-copy-id vlk@<IP>
```

## Развертование и проверка результата

```bash
ansible-playbook -i ansible/inventory/hosts-prod.yaml ansible/playbooks/site-prod.yml

ssh vlk@<IP> "docker compose -f /srv/nextcloud/compose.yaml ps"
curl -I http://<IP>:8080
```

## Идемпотентность

```bash
ansible-playbook -i ansible/inventory/hosts-prod.yaml ansible/playbooks/site-prod.yml
# PLAY RECAP: changed=0 failed=0
```

## Структура переменных

* ansible/inventory/host_vars/nc-prod.yml — не секреты (nc_dir, nc_port, s3_bucket, s3_region, trusted_domains)

* ansible/vault/secrets.yml — пароли и ключи (шифровано)