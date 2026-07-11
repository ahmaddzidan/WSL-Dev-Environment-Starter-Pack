# ==========================================================================
# SHARED CONFIG & HELPERS - VPS DEV ENVIRONMENT STARTER PACK (DEBIAN 12)
# Di-source oleh: 01-base.sh, 02-services.sh, 03-devtools.sh, setup.sh
# Adapted from ahmaddzidan/WSL-Dev-Environment-Starter-Pack
# ==========================================================================

# --- CONFIGURATION ---
USERNAME="ahmad"
SSH_PORT="2222"
SWAP_SIZE_GB="4"
NODE_VERSION="20"                 # LTS
PHP_VERSIONS=("7.4" "8.3" "8.4")  # Multi-version via repo Sury
DEFAULT_PHP="8.4"                 # Default PHP-FPM untuk Laravel 13
CI3_PHP="7.4"                     # PHP-FPM untuk CI3 lama
DB_NAME="db_property"             # Database awal untuk website property (MySQL/MariaDB)

# Web server / deployment
# - Laravel 13 (migrasi dari CI3): docroot = $WEB_ROOT/public
# - CI3 lama (selama migrasi):     docroot = $CI3_ROOT/public
WEB_ROOT="/var/www/laravel-property"  # Root project utama (Laravel 13)
CI3_ROOT="/var/www/ci3-property"      # Root project CI3 lama (selama masa migrasi)
SERVER_NAME="_"                       # Ganti ke domain produksi, mis. "property.co.id"

# Redis: password di-generate & disimpan oleh 02-services.sh saat instalasi
# (tidak di sini agar tidak di-regenerate setiap kali config.sh di-source)

# File kredensial acak (hanya root yang bisa baca)
CRED_FILE="/root/.vps-setup-credentials"

set -Eeuo pipefail

# ANSI Color Codes (aman untuk non-TTY / non-interaktif)
if [ -t 1 ] && command -v tput >/dev/null 2>&1 && tput setaf 1 >/dev/null 2>&1; then
    NODE_COLOR=$(tput setaf 4)
    GREEN=$(tput setaf 2)
    YELLOW=$(tput setaf 3)
    RED=$(tput setaf 1)
    RESET=$(tput sgr0)
else
    NODE_COLOR=""; GREEN=""; YELLOW=""; RED=""; RESET=""
fi

log_info()    { echo "${NODE_COLOR}[INFO]${RESET} $1"; }
log_success() { echo "${GREEN}[SUCCESS]${RESET} $1"; }
log_warn()    { echo "${YELLOW}[WARNING]${RESET} $1"; }
log_error()   { echo "${RED}[ERROR]${RESET} $1"; }

# Pastikan dijalankan sebagai root
require_root() {
    if [ "$EUID" -ne 0 ]; then
        log_error "Script ini harus dijalankan sebagai root (atau menggunakan sudo)."
        exit 1
    fi
}

# Simpan kredensial acak ke file khusus root (ditampilkan di akhir oleh setup.sh)
save_credential() {
    # $1 = label, $2 = value
    touch "$CRED_FILE"
    chmod 600 "$CRED_FILE"
    echo "$1: $2" >> "$CRED_FILE"
}

# Buat password acak yang kuat
gen_password() {
    openssl rand -base64 18
}
