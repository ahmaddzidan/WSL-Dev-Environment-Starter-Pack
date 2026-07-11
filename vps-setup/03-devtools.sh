#!/usr/bin/env bash
# ==========================================================================
# 03-devtools.sh - Docker CE, Node.js, PHP (multi-version), Composer
# ==========================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=config.sh
source "$SCRIPT_DIR/config.sh"
require_root

log_info "=== [03-DEVTOOLS] Docker, Node.js, PHP, Composer ==="

export DEBIAN_FRONTEND=noninteractive
install -m 0755 -d /etc/apt/keyrings

# A. Official Docker CE Engine
log_info "-> Menambahkan repositori Docker Engine & Compose..."
curl -fsSL https://download.docker.com/linux/debian/gpg | gpg --dearmor --yes -o /etc/apt/keyrings/docker.gpg
chmod a+r /etc/apt/keyrings/docker.gpg
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/debian $(. /etc/os-release && echo "$VERSION_CODENAME") stable" \
    | tee /etc/apt/sources.list.d/docker.list > /dev/null

# B. Node.js (Nodesource Resmi)
log_info "-> Menambahkan repositori Node.js v${NODE_VERSION}..."
curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key | gpg --dearmor --yes -o /etc/apt/keyrings/nodesource.gpg
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/nodesource.gpg] https://deb.nodesource.com/node_${NODE_VERSION}.x nodistro main" \
    | tee /etc/apt/sources.list.d/nodesource.list > /dev/null

# C. PHP (Ondřej Surý - Khusus Debian 12)
log_info "-> Menambahkan repositori PHP (Sury)..."
curl -sSLo /usr/share/keyrings/deb.sury.org-php.gpg https://packages.sury.org/php/apt.gpg
echo "deb [signed-by=/usr/share/keyrings/deb.sury.org-php.gpg] https://packages.sury.org/php/ $(lsb_release -sc) main" \
    | tee /etc/apt/sources.list.d/php.list > /dev/null

# Eksekusi Instalasi
apt-get update -y

# Docker Engine + Compose plugin + Node.js
log_info "-> Memasang Docker Engine, Compose plugin & Node.js..."
apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin nodejs

# PHP multi-version beserta extension umum untuk Laravel 13 / CI3 + MySQL + Redis
# Catatan: php7.4-common tidak include paket 'common' yang sama di Sury, lewati jika gagal
PHP_EXTENSIONS=(cli fpm common curl mbstring xml zip bcmath intl mysql sqlite3 gd opcache redis)
for PHP_VER in "${PHP_VERSIONS[@]}"; do
    log_info "-> Memasang PHP ${PHP_VER} beserta extension..."
    PHP_PKGS=("php${PHP_VER}")
    for EXT in "${PHP_EXTENSIONS[@]}"; do
        PHP_PKGS+=("php${PHP_VER}-${EXT}")
    done
    apt-get install -y "${PHP_PKGS[@]}"
done

# Masukkan user ke grup docker agar bisa eksekusi command tanpa sudo
usermod -aG docker "$USERNAME"

# D. Composer (dengan verifikasi signature installer)
log_info "-> Memasang Composer Global..."
if ! command -v composer >/dev/null 2>&1; then
    EXPECTED_SIG="$(curl -fsSL https://composer.github.io/installer.sig)"
    curl -fsSL https://getcomposer.org/installer -o /tmp/composer-setup.php
    ACTUAL_SIG="$(php -r "echo hash_file('sha384', '/tmp/composer-setup.php');")"
    if [ "$EXPECTED_SIG" != "$ACTUAL_SIG" ]; then
        log_error "Verifikasi installer Composer GAGAL. Kemungkinan supply-chain attack atau koneksi bermasalah."
        rm -f /tmp/composer-setup.php
        exit 1
    else
        php /tmp/composer-setup.php --install-dir=/usr/local/bin --filename=composer
        rm -f /tmp/composer-setup.php
        log_success "Composer terpasang & terverifikasi."
    fi
else
    log_warn "Composer sudah terpasang, melewati langkah ini."
fi

log_success "[03-DEVTOOLS] Selesai."
