#!/usr/bin/env bash
# ==========================================================================
# 02-services.sh - Database (MariaDB), Firewall (UFW), Fail2ban, Timezone
# ==========================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=config.sh
source "$SCRIPT_DIR/config.sh"
require_root

log_info "=== [02-SERVICES] Database, Firewall, Fail2ban, Timezone ==="

export DEBIAN_FRONTEND=noninteractive

# 1. MARIADB (MySQL-compatible) SERVER
log_info "1. Memasang & mengaktifkan MariaDB Server..."
apt-get install -y mariadb-server mariadb-client
systemctl enable mariadb
systemctl restart mariadb

# 1b. NGINX WEB SERVER
log_info "1b. Memasang & mengaktifkan Nginx..."
apt-get install -y nginx
systemctl enable nginx
systemctl restart nginx

# 1c. REDIS SERVER (cache / session store)
log_info "1c. Memasang & mengaktifkan Redis Server..."
apt-get install -y redis-server

# Set password Redis untuk production
REDIS_CONF="/etc/redis/redis.conf"
if grep -q "^requirepass" "$REDIS_CONF" 2>/dev/null; then
    log_warn "Redis requirepass sudah dikonfigurasi, melewati."
else
    REDIS_PASSWORD="$(openssl rand -base64 24)"
    echo "requirepass ${REDIS_PASSWORD}" >> "$REDIS_CONF"
    # Pastikan Redis hanya listen di loopback (127.0.0.1)
    sed -i 's/^bind .*/bind 127.0.0.1 ::1/' "$REDIS_CONF"
    save_credential "Redis requirepass" "$REDIS_PASSWORD"
    log_success "Redis dikonfigurasi dengan password & bind 127.0.0.1."
fi
systemctl enable redis-server
systemctl restart redis-server

# 2. DB SUPERUSER (dinamis mengikuti $USERNAME, password acak)
log_info "2. Membuat DB superuser '${USERNAME}' & database '${DB_NAME}'..."
# Cek apakah user DB sudah ada agar idempotent
USER_EXISTS="$(mysql -N -B -e "SELECT COUNT(*) FROM mysql.user WHERE user='${USERNAME}' AND host='localhost';" 2>/dev/null || echo "0")"
if [ "${USER_EXISTS}" = "0" ]; then
    DB_PASSWORD="$(gen_password)"
    mysql <<SQL
CREATE USER IF NOT EXISTS '${USERNAME}'@'localhost' IDENTIFIED BY '${DB_PASSWORD}';
GRANT ALL PRIVILEGES ON *.* TO '${USERNAME}'@'localhost' WITH GRANT OPTION;
CREATE DATABASE IF NOT EXISTS \`${DB_NAME}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
FLUSH PRIVILEGES;
SQL
    save_credential "MariaDB user '${USERNAME}'@'localhost' (ALL PRIVILEGES)" "$DB_PASSWORD"
    log_success "DB superuser '${USERNAME}' & database '${DB_NAME}' berhasil dibuat."
else
    log_warn "DB user '${USERNAME}' sudah ada, melewati pembuatan user."
    # Pastikan database tetap ada
    mysql -e "CREATE DATABASE IF NOT EXISTS \`${DB_NAME}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;" || true
fi

# Amankan MariaDB: hapus anonymous user, test database, nonaktifkan remote root login
log_info "2b. Mengamankan instalasi MariaDB (hapus anonymous user & test db)..."
mysql <<'SECURESQL'
-- Hapus anonymous users
DELETE FROM mysql.user WHERE User='';
-- Hapus remote root login (root hanya bisa dari localhost)
DELETE FROM mysql.user WHERE User='root' AND Host NOT IN ('localhost', '127.0.0.1', '::1');
-- Hapus database test
DROP DATABASE IF EXISTS test;
DELETE FROM mysql.db WHERE Db='test' OR Db='test\_%';
FLUSH PRIVILEGES;
SECURESQL
log_success "MariaDB berhasil di-secure."

# 3. FIREWALL (UFW)
# Catatan: port 22 & port SSH baru sama-sama diizinkan agar tidak lockout.
# Penutupan port 22 dilakukan manual setelah verifikasi (lihat setup.sh).
log_info "3. Konfigurasi UFW Firewall..."
ufw default deny incoming
ufw default allow outgoing
ufw allow 22/tcp comment 'Default SSH (hapus manual setelah verifikasi port baru)'
ufw allow "$SSH_PORT"/tcp comment 'Custom SSH Secure Port'
ufw allow 80/tcp comment 'HTTP Web Server'
ufw allow 443/tcp comment 'HTTPS Secure Web Server'
ufw --force enable

# 4. FAIL2BAN (mencakup port 22 & port SSH baru)
log_info "4. Mengaktifkan Fail2ban Brute-Force Protection..."
cat <<EOT > /etc/fail2ban/jail.local
[sshd]
enabled = true
port    = 22,$SSH_PORT
logpath = %(sshd_log)s
backend = %(sshd_backend)s
maxretry = 5
bantime  = 1h
findtime = 10m
EOT
systemctl restart fail2ban || log_warn "Gagal restart fail2ban, periksa manual."

# 5. TIMEZONE
log_info "5. Mengatur zona waktu ke Asia/Jakarta (WIB)..."
timedatectl set-timezone Asia/Jakarta
systemctl restart systemd-timesyncd || true

log_success "[02-SERVICES] Selesai."
