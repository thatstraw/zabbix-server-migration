#!/bin/env bash
set -euo pipefail

# --- CONFIGURABLE VARIABLES ---
BACKUP_DIR="/home/webadmin/backup"

# function to check if a file exists
function check_file_exists() {
    if [[ ! -f "$1" ]]; then
        echo "Error: File $1 not found!" >&2
        exit 1
    fi
}


# Load environment variables from .env.local file
ENV_FILE=".env.local"
if [[ -f "$ENV_FILE" ]]; then
    # shellcheck disable=SC1090
    set -a
    source "$ENV_FILE"
    set +a

else
    echo "Error: $ENV_FILE not found. Please create it with required variables."
    exit 1
fi

# --- STEP 1: Install MariaDB ---
echo "Adding MariaDB 11.4 sources..."
curl -LsS https://r.mariadb.com/downloads/mariadb_repo_setup | sudo bash -s -- --mariadb-server-version="mariadb-11.4"

echo "Installing MariaDB..."
sudo apt-get update
sudo apt-get install -y mariadb-server mariadb-client

# --- STEP 2: Install Zabbix ---
echo "Adding Zabbix 7.4 sources..."
wget https://repo.zabbix.com/zabbix/7.4/release/ubuntu/pool/main/z/zabbix-release/zabbix-release_latest_7.4+ubuntu24.04_all.deb
sudo dpkg -i zabbix-release_latest_7.4+ubuntu24.04_all.deb

echo "Updating system..."
sudo apt-get update

echo "Installing Zabbix packages..."
sudo apt-get install -y zabbix-server-mysql zabbix-frontend-php zabbix-apache-conf zabbix-sql-scripts zabbix-agent

# --- STEP 3: Secure MariaDB ---
echo "Running mysql_secure_installation (manual step recommended)"
mysql_secure_installation

# --- STEP 4: Setup Zabbix Database/User ---
echo "Setting up Zabbix database and user..."
mysql -uroot -p"${MYSQL_ROOT_PASS}" <<EOF
CREATE DATABASE IF NOT EXISTS ${ZABBIX_DB} CHARACTER SET utf8mb4 COLLATE utf8mb4_bin;
CREATE USER IF NOT EXISTS '${ZABBIX_USER}'@'localhost' IDENTIFIED BY '${ZABBIX_DB_PASS}';
GRANT ALL PRIVILEGES ON ${ZABBIX_DB}.* TO '${ZABBIX_USER}'@'localhost';
SET GLOBAL log_bin_trust_function_creators = 1;
FLUSH PRIVILEGES;
EOF

# --- STEP 5: Restore Zabbix Data ---
echo "Restoring Zabbix database..."
check_file_exists "${BACKUP_DIR}/zabbix_7.4.sql"
mysql -u${ZABBIX_USER} -p"${ZABBIX_DB_PASS}" ${ZABBIX_DB} < "${BACKUP_DIR}/zabbix_7.4.sql"

echo "Restoring Zabbix configuration files..."
check_file_exists "${BACKUP_DIR}/zabbix_config.tar.gz"
sudo tar xzvf "${BACKUP_DIR}/zabbix_config.tar.gz" -C /

check_file_exists "${BACKUP_DIR}/zabbix_certbot.tar.gz"
sudo tar xzvf "${BACKUP_DIR}/zabbix_certbot.tar.gz" -C /

# Fix permissions for Zabbix scripts
echo "Fixing permissions for Zabbix scripts..."

sudo chown -R zabbix:zabbix /usr/lib/zabbix/alertscripts /usr/lib/zabbix/externalscripts

# --- STEP 6: Disable log_bin_trust_function_creators ---
echo "Disabling log_bin_trust_function_creators..."
mysql -uroot -p"${MYSQL_ROOT_PASS}" <<EOF
SET GLOBAL log_bin_trust_function_creators = 0;
EOF

# --- STEP 7: Restart Services ---
echo "Restarting Zabbix and related services..."
sudo systemctl restart zabbix-server zabbix-agent apache2

echo "Zabbix migration import completed successfully."