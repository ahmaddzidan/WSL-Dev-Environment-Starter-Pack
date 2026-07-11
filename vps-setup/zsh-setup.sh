#!/usr/bin/env bash
# ==========================================================================
# zsh-setup.sh - Instalasi & Konfigurasi ZSH untuk VPS
# Installs: ZSH, Oh My Zsh, Powerlevel10k, autosuggestions, syntax-highlighting
# Dijalankan sebagai ROOT, dikonfigurasi untuk user: $USERNAME (dari config.sh)
# ==========================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=config.sh
source "$SCRIPT_DIR/config.sh"
require_root

USER_HOME="/home/$USERNAME"

log_info "=== [ZSH-SETUP] Instalasi ZSH + Oh My Zsh + Powerlevel10k ==="

# ─── 1. Pastikan user ada ──────────────────────────────────────────────────
if ! id "$USERNAME" &>/dev/null; then
    log_error "User '$USERNAME' tidak ditemukan. Jalankan 01-base.sh terlebih dahulu."
    exit 1
fi
log_success "User '$USERNAME' ditemukan."

# ─── 2. Install ZSH ────────────────────────────────────────────────────────
log_info "Menginstall ZSH dan dependensi..."
export DEBIAN_FRONTEND=noninteractive
apt-get install -y zsh git curl wget unzip

ZSH_BIN="$(command -v zsh 2>/dev/null)"
if [[ -z "$ZSH_BIN" ]]; then
    log_error "ZSH binary tidak ditemukan setelah instalasi."
    exit 1
fi
log_success "ZSH terinstall di: $ZSH_BIN"

# ─── 3. Set ZSH sebagai shell default user ─────────────────────────────────
CURRENT_SHELL="$(getent passwd "$USERNAME" | cut -d: -f7)"
if [[ "$CURRENT_SHELL" != "$ZSH_BIN" ]]; then
    log_info "Mengubah shell default '$USERNAME' ke ZSH..."
    usermod -s "$ZSH_BIN" "$USERNAME"
    log_success "Shell default diubah ke: $ZSH_BIN"
else
    log_success "ZSH sudah menjadi shell default untuk '$USERNAME'."
fi

# ─── 4. Install Oh My Zsh ──────────────────────────────────────────────────
if [[ -d "$USER_HOME/.oh-my-zsh" ]]; then
    log_warn "Oh My Zsh sudah terinstall — melewati langkah ini."
else
    log_info "Menginstall Oh My Zsh untuk user '$USERNAME'..."
    # Jalankan sebagai user target, bukan root
    su - "$USERNAME" -c '
        set -e
        RUNZSH=no CHSH=no KEEP_ZSHRC=yes \
            sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" \
            "" --unattended
    '
    if [[ -d "$USER_HOME/.oh-my-zsh" ]]; then
        log_success "Oh My Zsh terinstall."
    else
        log_error "Instalasi Oh My Zsh gagal."
        exit 1
    fi
fi

# ─── 5. Install Plugins & Theme ────────────────────────────────────────────
ZSH_CUSTOM="$USER_HOME/.oh-my-zsh/custom"

_clone_if_missing() {
    local label="$1" dest="$2" repo="$3"
    if [[ -d "$dest" ]]; then
        log_warn "$label sudah terinstall — melewati."
    else
        log_info "Menginstall $label..."
        su - "$USERNAME" -c "git clone --depth=1 '$repo' '$dest'"
        [[ -d "$dest" ]] && log_success "$label terinstall." || log_warn "Gagal install $label."
    fi
}

_clone_if_missing "Powerlevel10k" \
    "$ZSH_CUSTOM/themes/powerlevel10k" \
    "https://github.com/romkatv/powerlevel10k.git"

_clone_if_missing "zsh-autosuggestions" \
    "$ZSH_CUSTOM/plugins/zsh-autosuggestions" \
    "https://github.com/zsh-users/zsh-autosuggestions"

