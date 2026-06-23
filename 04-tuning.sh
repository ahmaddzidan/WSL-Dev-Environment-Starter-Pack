#!/usr/bin/env bash
set -Eeuo pipefail

sudo apt install -y libnss3-tools

if ! command -v mkcert >/dev/null; then
curl -L 
https://github.com/FiloSottile/mkcert/releases/latest/download/mkcert-v1.4.4-linux-amd64 
-o mkcert

chmod +x mkcert

sudo mv mkcert /usr/local/bin/mkcert
fi

mkcert -install

echo "fs.inotify.max_user_watches=524288" |
sudo tee /etc/sysctl.d/99-inotify.conf >/dev/null

echo "fs.inotify.max_user_instances=1024" |
sudo tee -a /etc/sysctl.d/99-inotify.conf >/dev/null

sudo sysctl --system

mkdir -p "$HOME/Sites"

grep -q "alias php83=" ~/.bashrc ||
echo "alias php83='php8.3'" >> ~/.bashrc

grep -q "alias php84=" ~/.bashrc ||
echo "alias php84='php8.4'" >> ~/.bashrc

echo ""
echo "NEXT:"
echo "source ~/.bashrc"
echo ""
echo "DONE"
