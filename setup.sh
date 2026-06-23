#!/usr/bin/env bash
# Menghentikan script jika ada error (e), variabel tak terdefinisi (u), 
# atau error di dalam pipe (o pipefail).
set -Eeuo pipefail

echo "=================================================="
echo "    WSL Ubuntu Dev Environment Setup Orchestrator  "
echo "=================================================="
echo ""

# Pastikan semua file memiliki izin eksekusi
chmod +x 01-base.sh 02-services.sh 03-devtools.sh 04-tuning.sh 05-users.sh 06-php-pool.sh zsh.sh create-site.sh

scripts=(
    "01-base.sh"
    "02-services.sh"
    "03-devtools.sh"
    "04-tuning.sh"
    "05-users.sh"
    "06-php-pool.sh"
)

for script in "${scripts[@]}"; do
    echo ""
    echo "🚀 Menjalankan: $script..."
    echo "=================================================="
    ./"$script"
done

echo ""
echo "✅ Konfigurasi dasar sistem dan service selesai!"
echo ""

read -rp "Apakah Anda ingin menginstal dan mengonfigurasi ZSH + Oh My Zsh sekarang? (y/N): " INSTALL_ZSH
INSTALL_ZSH=${INSTALL_ZSH:-n}

if [[ "$INSTALL_ZSH" =~ ^[Yy]$ ]]; then
    echo ""
    echo "🚀 Menjalankan: zsh.sh..."
    echo "=================================================="
    ./zsh.sh
else
    echo "Selesai tanpa menginstal ZSH. Anda bisa menjalankan ./zsh.sh secara manual nanti."
fi

echo ""
echo "🎉 Semua proses instalasi selesai!"
echo "Silakan restart WSL Anda dengan menjalankan perintah berikut di terminal Windows (PowerShell/CMD):"
echo ""
echo "    wsl --shutdown"
echo ""
echo "Setelah itu, buka kembali WSL Ubuntu Anda."
echo "=================================================="