_clone_if_missing "zsh-syntax-highlighting" \
    "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting" \
    "https://github.com/zsh-users/zsh-syntax-highlighting.git"

# ─── 6. Tulis .zshrc ───────────────────────────────────────────────────────
if [[ -f "$USER_HOME/.zshrc" ]]; then
    BACKUP="$USER_HOME/.zshrc.backup.$(date +%Y%m%d_%H%M%S)"
    cp "$USER_HOME/.zshrc" "$BACKUP"
    log_info ".zshrc lama di-backup ke: $BACKUP"
fi

log_info "Menulis .zshrc baru..."
cat > "$USER_HOME/.zshrc" <<'ZSHRC'
export ZSH="$HOME/.oh-my-zsh"

ZSH_THEME="powerlevel10k/powerlevel10k"

# Powerlevel10k instant prompt (harus di atas .zshrc)
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
    source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

plugins=(
    git
    docker
    docker-compose
    extract
    sudo
    history
    zsh-autosuggestions
    zsh-syntax-highlighting
)

source $ZSH/oh-my-zsh.sh

# ─── History ───────────────────────────────────────────────────────────────
HISTSIZE=50000
SAVEHIST=50000
setopt SHARE_HISTORY
setopt HIST_IGNORE_DUPS

# ─── Aliases ───────────────────────────────────────────────────────────────
alias ..="cd .."
alias ...="cd ../.."
alias ll="ls -lahF --color=auto"
alias la="ls -A"
alias l="ls -CF"

# PHP multi-version
alias php74="php7.4"
alias php83="php8.3"
alias artisan="php artisan"

# Docker
alias dps="docker ps --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}'"
alias dpsa="docker ps -a"
alias dc="docker compose"
alias dcu="docker compose up -d"
alias dcd="docker compose down"

# ─── NVM ───────────────────────────────────────────────────────────────────
export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ]          && \. "$NVM_DIR/nvm.sh"
[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"

# ─── Composer global bin ───────────────────────────────────────────────────
export PATH="$HOME/.config/composer/vendor/bin:$PATH"

# ─── Environment ───────────────────────────────────────────────────────────
export EDITOR='nano'
export LANG=en_US.UTF-8

# ─── Powerlevel10k config ──────────────────────────────────────────────────
[[ -f ~/.p10k.zsh ]] && source ~/.p10k.zsh
ZSHRC

chown "$USERNAME:$USERNAME" "$USER_HOME/.zshrc"
log_success ".zshrc berhasil ditulis."

# ─── 7. Verifikasi akhir ───────────────────────────────────────────────────
FINAL_SHELL="$(getent passwd "$USERNAME" | cut -d: -f7)"

# Validasi: fungsi p10k tersedia saat masuk shell zsh user target
P10K_READY="no"
if su - "$USERNAME" -s "$ZSH_BIN" -c 'command -v p10k >/dev/null 2>&1' 2>/dev/null; then
    P10K_READY="yes"
fi

echo ""
echo "=================================================="
log_success "[ZSH-SETUP] Selesai."
echo "=================================================="
echo ""
echo "  User         : $USERNAME"
echo "  Shell default: $FINAL_SHELL"
echo "  ZSH binary   : $ZSH_BIN"
echo "  Oh My Zsh    : $USER_HOME/.oh-my-zsh"
echo "  p10k in zsh  : $P10K_READY"
echo ""

if [[ "$FINAL_SHELL" != "$ZSH_BIN" ]]; then
    log_warn "Shell default BELUM berubah. Jalankan manual:"
    echo ""
    echo "    usermod -s $ZSH_BIN $USERNAME"
    echo ""
fi

    echo "  Jika prompt masih bash, pindah dulu ke zsh:"
    echo ""
    echo "      exec zsh"
    echo ""
    echo "  Setelah masuk zsh, jalankan:"
echo ""
echo "      p10k configure"
echo ""
echo "  untuk setup tampilan Powerlevel10k."
echo ""
