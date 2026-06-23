#!/usr/bin/env bash
# Menghentikan script jika ada error (e), variabel tak terdefinisi (u), 
# atau error di dalam pipe (o pipefail).
set -Eeuo pipefail

# Base root dikunci di sini
BASE_DIR="$HOME/projects"

echo "=================================================="
echo "    WSL Create New Site (LEMP - Custom Ahmad)     "
echo "=================================================="
echo ""

# 1. Pengecekan dependensi mkcert
if ! command -v mkcert &> /dev/null; then
    echo "❌ Error: mkcert belum terinstall."
    exit 1
fi

# 2. Input Nama Domain (Site Name)
read -rp "Domain / Site name (contoh: myapp.test): " SITE_NAME
if [[ -z "$SITE_NAME" ]]; then
    echo "❌ Error: Site name wajib diisi!"
    exit 1
fi

# 3. Input Nama Folder
echo ""
echo "Base direktori : $BASE_DIR"
read -rp "Nama folder project (contoh: myapp): " FOLDER_NAME
if [[ -z "$FOLDER_NAME" ]]; then
    echo "❌ Error: Nama folder wajib diisi!"
    exit 1
fi

PROJECT_PATH="$BASE_DIR/$FOLDER_NAME"

# 4. Pilihan Versi PHP
echo ""
echo "Pilih Versi PHP:"
echo "1) PHP 8.3"
echo "2) PHP 8.4"
read -rp "Masukkan pilihan [1]: " PHP_OPTION
PHP_OPTION=${PHP_OPTION:-1}

if [[ "$PHP_OPTION" == "2" ]]; then
    PHP_VERSION="8.4"
else
    PHP_VERSION="8.3"
fi

# MODIFIKASI: Menggunakan custom socket user saat ini
PHP_SOCKET="/run/php/php${PHP_VERSION}-fpm-${USER}.sock"
CERT_DIR="$HOME/.local/share/mkcert/$SITE_NAME"

# 5. Handle Pembuatan Direktori Base
echo ""
if [[ -d "$PROJECT_PATH" ]]; then
    echo "✅ Direktori sudah ada di $PROJECT_PATH (Melewati pembuatan folder)."
    mkdir -p "$PROJECT_PATH/public"
else
    echo "Creating project directory..."
    mkdir -p "$PROJECT_PATH/public"
    
    # Buat file dummy index.php jika folder benar-benar baru
    echo "<?php" > "$PROJECT_PATH/public/index.php"
    echo "echo '<h1>Welcome to ' . \$_SERVER['SERVER_NAME'] . '</h1>';" >> "$PROJECT_PATH/public/index.php"
    echo "echo '<p>PHP Version: ' . phpversion() . '</p>';" >> "$PROJECT_PATH/public/index.php"
    echo "✅ Direktori baru dibuat di $PROJECT_PATH"
fi

# 6. MODIFIKASI: Auto-Detect Framework & Penerapan Permission Spesial
echo ""
echo "Mengatur hak akses dan mendeteksi framework..."

# Berikan izin akses lintasan ke Nginx pada folder utama
sudo chmod 755 "$HOME"
sudo chmod 755 "$BASE_DIR"

# Set kepemilikan dasar (user saat ini : www-data) dan permission standar
sudo chown -R "$USER:www-data" "$PROJECT_PATH"
sudo find "$PROJECT_PATH" -type d -exec chmod 755 {} \;
sudo find "$PROJECT_PATH" -type f -exec chmod 644 {} \;

# Deteksi CodeIgniter 4 (Ciri khas: ada file 'spark')
if [[ -f "$PROJECT_PATH/spark" ]] || [[ -d "$PROJECT_PATH/writable" ]]; then
    echo "🔥 Framework Terdeteksi: CodeIgniter 4"
    if [[ -d "$PROJECT_PATH/writable" ]]; then
        sudo chmod -R 775 "$PROJECT_PATH/writable"
        echo "✅ Permission 775 diterapkan pada: $PROJECT_PATH/writable"
    fi

# Deteksi Laravel (Ciri khas: ada file 'artisan')
elif [[ -f "$PROJECT_PATH/artisan" ]]; then
    echo "🚀 Framework Terdeteksi: Laravel"
    if [[ -d "$PROJECT_PATH/storage" ]]; then
        sudo chmod -R 775 "$PROJECT_PATH/storage"
        echo "✅ Permission 775 diterapkan pada: $PROJECT_PATH/storage"
    fi
    if [[ -d "$PROJECT_PATH/bootstrap/cache" ]]; then
        sudo chmod -R 775 "$PROJECT_PATH/bootstrap/cache"
        echo "✅ Permission 775 diterapkan pada: $PROJECT_PATH/bootstrap/cache"
    fi
else
    echo "📄 Framework: Native PHP / Tidak terdeteksi khusus."
fi

# 7. Generate SSL Certificate
echo ""
echo "Generating SSL certificate for $SITE_NAME..."
mkdir -p "$CERT_DIR"
mkcert -cert-file "$CERT_DIR/cert.pem" -key-file "$CERT_DIR/key.pem" "$SITE_NAME"

# 8. Membuat Nginx Virtual Host (Sintaks lama untuk kompatibilitas Nginx 1.24)
echo ""
echo "Creating nginx vhost..."
sudo tee "/etc/nginx/sites-available/$SITE_NAME" >/dev/null <<EOF
server {
    listen 80;
    server_name $SITE_NAME;
    return 301 https://\$host\$request_uri;
}

server {
    listen 443 ssl http2;
    
    server_name $SITE_NAME;
    root $PROJECT_PATH/public;
    index index.php index.html;

    ssl_certificate     $CERT_DIR/cert.pem;
    ssl_certificate_key $CERT_DIR/key.pem;

    client_max_body_size 256M;

    location / {
        try_files \$uri \$uri/ /index.php?\$query_string;
    }

    location ~ \.php$ {
        include snippets/fastcgi-php.conf;
        fastcgi_pass unix:$PHP_SOCKET;
    }

    location ~ /\.ht {
        deny all;
    }
}
EOF

# 9. Aktivasi Vhost & Reload Nginx
sudo ln -sf "/etc/nginx/sites-available/$SITE_NAME" "/etc/nginx/sites-enabled/$SITE_NAME"

echo "Testing Nginx configuration..."
if sudo nginx -t; then
    sudo systemctl reload nginx
    echo "✅ Nginx reloaded successfully"
else
    echo "❌ Nginx configuration error! Membatalkan symlink..."
    sudo rm "/etc/nginx/sites-enabled/$SITE_NAME"
    exit 1
fi

# 10. Output Sukses
echo ""
echo "============================================="
echo "🎉 Site Configuration Complete!"
echo "============================================="
echo "🌐 Domain : https://$SITE_NAME"
echo "📁 Path   : $PROJECT_PATH"
echo "🐘 PHP    : $PHP_VERSION"
echo "🔌 Socket : $PHP_SOCKET"
echo "============================================="
echo ""
echo "Menyiapkan file hosts Windows..."
echo "Silakan klik 'Yes' pada prompt UAC Windows untuk membuka Notepad."
echo "Tambahkan baris berikut di bagian paling bawah:"
echo ""
echo "127.0.0.1 $SITE_NAME"
echo ""

# 11. Otomatisasi buka file hosts (Menggunakan absolute path agar tidak command not found)
/mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe -Command "Start-Process notepad.exe c:\windows\system32\drivers\etc\hosts -Verb RunAs"
