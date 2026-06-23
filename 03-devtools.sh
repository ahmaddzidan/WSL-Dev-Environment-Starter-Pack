#!/usr/bin/env bash
set -Eeuo pipefail

echo "=== PHP 8.3 ==="

PHP83=(
php8.3-cli
php8.3-fpm
php8.3-common
php8.3-bcmath
php8.3-bz2
php8.3-curl
php8.3-gd
php8.3-imagick
php8.3-intl
php8.3-mbstring
php8.3-mysql
php8.3-pgsql
php8.3-redis
php8.3-soap
php8.3-sqlite3
php8.3-xml
php8.3-zip
php8.3-opcache
)

sudo apt install -y "${PHP83[@]}"

echo "=== PHP 8.4 ==="

PHP84=(
php8.4-cli
php8.4-fpm
php8.4-common
php8.4-bcmath
php8.4-bz2
php8.4-curl
php8.4-gd
php8.4-imagick
php8.4-intl
php8.4-mbstring
php8.4-mysql
php8.4-pgsql
php8.4-redis
php8.4-soap
php8.4-sqlite3
php8.4-xml
php8.4-zip
php8.4-opcache
)

sudo apt install -y "${PHP84[@]}"

if ! command -v composer >/dev/null; then
cd /tmp

php -r "copy('https://getcomposer.org/installer','composer-setup.php');"

php composer-setup.php

sudo mv composer.phar /usr/local/bin/composer

rm composer-setup.php
fi

if [ ! -d "$HOME/.nvm" ]; then
curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.3/install.sh | bash
fi

export NVM_DIR="$HOME/.nvm"
source "$NVM_DIR/nvm.sh"

nvm install 22
nvm install 24

nvm alias default 22

npm install -g pnpm yarn

composer global require laravel/installer

echo "DONE"
