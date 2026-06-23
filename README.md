# WSL Ubuntu Development Environment Starter Pack

Repository ini berisi kumpulan script otomatisasi untuk melakukan setup development environment berbasis **LEMP Stack** di WSL2 (Ubuntu). Project ini dirancang agar dinamis dan bisa langsung digunakan oleh siapa saja tanpa hardcode nama user.

## 🚀 Fitur Utama

- **Base Utilities**: Git, curl, wget, zip, unzip, build-essential, jq, ripgrep, fd-find, htop, dll.
- **Web Server & Cache**: Nginx & Redis Server.
- **Database**: PostgreSQL 17 & MariaDB (MySQL).
- **PHP**: PHP 8.3 & PHP 8.4 (CLI & FPM) beserta extension populer (`mbstring`, `xml`, `pgsql`, `mysql`, `redis`, etc.).
- **Node.js**: NVM (Node Version Manager) dengan Node v22 & v24 terinstall secara default, lengkap dengan `pnpm` dan `yarn`.
- **Package Manager & CLI**: Composer & Laravel Installer global.
- **SSL / Local HTTPS**: Integrasi `mkcert` untuk generate certificate SSL local secara otomatis.
- **Shell**: Zsh, Oh My Zsh, Powerlevel10k, Auto-suggestions, dan Syntax Highlighting.
- **Automation Tools**: Script `create-site.sh` untuk membuat website/domain local baru (contoh: `domain.test`) hanya dengan satu perintah.

---

## 📂 Struktur File

| File | Deskripsi |
| --- | --- |
| `setup.sh` | Orchestrator utama untuk menjalankan semua script `01` sampai `06` secara berurutan. |
| `01-base.sh` | Menginstall package dasar, menambahkan PPA PHP Ondrej, dan PostgreSQL official repository. |
| `02-services.sh` | Menginstall & mengaktifkan service (Nginx, Redis, Supervisor, MariaDB, PostgreSQL). |
| `03-devtools.sh` | Menginstall PHP 8.3 & 8.4, Composer, NVM, Node.js, PNPM, Yarn, dan Laravel Installer. |
| `04-tuning.sh` | Menginstall `mkcert`, menaikkan batas `inotify` WSL (penting untuk hot-reload/file watching), membuat folder `~/Sites`, dan mendaftarkan alias PHP. |
| `05-users.sh` | Membuat superuser database PostgreSQL & MariaDB dinamis sesuai user WSL saat ini. |
| `06-php-pool.sh` | Membuat PHP-FPM pool dedicated untuk user WSL saat ini agar Nginx dapat berjalan tanpa konflik permission. |
| `zsh.sh` | Menginstall Zsh, Oh My Zsh, Powerlevel10k theme, plugin syntax highlighting, dan auto-suggestions. |
| `create-site.sh` | Script pembantu untuk membuat vhost Nginx baru, mendeteksi framework (Laravel/CI4), generate SSL, dan membuka hosts file di Windows secara otomatis. |
| `.gitignore` | Mencegah file-file cadangan (`*.backup.*`) dan log ter-upload ke Git. |

---

## 💻 Cara Penggunaan

### 1. Persiapan
Pastikan seluruh script memiliki izin eksekusi (*executable permission*). Jalankan perintah berikut di dalam direktori project:

```bash
chmod +x *.sh
```

### 2. Jalankan Proses Setup
Cukup jalankan script orchestrator `setup.sh`:

```bash
./setup.sh
```
Script ini akan memandu Anda menjalankan langkah `01` hingga `06` secara otomatis, serta menanyakan apakah ingin menginstall Zsh di akhir proses.

### 3. Restart WSL
Setelah proses setup selesai, Anda **wajib** melakukan restart WSL melalui Windows PowerShell / Command Prompt agar semua perubahan system daemon dan environment variable diterapkan:

```powershell
wsl --shutdown
```
Kemudian, buka kembali terminal Ubuntu WSL Anda.

---

## 🌐 Membuat Virtual Host Baru dengan `create-site.sh`

Untuk mendaftarkan local domain baru (misal: `toko-online.test`):

1. Jalankan script:
   ```bash
   ./create-site.sh
   ```
2. Ikuti interaksi yang diminta:
   - Masukkan nama domain (contoh: `toko-online.test`).
   - Masukkan nama folder project (contoh: `toko-online`). Project folder akan ditaruh di `~/projects/toko-online`.
   - Pilih versi PHP yang ingin digunakan (PHP 8.3 atau 8.4).
3. Script akan otomatis mendeteksi jika project tersebut menggunakan **Laravel** atau **CodeIgniter 4** untuk menerapkan permission folder `storage` atau `writable` secara tepat.
4. Script akan men-generate SSL lokal menggunakan `mkcert`.
5. Windows Notepad akan terbuka secara otomatis dengan hak akses Administrator (UAC prompt).
6. Tambahkan baris berikut di akhir file Notepad tersebut:
   ```text
   127.0.0.1 toko-online.test
   ```
7. Simpan file hosts, dan buka `https://toko-online.test` di browser Anda!

---

## 🟢 Konfigurasi Node.js (NVM) di Zsh

Jika Anda menggunakan script `zsh.sh` bawaan proyek ini, konfigurasi NVM akan **otomatis ditambahkan** ke file `~/.zshrc` Anda.

Namun, jika Anda mengonfigurasi Zsh secara manual atau ingin memastikan perintah `node` dan `npm` terdeteksi di shell Zsh Anda, tambahkan baris berikut di bagian paling bawah file `~/.zshrc`:

```zsh
# Load NVM (Node Version Manager)
export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh" # Load nvm
[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion" # Load nvm bash_completion
```

Setelah itu, muat ulang konfigurasi zsh Anda dengan perintah:
```bash
source ~/.zshrc
```

---

## 🔒 Catatan Keamanan & Kustomisasi Database

- Database superuser baru akan dibuat menggunakan nama user WSL Anda saat ini dengan password bawaan `devpass@123`.
- Anda dapat mengkustomisasi password bawaan tersebut pada file `05-users.sh` sebelum menjalankan setup:
  ```bash
  PASSWORD="${2:-devpass@123}"
  ```

---
*Dibuat untuk mempermudah proses inisialisasi lingkungan kerja developer PHP/Node.js di Windows WSL2.*
