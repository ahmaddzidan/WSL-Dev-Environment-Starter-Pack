#!/usr/bin/env bash
set -Eeuo pipefail

echo "=== BASE SYSTEM ==="

sudo apt update

BASE_PACKAGES=(
software-properties-common
apt-transport-https
ca-certificates
curl
wget
gnupg
lsb-release
build-essential
zip
unzip
tar
git
vim
nano
htop
btop
tree
jq
ripgrep
fd-find
bat
dnsutils
net-tools
nmap
rsync
openssh-client
dos2unix
inotify-tools
python3
python3-pip
python3-venv
)

sudo apt install -y "${BASE_PACKAGES[@]}"

if ! grep -q "ondrej/php" /etc/apt/sources.list.d/* 2>/dev/null; then
sudo add-apt-repository ppa:ondrej/php -y
fi

if [ ! -f /etc/apt/sources.list.d/pgdg.list ]; then
curl -fsSL https://www.postgresql.org/media/keys/ACCC4CF8.asc |
sudo gpg --dearmor -o /usr/share/keyrings/postgresql.gpg

echo "deb [signed-by=/usr/share/keyrings/postgresql.gpg] https://apt.postgresql.org/pub/repos/apt noble-pgdg main" |
sudo tee /etc/apt/sources.list.d/pgdg.list >/dev/null
fi

sudo apt update

echo "DONE"
