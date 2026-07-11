#!/usr/bin/env bash
# ==========================================================================
# 04-php-pools.sh - Dedicated PHP-FPM pools (satu pool per PHP version)
#
# Model: SATU pool per PHP version per user (pola Laravel Forge/Ploi)
#   - Semua site dengan PHP version yang sama share satu pool → satu socket
#   - Socket: /run/php/php<ver>-fpm-<user>.sock
#   - Pool user = deploy user → nol masalah permission git pull / composer
#   - Nginx (www-data) masuk grup user → bisa serve static files
#
# Konsekuensi: open_basedir TIDAK diset di level pool (karena pool share antar site)
# Sebagai gantinya, akses dibatasi di level Nginx (deny application/, deny writable/, dll)
#
# Socket yang dibuat (satu per PHP version):
#   /run/php/php7.4-fpm-ahmad.sock
#   /run/php/php8.3-fpm-ahmad.sock
#   /run/php/php8.4-fpm-ahmad.sock
# ==========================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=config.sh
source "$SCRIPT_DIR/config.sh"
require_root

log_info "=== [04-PHP-POOLS] Dedicated FPM pools (user: ${USERNAME}) ==="

# Tambahkan Nginx (www-data) ke grup deploy user agar bisa serve static files
usermod -aG "$USERNAME" www-data
log_info "www-data ditambahkan ke grup '${USERNAME}'."

# Nonaktifkan pool 'www' default untuk SEMUA versi PHP yang terinstall
for PHP_VER in "${PHP_VERSIONS[@]}"; do
    WWW_CONF="/etc/php/${PHP_VER}/fpm/pool.d/www.conf"
    if [ -f "$WWW_CONF" ]; then
        mv "$WWW_CONF" "${WWW_CONF}.disabled"
        log_info "php${PHP_VER}: pool 'www' default dinonaktifkan."
    fi
done

# Buat satu pool per PHP version dengan socket unik per PHP version
# Semua site yang memakai PHP version yang sama akan share pool ini
for PHP_VER in "${PHP_VERSIONS[@]}"; do
    POOL_CONF="/etc/php/${PHP_VER}/fpm/pool.d/${USERNAME}.conf"
    SOCKET="/run/php/php${PHP_VER}-fpm-${USERNAME}.sock"

    if [ -f "$POOL_CONF" ]; then
        log_warn "Pool PHP ${PHP_VER} untuk '${USERNAME}' sudah ada, melewati."
        continue
    fi

    log_info "-> Membuat PHP ${PHP_VER} FPM pool (user: ${USERNAME}, socket: ${SOCKET})..."

    # Pre-create log files dengan ownership yang benar
    touch "/var/log/php${PHP_VER}-fpm-${USERNAME}.slow.log"
    touch "/var/log/php${PHP_VER}-fpm-${USERNAME}.error.log"
    chown "${USERNAME}:${USERNAME}" \
        "/var/log/php${PHP_VER}-fpm-${USERNAME}.slow.log" \
        "/var/log/php${PHP_VER}-fpm-${USERNAME}.error.log"

    cat <<EOT > "$POOL_CONF"
[${USERNAME}]
user  = ${USERNAME}
group = ${USERNAME}

; Satu socket per PHP version — share antar semua site yang pakai PHP version ini
listen = ${SOCKET}
listen.owner = www-data
listen.group = www-data
listen.mode  = 0660

; Process manager: dynamic (VPS 8 Core / 8 GB RAM)
pm                   = dynamic
pm.max_children      = 20
pm.start_servers     = 4
pm.min_spare_servers = 2
pm.max_spare_servers = 8
pm.max_requests      = 500

slowlog                 = /var/log/php${PHP_VER}-fpm-${USERNAME}.slow.log
request_slowlog_timeout = 5s

php_admin_value[expose_php]    = Off
php_admin_value[error_log]     = /var/log/php${PHP_VER}-fpm-${USERNAME}.error.log
php_flag[display_errors]       = off
EOT

    log_success "Pool PHP ${PHP_VER} (socket: ${SOCKET}) berhasil dibuat."
done

# Restart FPM untuk semua versi yang terinstall
for PHP_VER in "${PHP_VERSIONS[@]}"; do
    if systemctl is-enabled --quiet "php${PHP_VER}-fpm" 2>/dev/null; then
        systemctl restart "php${PHP_VER}-fpm"
        log_success "php${PHP_VER}-fpm direstart."
    else
        systemctl enable "php${PHP_VER}-fpm" 2>/dev/null || true
        systemctl start  "php${PHP_VER}-fpm" 2>/dev/null || true
        log_warn "php${PHP_VER}-fpm distart (sebelumnya tidak aktif)."
    fi
done

log_success "[04-PHP-POOLS] Selesai."
echo ""
log_info "Socket aktif (satu per PHP version):"
for PHP_VER in "${PHP_VERSIONS[@]}"; do
    log_info "  PHP ${PHP_VER} → /run/php/php${PHP_VER}-fpm-${USERNAME}.sock"
done
