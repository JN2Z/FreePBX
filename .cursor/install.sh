#!/usr/bin/env bash
#
# Idempotent repository bootstrap for the FreePBX provisioning endpoint.
# Installs PHP (with mysqli) and MariaDB, then seeds the local `provision`
# database so the unmodified index.php provisioning endpoint can run
# end-to-end in development.
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

echo "==> Installing PHP + MariaDB"
sudo apt-get update -qq
sudo apt-get install -y -qq \
  php-cli \
  php-mysql \
  mariadb-server \
  mariadb-client \
  curl

echo "==> Configuring MariaDB to listen on all interfaces (dev)"
# The app connects to a hardcoded DB IP (172.16.0.218). In dev that IP is
# aliased onto loopback (see start.sh), so MariaDB must accept it.
sudo sed -i 's/^bind-address.*/bind-address = 0.0.0.0/' \
  /etc/mysql/mariadb.conf.d/50-server.cnf

echo "==> Starting MariaDB to seed the provisioning schema"
sudo service mariadb start
# Wait for the socket to be ready.
for _ in $(seq 1 30); do
  if sudo mariadb -e "SELECT 1" >/dev/null 2>&1; then break; fi
  sleep 1
done

echo "==> Seeding provision database (idempotent)"
sudo mariadb < "$(dirname "$0")/db/provision-init.sql"

echo "==> Install complete"
