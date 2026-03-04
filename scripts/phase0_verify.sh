#!/usr/bin/env bash
# Verify Phase 0 completion for the Pi

set -e

PI_USER=admin
PI_HOST=192.168.1.5
SSH_KEY=~/.ssh/id_rsa_pi

echo "=== Phase 0 Verification ==="

# 1. Verify hostname
HOSTNAME=$(ssh -i "$SSH_KEY" "$PI_USER@$PI_HOST" 'hostname')
echo "Hostname: $HOSTNAME"
if [[ "$HOSTNAME" != "pi" ]]; then
  echo "❌ Hostname mismatch"
else
  echo "✅ Hostname OK"
fi

# 2. Verify static IP
IP=$(ssh -i "$SSH_KEY" "$PI_USER@$PI_HOST" "ip -4 addr show eth0 | grep -oP '(?<=inet ).*(?=/)'")
echo "IP address: $IP"
if [[ "$IP" == "192.168.1.5" ]]; then
  echo "✅ Static IP OK"
else
  echo "❌ Static IP mismatch"
fi

# 3. Verify Debian codename
CODENAME=$(ssh -i "$SSH_KEY" "$PI_USER@$PI_HOST" 'lsb_release -cs')
echo "Debian codename: $CODENAME"
if [[ "$CODENAME" == "bookworm" ]]; then
  echo "✅ Bookworm OK"
else
  echo "❌ Not bookworm"
fi

# 4. Verify apt is up‑to‑date (no pending upgrades)
UPGRADABLE=$(ssh -i "$SSH_KEY" "$PI_USER@$PI_HOST" "apt list --upgradable 2>/dev/null | wc -l")
echo "Upgradable packages (including header line): $UPGRADABLE"
if [[ "$UPGRADABLE" -le 1 ]]; then
  echo "✅ No pending upgrades"
else
  echo "❌ Pending upgrades exist"
fi

# 5. Verify SSH connectivity (simple command)
ssh -i "$SSH_KEY" "$PI_USER@$PI_HOST" 'echo "SSH OK"'
if [[ $? -eq 0 ]]; then
  echo "✅ SSH OK"
else
  echo "❌ SSH failure"
fi

echo "=== Done ==="
