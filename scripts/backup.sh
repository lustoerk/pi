#!/usr/bin/env bash
# Rsync Pi-hole config files to local Mac backup directory.
# Usage (from your Mac): bash scripts/backup.sh
# Requires: ssh key access to admin@192.168.1.5
#
# Note: Pi-hole v6 removed the teleporter CLI. This script backs up key config
# files directly via rsync. macOS ships rsync 2.6.9, which does not support
# multiple remote sources in one call, so directories are synced separately.

set -euo pipefail

PI_HOST="admin@192.168.1.5"
LOCAL_BACKUP_DIR="$HOME/backups/pi"

echo "[+] Syncing Pi-hole config to $LOCAL_BACKUP_DIR"
mkdir -p "$LOCAL_BACKUP_DIR"
rsync -avz --progress \
  --exclude='gravity.db' --exclude='gravity_old.db' \
  --exclude='pihole-FTL.db' --exclude='pihole-FTL.db-shm' \
  --exclude='pihole-FTL.db-wal' --exclude='macvendor.db' \
  --exclude='tls.pem' --exclude='tls.crt' --exclude='tls_ca.crt' \
  --exclude='logrotate' \
  "$PI_HOST:/etc/pihole/" "$LOCAL_BACKUP_DIR/pihole/"

echo "[+] Syncing Unbound config"
rsync -avz --progress \
  "$PI_HOST:/etc/unbound/unbound.conf.d/pi-hole.conf" \
  "$LOCAL_BACKUP_DIR/"

echo "[✓] Backup complete: $LOCAL_BACKUP_DIR"
echo "    Run 'ls -lh $LOCAL_BACKUP_DIR/pihole/' to verify."
