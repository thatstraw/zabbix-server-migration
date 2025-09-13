#!/bin/env bash
set -euo pipefail

# --- CONFIGURABLE VARIABLES ---
BACKUP_ROOT="/backup"
TIMESTAMP="$(date +%Y%m%d_%H%M%S)"

# load environment variables from .env.local file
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

# DB_NAME, DB_USER, REMOTE_USER, REMOTE_HOST, REMOTE_PATH are now sourced from .env.local

# Prompt for DB password securely
read -s -p "Enter Zabbix DB password: " DB_PASS
echo

# Create backup directory if it doesn't exist
sudo mkdir -p "$BACKUP_ROOT"

# --- STEP 1: Backup Zabbix Database ---
echo "Backing up Zabbix database..."
sudo mysqldump -u "$DB_USER" -p"$DB_PASS" --single-transaction --quick --routines --triggers --events "$DB_NAME" \
    | sudo tee "$BACKUP_ROOT/zabbix_${TIMESTAMP}.sql"

# --- STEP 2: Backup Zabbix Configuration ---
echo "Backing up Zabbix configuration files..."
sudo tar czvf "$BACKUP_ROOT/zabbix_conf_${TIMESTAMP}.tar.gz" \
    /etc/zabbix /usr/lib/zabbix /etc/zabbix/web/zabbix.conf.php /etc/zabbix/zabbix_server.conf

# --- STEP 3: Backup SSL/Certbot Files ---
echo "Backing up SSL/Certbot files..."
sudo tar czvf "$BACKUP_ROOT/zabbix_certbot_${TIMESTAMP}.tar.gz" /etc/letsencrypt /etc/ssl

# --- STEP 4: Generate Checksums ---
echo "Generating checksums..."
cd "$BACKUP_ROOT"
sudo sha256sum zabbix_${TIMESTAMP}.sql zabbix_conf_${TIMESTAMP}.tar.gz zabbix_certbot_${TIMESTAMP}.tar.gz > sha256sums_${TIMESTAMP}.txt

# --- STEP 5: Copy Backups to Remote Server ---
echo "Copying backups to remote server..."
rsync -avhP "$BACKUP_ROOT/" "$REMOTE_USER@$REMOTE_HOST:$REMOTE_PATH"

echo "Backup completed successfully."