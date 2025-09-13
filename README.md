# Zabbix Server Migration Scripts

This project provides scripts to safely backup and restore a Zabbix server, including database, configuration, and SSL certificates.

## Files
- `backup-data.sh` (in `backup/`): Backs up Zabbix data and configuration, then transfers to a remote server.
- `import-data.sh`: Restores Zabbix data and configuration on the new server.
- `.env.local`: Stores environment variables for backup configuration.

## Usage

### 1. Configure Environment Variables
Edit `.env.local` in the main directory to set your backup paths, database credentials, and remote server details.

```
BACKUP_ROOT="/backup"
DB_NAME="zabbix"
DB_USER="zabbix"
REMOTE_USER="admin"
REMOTE_HOST="NEW_IP"   # Change to your new server IP
REMOTE_PATH="~/backup/"
```

### 2. Run the Backup Script

```bash
cd backup
source ../.env.local
bash backup-data.sh
```
You will be prompted for the database password.

### 3. Transfer Backups
The backup script automatically transfers files to the remote server using `rsync`.

### 4. Run the Import Script on the New Server

```bash
bash import-data.sh
```
Follow the prompts and ensure you update any variables as needed.

## Notes
- Always review scripts before running, especially on production systems.
- Ensure you have SSH access to the remote server for backup transfer.
- For security, avoid hardcoding passwords in scripts. Use environment variables or prompts.
- Test the migration in a staging environment before applying to production.

## License
MIT
