#!/usr/bin/env bash
#
# Per-boot runtime initialization for the FreePBX provisioning endpoint.
# Brings up MariaDB and aliases the app's hardcoded DB IP onto loopback so
# the unmodified index.php can reach the local database.
set -euo pipefail

DB_IP="172.16.0.218"

echo "==> Aliasing app DB IP ${DB_IP} onto loopback (idempotent)"
if ! ip addr show lo | grep -q "${DB_IP}"; then
  sudo ip addr add "${DB_IP}/32" dev lo
fi

echo "==> Starting MariaDB"
sudo service mariadb start

echo "==> Waiting for MariaDB to accept connections"
for _ in $(seq 1 30); do
  if mariadb -h "${DB_IP}" -u sysop -p'Px9-757!' provision -e "SELECT 1" >/dev/null 2>&1; then
    echo "==> MariaDB ready on ${DB_IP}"
    exit 0
  fi
  sleep 1
done

echo "!! MariaDB did not become ready in time" >&2
exit 1
