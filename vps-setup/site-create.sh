#!/usr/bin/env bash
# ==========================================================================
# site-create.sh - Buat Virtual Host Nginx baru per site
#
# Dijalankan SETELAH setup.sh & 04-php-pools.sh selesai.
# Setiap pemanggilan mendaftarkan satu site baru secara interaktif.
#
# Contoh:
#   sudo ./site-create.sh
#   -> Masukkan: domain, folder project, PHP version, framework
#
# Akan membuat:
#   - Web root     : /var/www/<folder>/
#   - Nginx config : /etc/nginx/sites-available/<domain>.conf
#   - Symlink      : /etc/nginx/sites-enabled/<domain>.conf
#   - Dedicated FPM pool: /etc/php/<ver>/fpm/pool.d/<domain>.conf
#   - Socket       : /run/php/php<ver>-fpm-<user>.sock (shared per PHP ver)
# ==========================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=config.sh
source "$SCRIPT_DIR/config.sh"
require_root

echo "=================================================="
echo "        Nginx Site Creator - VPS Debian 12        "
echo "=================================================="
echo ""

# --------------------------------------------------------------------------
# 1. INPUT INTERAKTIF
# --------------------------------------------------------------------------
read -rp "Domain/server_name  (mis. property.co.id): " SITE_DOMAIN
SITE_DOMAIN="${SITE_DOMAIN:-localhost}"

read -rp "Nama folder project (mis. laravel-property): " SITE_FOLDER
SITE_FOLDER="${SITE_FOLDER:-${SITE_DOMAIN}}"

SITE_ROOT="/var/www/${SITE_FOLDER}"

ENABLE_SSL="n"
CERTBOT_EMAIL=""

echo ""
echo "Pilih versi PHP untuk site ini:"
select PHP_VER in "${PHP_VERSIONS[@]}"; do
    [[ -n "$PHP_VER" ]] && break
    echo "Pilihan tidak valid, coba lagi."
done

echo ""
echo "Pilih framework:"
select FRAMEWORK in "laravel" "codeigniter3" "codeigniter4" "generic"; do
    [[ -n "$FRAMEWORK" ]] && break
    echo "Pilihan tidak valid, coba lagi."
done

echo ""
read -rp "Aktifkan HTTPS otomatis (Certbot)? (y/N): " ENABLE_SSL
ENABLE_SSL="${ENABLE_SSL:-n}"

if [[ "${ENABLE_SSL,,}" == "y" ]]; then
    if [[ "$SITE_DOMAIN" == "localhost" || "$SITE_DOMAIN" == "_" ]]; then
        log_warn "Domain '${SITE_DOMAIN}' tidak valid untuk sertifikat publik. HTTPS otomatis dinonaktifkan."
        ENABLE_SSL="n"
    else
        read -rp "Email untuk Let's Encrypt (wajib): " CERTBOT_EMAIL
        if [[ -z "$CERTBOT_EMAIL" ]]; then
            log_warn "Email kosong, HTTPS otomatis dinonaktifkan."
            ENABLE_SSL="n"
        fi
    fi
fi

echo ""
echo "---"
echo "Domain     : ${SITE_DOMAIN}"
echo "Folder     : ${SITE_ROOT}"
echo "PHP        : ${PHP_VER}"
echo "Framework  : ${FRAMEWORK}"
echo "HTTPS Auto : ${ENABLE_SSL}"
echo "---"
read -rp "Lanjutkan? (y/N): " CONFIRM
[[ "${CONFIRM,,}" == "y" ]] || { echo "Dibatalkan."; exit 0; }

# --------------------------------------------------------------------------
# 2. WEB ROOT & PERMISSION
# --------------------------------------------------------------------------
if [ -d "${SITE_ROOT}" ]; then
    log_warn "Folder project ${SITE_ROOT} sudah ada."
    log_info "Melewati pembuatan folder dan pengaturan permission agar deploy existing tidak tertimpa."
