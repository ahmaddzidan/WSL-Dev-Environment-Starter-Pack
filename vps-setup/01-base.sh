#!/usr/bin/env bash
# ==========================================================================
# 01-base.sh - Base OS, Core Utilities, Kernel Tuning, Swap, User, Zsh
# ==========================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=config.sh
source "$SCRIPT_DIR/config.sh"
require_root

log_info "=== [01-BASE] Konfigurasi dasar sistem ==="

# 1. UPDATE & UPGRADE BASE OS
log_info "1. Memperbarui sistem dan package repository..."
export DEBIAN_FRONTEND=noninteractive
apt-get update -y && apt-get upgrade -y

# Install Core Utilities
apt-get install -y \
    curl wget git build-essential ufw fail2ban htop iotop \
    software-properties-common apt-transport-https ca-certificates \
    unzip zip nano tmux udev jq sudo zsh gnupg2 lsb-release openssl

# 2. KERNEL & NETWORK TUNING (Optimasi Resource 8 Core untuk High Concurrency)
log_info "2. Menerapkan optimasi sysctl untuk network & core processing..."
cat <<EOT > /etc/sysctl.d/99-vps-optimization.conf
# Dynamic port range expansion
net.ipv4.ip_local_port_range = 1024 65535

# TCP Buffer & Window Tuning (Sangat cocok untuk network Biznet GIO)
net.core.rmem_max = 16777216
net.core.wmem_max = 16777216
net.ipv4.tcp_rmem = 4096 87380 16777216
net.ipv4.tcp_wmem = 4096 65536 16777216

# Ram & Virtual Memory Tweaks (Optimal untuk RAM 8GB agar tidak agresif swap)
vm.swappiness = 10
vm.vfs_cache_pressure = 50

# File system limits scaling
fs.file-max = 2097152
fs.inotify.max_user_watches = 524288
EOT
sysctl --system

# 3. SWAP ALLOCATION
log_info "3. Membuat Swap Space sebesar ${SWAP_SIZE_GB} GB..."
if [ ! -f /swapfile ]; then
    fallocate -l "${SWAP_SIZE_GB}G" /swapfile
    chmod 600 /swapfile
    mkswap /swapfile
    swapon /swapfile
    echo '/swapfile none swap sw 0 0' >> /etc/fstab
    log_success "Swapfile berhasil dikonfigurasi."
else
    log_warn "Swapfile sudah terkonfigurasi, melewati langkah ini."
fi

# 4. DEPLOYMENT/DEV USER CREATION
log_info "4. Membuat user utama '${USERNAME}'..."
if id "$USERNAME" &>/dev/null; then
    log_warn "User '${USERNAME}' sudah ada."
else
    useradd -m -s /bin/zsh "$USERNAME"
    # Password acak yang kuat (tidak di-hardcode)
    USER_PASSWORD="$(gen_password)"
    echo "$USERNAME:$USER_PASSWORD" | chpasswd
    usermod -aG sudo "$USERNAME"
    # Paksa ganti password saat login pertama
    chage -d 0 "$USERNAME" || true
    save_credential "Linux user '${USERNAME}' (password sementara, wajib ganti saat login)" "$USER_PASSWORD"
    log_success "User '${USERNAME}' berhasil dibuat (Shell: Zsh, Akses: Sudo)."

    # Migrasi HANYA authorized_keys dari root (JANGAN menyalin private key root)
    if [ -f /root/.ssh/authorized_keys ]; then
        mkdir -p "/home/$USERNAME/.ssh"
        cp /root/.ssh/authorized_keys "/home/$USERNAME/.ssh/authorized_keys"
        chown -R "$USERNAME:$USERNAME" "/home/$USERNAME/.ssh"
        chmod 700 "/home/$USERNAME/.ssh"
        chmod 600 "/home/$USERNAME/.ssh/authorized_keys"
    fi
fi

# 5. ZSH TERMINAL ENVIRONMENT (Oh-My-Zsh & Plugins untuk user, idempotent)
log_info "5. Mengonfigurasi Zsh Terminal environment untuk user '${USERNAME}'..."
USER_HOME="/home/$USERNAME"

sudo -u "$USERNAME" -i sh -c '
  if [ ! -d "$HOME/.oh-my-zsh" ]; then
    RUNZSH=no CHSH=no KEEP_ZSHRC=yes \
      sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended
  fi
' || true

sudo -u "$USERNAME" -i sh -c '
  ZSH_CUSTOM="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}"
  [ ! -d "$ZSH_CUSTOM/plugins/zsh-autosuggestions" ] && \
    git clone https://github.com/zsh-users/zsh-autosuggestions "$ZSH_CUSTOM/plugins/zsh-autosuggestions"
  [ ! -d "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting" ] && \
    git clone https://github.com/zsh-users/zsh-syntax-highlighting.git "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting"
  true
' || true

# Backup .zshrc lama bila ada, lalu generate .zshrc kustom
if [ -f "$USER_HOME/.zshrc" ]; then
    cp "$USER_HOME/.zshrc" "$USER_HOME/.zshrc.backup.$(date +%Y%m%d_%H%M%S)"
fi
cat <<EOT > "$USER_HOME/.zshrc"
# Path ke instalasi oh-my-zsh Anda.
export ZSH="\$HOME/.oh-my-zsh"

# Pilih Theme (Default: robbyrussell, bisa diganti agnoster/bira jika diinginkan)
ZSH_THEME="robbyrussell"

# Plugins yang aktif
plugins=(git docker docker-compose extract zsh-autosuggestions zsh-syntax-highlighting)

source \$ZSH/oh-my-zsh.sh

# --- USER CUSTOM ALIASES ---
alias ..="cd .."
alias ...="cd ../.."
alias ll="ls -lahF --color=auto"
alias la="ls -A"
alias l="ls -CF"
alias dps="docker ps --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}'"
alias dpsa="docker ps -a"
alias dc="docker compose"

# PHP multi-version aliases
alias php74="php7.4"
alias php83="php8.3"

# Environment Variables
export EDITOR='nano'
export LANG=en_US.UTF-8
EOT
chown "$USERNAME:$USERNAME" "$USER_HOME/.zshrc"

log_success "[01-BASE] Selesai."
