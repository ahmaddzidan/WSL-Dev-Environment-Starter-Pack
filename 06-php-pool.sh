#!/usr/bin/env bash
set -Eeuo pipefail

APP_USER="${1:-$USER}"
APP_GROUP="${2:-$USER}"

create_pool() {

PHP_VERSION="$1"

CONF_FILE="/etc/php/${PHP_VERSION}/fpm/pool.d/${APP_USER}.conf"

if [ -f "$CONF_FILE" ]; then
    echo "Pool PHP ${PHP_VERSION} already exists"
    return
fi

echo "Creating PHP ${PHP_VERSION} pool..."

sudo tee "$CONF_FILE" >/dev/null <<EOF
[${APP_USER}]

user = ${APP_USER}
group = ${APP_GROUP}

listen = /run/php/php${PHP_VERSION}-fpm-${APP_USER}.sock

listen.owner = www-data
listen.group = www-data

pm = dynamic

pm.max_children = 20
pm.start_servers = 2
pm.min_spare_servers = 1
pm.max_spare_servers = 5

catch_workers_output = yes

php_admin_value[error_log] = /var/log/php${PHP_VERSION}-fpm-${APP_USER}.log
php_admin_flag[log_errors] = on
EOF

sudo systemctl restart php${PHP_VERSION}-fpm

}

create_pool "8.3"
create_pool "8.4"

echo ""
echo "Created sockets:"
echo ""

ls -lah /run/php/*${APP_USER}.sock
