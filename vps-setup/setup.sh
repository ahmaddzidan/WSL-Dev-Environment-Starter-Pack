#!/usr/bin/env bash
# ==========================================================================
# setup.sh - Orchestrator VPS Dev Environment Starter Pack (Debian 12)
# Menjalankan 01-base -> 02-services -> 03-devtools, lalu hardening SSH (akhir)
# Adapted from ahmaddzidan/WSL-Dev-Environment-Starter-Pack
# ==========================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=config.sh
source "$SCRIPT_DIR/config.sh"
require_root

echo "=================================================="
echo "   VPS Debian 12 Dev Environment Setup (Biznet)   "
echo "=================================================="
echo ""

# Pastikan semua script executable
chmod +x "$SCRIPT_DIR"/01-base.sh "$SCRIPT_DIR"/02-services.sh \
          "$SCRIPT_DIR"/03-devtools.sh "$SCRIPT_DIR"/04-php-pools.sh

scripts=(
    "01-base.sh"
    "02-services.sh"
    "03-devtools.sh"
    "04-php-pools.sh"
)

for script in "${scripts[@]}"; do
    echo ""
    echo "🚀 Menjalankan: $script..."
    echo "=================================================="
    "$SCRIPT_DIR/$script"
done

# --------------------------------------------------------------------------
# FINAL HARDENING: Pindah Port SSH (DIJALANKAN PALING AKHIR)
# Sengaja terakhir: bila konfigurasi SSH gagal, sesi aktif di port 22 tetap
# tersedia untuk perbaikan (mencegah lockout).
# --------------------------------------------------------------------------
echo ""
echo "=================================================="
log_info "FINAL: Mengamankan SSH (pindah ke port ${SSH_PORT})..."

cat <<EOT > /etc/ssh/sshd_config.d/99-hardening.conf
Port $SSH_PORT
PermitRootLogin no
# PasswordAuthentication=yes sementara agar akses tidak terkunci jika key belum dipasang.
# Setelah memverifikasi login via key berhasil, set ke 'no' lalu: systemctl reload ssh
PasswordAuthentication yes
PubkeyAuthentication yes
EOT

if sshd -t; then
    systemctl restart ssh
    log_success "SSH aktif di port ${SSH_PORT}. Port 22 masih diizinkan sementara di UFW."
else
    log_error "Konfigurasi SSH tidak valid. Menghapus drop-in agar SSH tetap di port lama."
    rm -f /etc/ssh/sshd_config.d/99-hardening.conf
fi

# --------------------------------------------------------------------------
# RINGKASAN
# --------------------------------------------------------------------------
echo ""
echo "----------------------------------------------------------------------"
log_success "🎉 TRANSFORMASI STARTER PACK SELESAI!"
echo "----------------------------------------------------------------------"
log_warn "PENTING SEBELUM ANDA KELUAR DARI SSH ROOT:"
echo "1. Port SSH VPS Anda kini: ${SSH_PORT} (port 22 masih terbuka sementara)"
echo "2. User Baru Anda: ${USERNAME}"
echo "3. Kredensial acak tersimpan di: ${CRED_FILE} (chmod 600, hanya root)"
if [ -f "$CRED_FILE" ]; then
    echo "   --- Isi kredensial (catat & amankan sekarang) ---"
    sed 's/^/   /' "$CRED_FILE"
    echo "   -------------------------------------------------"
fi
echo "4. Uji koneksi di terminal BARU sebelum menutup sesi ini:"
echo "   ssh -p ${SSH_PORT} ${USERNAME}@<IP_VPS_BIZNET>"
echo "5. Setelah verifikasi berhasil, tutup akses port 22:"
echo "   ufw delete allow 22/tcp && systemctl reload ssh"
echo "6. Setelah login via SSH key terkonfirmasi, nonaktifkan password SSH:"
echo "   sed -i 's/PasswordAuthentication yes/PasswordAuthentication no/' /etc/ssh/sshd_config.d/99-hardening.conf"
echo "   systemctl reload ssh"
echo "7. Disarankan hapus file kredensial setelah dicatat:"
echo "   shred -u ${CRED_FILE}"
echo "----------------------------------------------------------------------"
