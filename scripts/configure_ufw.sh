#!/usr/bin/env bash
set -euo pipefail

LAN_V4="192.168.1.0/24"
PORTS_TCP_V4=(22 80 8443)
PORTS_UDP_V4=(53)

# Helper: run commands only if available
command_exists() {
  command -v "$1" >/dev/null 2>&1
}

main() {
  if [[ $EUID -ne 0 ]]; then
    echo "[!] Please run as root (use sudo)." >&2
    exit 1
  fi

  echo "[+] Refreshing apt cache and ensuring ufw is installed"
  apt-get update -y
  apt-get install -y ufw

  echo "[+] Resetting existing UFW rules"
  ufw --force reset

  echo "[+] Setting default policies"
  ufw default deny incoming
  ufw default allow outgoing

  echo "[+] Allowing IPv4 LAN access"
  for port in "${PORTS_TCP_V4[@]}"; do
    ufw allow from "$LAN_V4" to any port "$port" proto tcp
  done
  for port in "${PORTS_UDP_V4[@]}"; do
    ufw allow from "$LAN_V4" to any port "$port" proto udp
  done

  echo "[+] Detecting IPv6 prefixes on eth0"
  IPV6_PREFIXES=$(ip -6 addr show dev eth0 scope global | awk '/inet6/ {print $2}') || true
  if [[ -n "$IPV6_PREFIXES" ]]; then
    while IFS= read -r prefix; do
      # Only accept /64 prefixes
      if [[ "$prefix" == */64 ]]; then
        echo "    -> configuring ${prefix}"
        for port in "${PORTS_TCP_V4[@]}"; do
          ufw allow from "$prefix" to any port "$port" proto tcp
        done
        for port in "${PORTS_UDP_V4[@]}"; do
          ufw allow from "$prefix" to any port "$port" proto udp
        done
      else
        echo "    -> skipped $prefix (non-/64)"
      fi
    done <<< "$IPV6_PREFIXES"
  else
    echo "    (no global IPv6 prefixes detected on eth0)"
  fi

  echo "[+] Enabling UFW"
  ufw --force enable

  echo "[+] Final status"
  ufw status verbose
}

main "$@"