else
    log_info "Membuat web root ${SITE_ROOT}..."
    mkdir -p "${SITE_ROOT}/public"

    # Placeholder index.php (hanya jika belum ada — tidak menimpa deploy yang sudah ada)
    if [ ! -f "${SITE_ROOT}/public/index.php" ]; then
        echo '<?php // placeholder - replace with git clone / deploy' > "${SITE_ROOT}/public/index.php"
    fi

    # Struktur writable sesuai framework
    case "$FRAMEWORK" in
        laravel)
            for WDIR in "storage/app/public" "storage/logs" \
                        "storage/framework/cache" "storage/framework/sessions" \
                        "storage/framework/views" "bootstrap/cache"; do
                mkdir -p "${SITE_ROOT}/${WDIR}"
            done
            WRITABLE_DIRS=("storage" "bootstrap/cache")
            ;;
        codeigniter3)
            for WDIR in "application/cache" "application/logs" "application/session" "public/uploads"; do
                mkdir -p "${SITE_ROOT}/${WDIR}"
            done
            WRITABLE_DIRS=("application/cache" "application/logs" "application/session" "public/uploads")
            ;;
        codeigniter4)
            for WDIR in "writable/cache" "writable/logs" "writable/session" "writable/uploads"; do
                mkdir -p "${SITE_ROOT}/${WDIR}"
            done
            WRITABLE_DIRS=("writable")
            ;;
        generic)
            mkdir -p "${SITE_ROOT}/public/uploads"
            WRITABLE_DIRS=("public/uploads")
            ;;
    esac

    # Base permission: owner = deploy user, group = deploy user
    chown -R "${USERNAME}:${USERNAME}" "${SITE_ROOT}"
    find "${SITE_ROOT}" -type d -exec chmod 750 {} \;
    find "${SITE_ROOT}" -type f -exec chmod 640 {} \;

    # Writable dirs: FPM berjalan sebagai $USERNAME (sudah bisa tulis via owner)
    # Nginx (www-data, sudah di grup $USERNAME) cukup baca — 770 sudah cukup
    for WDIR in "${WRITABLE_DIRS[@]}"; do
        [ -d "${SITE_ROOT}/${WDIR}" ] && chmod -R 770 "${SITE_ROOT}/${WDIR}"
    done

    log_success "Web root ${SITE_ROOT} siap."
fi

# --------------------------------------------------------------------------
# 3. RESOLUSI SOCKET PHP-FPM
# Pool sudah dibuat oleh 04-php-pools.sh (satu pool per PHP version).
# site-create.sh hanya referensi socket yang sudah ada.
# --------------------------------------------------------------------------
SOCKET="/run/php/php${PHP_VER}-fpm-${USERNAME}.sock"

# Pastikan FPM service untuk PHP version ini sudah berjalan
if ! systemctl is-active --quiet "php${PHP_VER}-fpm" 2>/dev/null; then
    log_warn "php${PHP_VER}-fpm belum aktif, mencoba start..."
    systemctl start "php${PHP_VER}-fpm" || {
        log_error "Gagal start php${PHP_VER}-fpm. Jalankan 04-php-pools.sh dulu."
        exit 1
    }
fi

# Pastikan socket-nya memang ada (pool sudah dikonfigurasi)
if [ ! -S "$SOCKET" ]; then
    log_error "Socket ${SOCKET} tidak ditemukan."
    log_error "Pastikan 04-php-pools.sh sudah dijalankan sebelum site-create.sh."
    exit 1
fi

log_info "Menggunakan socket: ${SOCKET}"

# --------------------------------------------------------------------------
# 4. NGINX SERVER BLOCK
# --------------------------------------------------------------------------
NGINX_CONF="/etc/nginx/sites-available/${SITE_DOMAIN}.conf"
WRITE_NGINX_CONF="yes"

if [ -f "$NGINX_CONF" ]; then
    log_warn "Nginx config ${NGINX_CONF} sudah ada."
    read -rp "Config sudah ada. Overwrite config Nginx domain ini? (y/N): " OVERWRITE_NGINX_CONF
    OVERWRITE_NGINX_CONF="${OVERWRITE_NGINX_CONF:-n}"

    if [[ "${OVERWRITE_NGINX_CONF,,}" == "y" ]]; then
        BACKUP_NGINX_CONF="${NGINX_CONF}.backup.$(date +%Y%m%d_%H%M%S)"
        cp "$NGINX_CONF" "$BACKUP_NGINX_CONF"
        log_info "Backup config lama: ${BACKUP_NGINX_CONF}"
        WRITE_NGINX_CONF="yes"
    else
        log_info "Melewati overwrite config Nginx."
        WRITE_NGINX_CONF="no"
    fi
