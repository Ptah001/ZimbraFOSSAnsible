#!/usr/bin/env bash
# Usage:
#   ./deploy.sh install domain.com [password]   -- установить Zimbra
#   ./deploy.sh ssl    domain.com               -- Let's Encrypt SSL после установки
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
MODE="${1:-}"
DOMAIN="${2:-}"
PASSWORD="${3:-}"

usage() {
    cat <<EOF
Использование:
  $0 install <domain.com> [password]   Установить Zimbra 10.1.6
  $0 ssl     <domain.com>              Установить Let's Encrypt SSL

Примеры:
  $0 install playservers.net
  $0 install playservers.net MyStr0ngP@ss
  $0 ssl     playservers.net

Перед запуском отредактируй inventory.ini (укажи IP целевого сервера)
и group_vars/all.yml (timezone и прочее).
EOF
    exit 1
}

check_ansible() {
    if ! command -v ansible-playbook &>/dev/null; then
        echo "ERROR: ansible-playbook не найден."
        echo "Установи: pip3 install ansible  или  apt install ansible"
        exit 1
    fi
    # Устанавливаем нужные коллекции если ещё не установлены
    if ! ansible-galaxy collection list community.general &>/dev/null 2>&1; then
        echo "Устанавливаю Ansible коллекции..."
        ansible-galaxy collection install -r "$SCRIPT_DIR/requirements.yml" -q
    fi
}

case "$MODE" in
    install)
        [[ -z "$DOMAIN" ]] && usage
        check_ansible

        if [[ -z "$PASSWORD" ]]; then
            PASSWORD=$(openssl rand -base64 12 | tr -d '=/+' | head -c 16)
            echo "---"
            echo "Сгенерирован пароль: $PASSWORD"
            echo "Сохрани его! Он больше не будет показан."
            echo "---"
        fi

        TMPVARS=$(mktemp /tmp/zimbra_vars_XXXXXX.yml)
        trap 'rm -f "$TMPVARS"' EXIT
        cat >"$TMPVARS" <<VARS
zimbra_domain: "${DOMAIN}"
zimbra_admin_password: "${PASSWORD}"
VARS
        ansible-playbook \
            -i "$SCRIPT_DIR/inventory.ini" \
            "$SCRIPT_DIR/site.yml" \
            --extra-vars "@$TMPVARS"
        ;;

    ssl)
        [[ -z "$DOMAIN" ]] && usage
        check_ansible

        TMPVARS=$(mktemp /tmp/zimbra_vars_XXXXXX.yml)
        trap 'rm -f "$TMPVARS"' EXIT
        cat >"$TMPVARS" <<VARS
zimbra_domain: "${DOMAIN}"
VARS
        ansible-playbook \
            -i "$SCRIPT_DIR/inventory.ini" \
            "$SCRIPT_DIR/ssl.yml" \
            --extra-vars "@$TMPVARS"
        ;;

    *)
        usage
        ;;
esac
