#!/usr/bin/env bash
set -Eeuo pipefail

USERNAME="${1:-$USER}"
PASSWORD="${2:-devpass@123}"

echo "=== PostgreSQL ==="

sudo -u postgres psql -c "
ALTER USER postgres
WITH PASSWORD '${PASSWORD}';
"

if sudo -u postgres psql -tAc \
"SELECT 1 FROM pg_roles WHERE rolname='${USERNAME}'" \
| grep -q 1; then

    echo "Updating PostgreSQL user..."

    sudo -u postgres psql -c "
    ALTER ROLE ${USERNAME}
    WITH LOGIN
    SUPERUSER
    CREATEDB
    CREATEROLE
    PASSWORD '${PASSWORD}';
    "

else

    echo "Creating PostgreSQL user..."

    sudo -u postgres psql -c "
    CREATE ROLE ${USERNAME}
    WITH LOGIN
    SUPERUSER
    CREATEDB
    CREATEROLE
    PASSWORD '${PASSWORD}';
    "

fi

echo "=== MariaDB ==="

sudo mariadb <<EOF
CREATE USER IF NOT EXISTS '${USERNAME}'@'localhost'
IDENTIFIED BY '${PASSWORD}';

ALTER USER '${USERNAME}'@'localhost'
IDENTIFIED BY '${PASSWORD}';

GRANT ALL PRIVILEGES ON *.* TO '${USERNAME}'@'localhost'
WITH GRANT OPTION;

FLUSH PRIVILEGES;
EOF

echo "DONE"