fi

if [[ "$WRITE_NGINX_CONF" == "yes" ]]; then
    log_info "Membuat Nginx server block untuk ${SITE_DOMAIN}..."

    # Nonaktifkan default site
    rm -f /etc/nginx/sites-enabled/default

    cat <<EOT > "$NGINX_CONF"
server {
    listen 80;
    listen [::]:80;
    server_name ${SITE_DOMAIN};

    root ${SITE_ROOT}/public;
    index index.php index.html;

    client_max_body_size 25M;

    location / {
        try_files \$uri \$uri/ /index.php?\$query_string;
    }

    location ~ \.php\$ {
        include snippets/fastcgi-php.conf;
        fastcgi_pass unix:${SOCKET};
        fastcgi_hide_header X-Powered-By;
    }

    # Blokir akses file tersembunyi kecuali .well-known (Certbot)
    location ~ /\.(?!well-known).* { deny all; }

    # Cache aset statis
    location ~* \.(jpg|jpeg|png|gif|ico|css|js|svg|woff2?)\$ {
        expires 7d;
        add_header Cache-Control "public, no-transform";
    }
}
EOT

    ln -sf "$NGINX_CONF" "/etc/nginx/sites-enabled/${SITE_DOMAIN}.conf"

    if nginx -t; then
        systemctl reload nginx
        log_success "Site ${SITE_DOMAIN} aktif di http://${SITE_DOMAIN}"
    else
        log_error "Konfigurasi Nginx tidak valid. Periksa: nginx -t"
        rm -f "/etc/nginx/sites-enabled/${SITE_DOMAIN}.conf"
    fi
fi

# --------------------------------------------------------------------------
# 5. OPTIONAL HTTPS VIA CERTBOT
# --------------------------------------------------------------------------
SSL_STATUS="not-requested"
if [[ "${ENABLE_SSL,,}" == "y" ]]; then
    log_info "Menyiapkan HTTPS otomatis dengan Certbot..."

    if ! command -v certbot >/dev/null 2>&1; then
        log_info "Certbot belum terpasang. Menginstall certbot + plugin nginx..."
        apt-get update -y
        apt-get install -y certbot python3-certbot-nginx
    fi

    if certbot --nginx \
        -d "$SITE_DOMAIN" \
        --non-interactive \
        --agree-tos \
        --email "$CERTBOT_EMAIL" \
        --redirect; then
        SSL_STATUS="enabled"
        log_success "HTTPS aktif untuk ${SITE_DOMAIN}."
    else
        SSL_STATUS="failed"
        log_warn "Gagal membuat sertifikat HTTPS otomatis."
        log_warn "Pastikan DNS domain mengarah ke IP VPS dan port 80/443 terbuka."
    fi
fi

# --------------------------------------------------------------------------
# 6. RINGKASAN
# --------------------------------------------------------------------------
echo ""
echo "=================================================="
log_success "Site '${SITE_DOMAIN}' berhasil didaftarkan!"
echo "=================================================="
echo "Web root : ${SITE_ROOT}"
echo "Docroot  : ${SITE_ROOT}/public"
echo "PHP      : ${PHP_VER} (socket: ${SOCKET})"
echo "Nginx    : /etc/nginx/sites-available/${SITE_DOMAIN}.conf"
echo "HTTPS    : ${SSL_STATUS}"
echo ""
echo "Langkah selanjutnya:"
echo "  1. Deploy project ke ${SITE_ROOT}"
echo "     git clone <repo> ${SITE_ROOT}"
echo "  2. Sesuaikan permission setelah deploy:"
echo "     chown -R ${USERNAME}:${USERNAME} ${SITE_ROOT}"
if [ "$FRAMEWORK" = "laravel" ]; then
echo "     chmod -R 770 ${SITE_ROOT}/storage ${SITE_ROOT}/bootstrap/cache"
fi
if [[ "$SSL_STATUS" == "not-requested" ]]; then
echo "  3. Pasang SSL dengan Certbot (opsional):"
echo "     certbot --nginx -d ${SITE_DOMAIN}"
elif [[ "$SSL_STATUS" == "failed" ]]; then
echo "  3. Ulangi SSL manual setelah DNS benar:"
echo "     certbot --nginx -d ${SITE_DOMAIN}"
fi
echo "=================================================="
