#!/usr/bin/env bash
# Run all Pi maintenance updates: OS packages, Pi-hole, and gravity.
# Usage (on the Pi): sudo bash scripts/update.sh

set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "[!] Please run as root (use sudo)." >&2
  exit 1
fi

echo "[+] Updating OS packages"
apt update -y
apt upgrade -y
apt autoremove -y

echo "[+] Updating Pi-hole"
pihole -up

echo "[+] Updating gravity blocklists"
pihole -g

echo "[+] Checking service health"
for svc in pihole-FTL unbound ssh ufw fail2ban; do
  status=$(systemctl is-active "$svc" 2>/dev/null || echo "not-found")
  printf "    %-20s %s\n" "$svc" "$status"
done

echo "[✓] Update complete. Run 'scripts/check_health.sh' for a full status report."
