#!/usr/bin/env bash
# Quick health check for the Pi. Prints versions, disk, memory, throttle, and firewall.
# Usage (on the Pi): bash scripts/check_health.sh

set -euo pipefail

echo "=== Pi Health Check $(date '+%Y-%m-%d %H:%M %Z') ==="

echo ""
echo "-- Uptime & Load --"
uptime

echo ""
echo "-- Pi-hole Versions --"
pihole -v 2>/dev/null || echo "(requires pihole)"

echo ""
echo "-- OS & Kernel --"
grep PRETTY_NAME /etc/os-release | cut -d= -f2 | tr -d '"'
uname -r

echo ""
echo "-- Services --"
for svc in pihole-FTL unbound ssh ufw fail2ban; do
  status=$(systemctl is-active "$svc" 2>/dev/null || echo "not-found")
  printf "    %-20s %s\n" "$svc" "$status"
done

echo ""
echo "-- Disk Usage --"
df -h / /boot | column -t

echo ""
echo "-- Memory --"
free -h

echo ""
echo "-- SD Card Throttle (0x0 = healthy) --"
vcgencmd get_throttled 2>/dev/null || echo "(vcgencmd not available)"

echo ""
echo "-- Pending APT Upgrades --"
apt list --upgradable 2>/dev/null | grep -v "^Listing" || echo "  none"

echo ""
echo "-- Fail2ban SSH Bans --"
fail2ban-client status sshd 2>/dev/null | grep -E "banned|failed" || echo "  (fail2ban not running)"

echo ""
echo "-- UFW Rules --"
ufw status verbose 2>/dev/null || echo "  (requires sudo)"
