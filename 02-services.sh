#!/usr/bin/env bash
set -Eeuo pipefail

echo "=== SERVICES ==="

SERVICES=(
nginx
redis-server
supervisor
mariadb-server
postgresql-17
postgresql-client-17
)

sudo apt install -y "${SERVICES[@]}"

sudo systemctl enable nginx
sudo systemctl enable redis-server
sudo systemctl enable supervisor
sudo systemctl enable mariadb
sudo systemctl enable postgresql

sudo systemctl restart nginx
sudo systemctl restart redis-server
sudo systemctl restart supervisor
sudo systemctl restart mariadb
sudo systemctl restart postgresql

echo "=== VERSIONS ==="

nginx -v
redis-server --version
mariadb --version

sudo -u postgres psql -c "SELECT version();"

echo "DONE"
