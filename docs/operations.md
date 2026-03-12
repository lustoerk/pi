# Operations Guide

_Last updated: 2026-03-12_

This document describes every tool running on the Pi, what it does, where its config lives,
and how to operate and troubleshoot it. For disaster recovery, see `DISASTER_RECOVERY.md`.

---

## Table of Contents

- [Architecture Overview](#architecture-overview)
- [DNS Stack](#dns-stack)
  - [Pi-hole](#pi-hole)
  - [Unbound](#unbound)
- [Security Stack](#security-stack)
  - [Fail2ban](#fail2ban)
  - [UFW Firewall](#ufw-firewall)
  - [SSH Hardening](#ssh-hardening)
  - [Unattended Upgrades](#unattended-upgrades)
- [Operational Tooling](#operational-tooling)
  - [Log2RAM](#log2ram)
  - [Maintenance Timer](#maintenance-timer)
  - [Failure Notifications (ntfy.sh)](#failure-notifications-ntfysh)
- [Monitoring Stack](#monitoring-stack)
  - [Architecture](#monitoring-architecture)
  - [Uptime Kuma](#uptime-kuma)
  - [Prometheus](#prometheus)
  - [Grafana](#grafana)
  - [Pi-hole Exporter](#pi-hole-exporter)
- [Scripts](#scripts)
- [Ansible Management](#ansible-management)
- [Troubleshooting](#troubleshooting)

---

## Architecture Overview

```
LAN devices ──DNS (53)──→ Pi-hole ──→ Unbound (:5335) ──→ Root DNS servers
                            │
                            ├── blocks ads via gravity.db (1.7M+ domains)
                            └── web UI on :80/:443 (mkcert TLS)

Pi-hole ──API──→ pihole-exporter (:9617) ──scrape──→ Prometheus (:9090) ──query──→ Grafana (:3000)

Uptime Kuma (:3001) ──polls──→ Pi-hole, DNS, internet ──alert──→ ntfy.sh → phone

systemd OnFailure ──→ notify-failure@.service ──→ ntfy.sh → phone
```

All services are native (no Docker). All configuration is managed by Ansible — run
`ansible-playbook ansible/site.yml` to converge to desired state.

---

## DNS Stack

### Pi-hole

**Purpose:** Network-wide ad blocker. Intercepts DNS queries from all LAN devices, checks
them against a blocklist database (gravity), and returns `0.0.0.0` for blocked domains.
Legitimate queries are forwarded to Unbound.

| Property | Value |
|----------|-------|
| Service | `pihole-FTL.service` |
| Ports | 53 (DNS), 80 (HTTP→redirect), 443 (HTTPS web UI) |
| Web UI | `https://pi.hole/admin` or `https://192.168.1.5/admin` |
| Config | `/etc/pihole/pihole.toml` |
| Blocklist DB | `/etc/pihole/gravity.db` |
| Upstream DNS | `127.0.0.1#5335` and `::1#5335` (Unbound) |
| TLS cert | `/etc/pihole/tls.pem` — mkcert-issued, valid until Jun 2028 |
| Ansible role | `ansible/roles/pihole/` |

**Key configuration in `pihole.toml`:**
- `dns.upstreams` — points to Unbound on localhost:5335
- `dns.dnssec` — enabled (Unbound validates, Pi-hole passes through)
- `dns.domain` — set to `hole` (local domain)
- `webserver.tls.cert` — path to mkcert certificate
- DHCP is **disabled** — the FritzBox at 192.168.1.1 handles DHCP

**Common operations:**

```bash
pihole status                # Check if blocking is active
pihole -g                    # Update gravity (re-download blocklists)
pihole -up                   # Update Pi-hole itself
pihole -t                    # Tail the live query log
pihole -q example.com        # Check if a domain is blocked and by which list
```

**Blocklist management:**
- **Web UI** → Adlists: add/remove blocklist URLs, then run `pihole -g`
- **Web UI** → Regex filter: add pattern-based blocking rules
- Current stats: 29 adlists, 1,726,399 domains, 17 regex filters

**mkcert TLS is not managed by Ansible.** On a rebuild, re-run the mkcert steps
manually (see `history/phase-2-core-dns/P2-02-mkcert-tls.md`).

---

### Unbound

**Purpose:** Recursive DNS resolver. Instead of forwarding queries to Google (8.8.8.8) or
Cloudflare (1.1.1.1), Unbound resolves them by querying root nameservers directly, walking
the DNS hierarchy. This improves privacy (no third-party sees all your queries) and provides
DNSSEC validation.

| Property | Value |
|----------|-------|
| Service | `unbound.service` |
| Port | 5335 (localhost only) |
| Config | `/etc/unbound/unbound.conf.d/pi-hole.conf` |
| Trust anchor | `/var/lib/unbound/root.key` (managed by systemd helpers) |
| Ansible role | `ansible/roles/unbound/` |

**Key configuration:**
- `interface: 127.0.0.1` / `::1` — only accessible from localhost (Pi-hole connects here)
- `port: 5335` — non-standard port to avoid conflict with Pi-hole on 53
- `harden-glue: yes` / `harden-dnssec-stripped: yes` — DNSSEC hardening
- `edns-buffer-size: 1232` — safe for all networks per DNS flag day recommendations
- `prefetch: yes` — refreshes popular entries before they expire
- `private-address` blocks — prevents DNS rebinding attacks for RFC1918 ranges

**Test Unbound directly (bypassing Pi-hole):**

```bash
dig google.com @127.0.0.1 -p 5335 +short   # Should return an IP
dig google.com @127.0.0.1 -p 5335 +dnssec   # Should show 'ad' flag (authenticated data)
```

**Restart:** `sudo systemctl restart unbound`

**When to touch Unbound config:** Almost never. The default config is production-ready.
Only change if you're adding custom forward zones or changing DNSSEC behavior.

---

## Security Stack

### Fail2ban

**Purpose:** Intrusion prevention. Monitors the SSH authentication log and automatically
bans IP addresses after repeated failed login attempts.

| Property | Value |
|----------|-------|
| Service | `fail2ban.service` |
| Config | `/etc/fail2ban/jail.local` |
| Ansible role | `ansible/roles/security/` |

**Current jail settings (SSH):**
- `maxretry: 3` — ban after 3 failed attempts
- `findtime: 600` — within a 10-minute window
- `bantime: 3600` — ban for 1 hour

**Common operations:**

```bash
sudo fail2ban-client status sshd              # Show jail status, banned IPs, failure count
sudo fail2ban-client set sshd unbanip 1.2.3.4 # Manually unban an IP
sudo fail2ban-client set sshd banip 1.2.3.4   # Manually ban an IP
```

**Tuning:** Update the Ansible template at `ansible/roles/security/templates/jail.local.j2`
and re-run the playbook.

---

### UFW Firewall

**Purpose:** Host-based firewall. Default policy denies all inbound traffic and allows
outbound. Specific ports are opened only for the LAN subnet (`192.168.1.0/24`).

| Property | Value |
|----------|-------|
| Service | `ufw.service` |
| Config | `/etc/ufw/` (managed by `ufw` CLI) |
| Ansible role | `ansible/roles/security/` |

**Current rules (LAN only — `192.168.1.0/24`):**

| Port | Proto | Purpose |
|------|-------|---------|
| 22 | TCP | SSH |
| 53 | TCP/UDP | DNS (Pi-hole) |
| 80 | TCP | HTTP (Pi-hole redirect) |
| 443 | TCP | HTTPS (Pi-hole web UI) |
| 3000 | TCP | Grafana |
| 3001 | TCP | Uptime Kuma |

**Common operations:**

```bash
sudo ufw status verbose          # Show all rules and default policies
sudo ufw allow from 192.168.1.0/24 to any port 8080 proto tcp  # Add a rule
sudo ufw delete allow from 192.168.1.0/24 to any port 8080 proto tcp  # Remove a rule
sudo ufw reload                  # Reload after changes
```

**Ansible-managed.** Do not edit rules manually — update the security role and re-run
the playbook. The monitoring role also adds rules for ports 3000 and 3001.

---

### SSH Hardening

**Purpose:** Locks down SSH to key-based authentication only. Prevents brute-force and
password-guessing attacks.

| Property | Value |
|----------|-------|
| Config | `/etc/ssh/sshd_config.d/99-hardening.conf` |
| Ansible template | `ansible/roles/security/templates/99-hardening.conf.j2` |

**Key settings:**
- `PasswordAuthentication no` — key-based only
- `PermitRootLogin no` — root cannot SSH in
- `AllowUsers admin` — only the `admin` user can connect
- `MaxAuthTries 3`

**Verify:** `sudo sshd -T | grep passwordauthentication` → `passwordauthentication no`

**CRITICAL:** Always keep a second SSH session open when modifying SSH config. If you
lock yourself out, physical access to the Pi is required.

---

### Unattended Upgrades

**Purpose:** Automatically installs Debian security patches. Only security updates are
applied — never full distribution upgrades.

| Property | Value |
|----------|-------|
| Package | `unattended-upgrades` |
| Config | `/etc/apt/apt.conf.d/51pi-security` |
| Auto-check | `/etc/apt/apt.conf.d/20auto-upgrades` |
| Ansible role | `ansible/roles/security/` |

**Scope:** Debian-security and Raspbian security origins only. No third-party repo updates.

**Verify:**

```bash
cat /etc/apt/apt.conf.d/51pi-security   # Should show two Origins-Pattern entries
sudo unattended-upgrade --dry-run       # Preview pending security updates
```

---

## Operational Tooling

### Log2RAM

**Purpose:** Mounts `/var/log` as a tmpfs (RAM disk) to reduce SD card write wear.
Logs are synced to disk periodically and on shutdown.

| Property | Value |
|----------|-------|
| Service | `log2ram.service` |
| Config | `/etc/log2ram.conf` |
| Size | 128 MB |
| Ansible role | `ansible/roles/security/` |

**Verify:**

```bash
findmnt /var/log     # Should show tmpfs
df -h /var/log       # Should show ~128M
```

**Journald is capped at 50M** (`/etc/systemd/journald.conf.d/size-limit.conf`) to prevent
the log tmpfs from overflowing.

---

### Maintenance Timer

**Purpose:** Automated monthly maintenance — runs OS updates, Pi-hole gravity refresh,
and Pi-hole version updates.

| Property | Value |
|----------|-------|
| Service | `pi-maintenance.service` |
| Timer | `pi-maintenance.timer` |
| Schedule | First Sunday of each month at 03:00 (±30 min jitter) |
| Ansible role | `ansible/roles/security/` |

**What it runs:**

```bash
apt-get update && apt-get upgrade -y --force-confold && pihole -g && pihole -up
```

**Common operations:**

```bash
systemctl status pi-maintenance.timer    # Check next scheduled run
systemctl list-timers pi-maintenance*    # Show timer details
journalctl -u pi-maintenance.service     # View last run output
sudo systemctl start pi-maintenance      # Trigger manually
```

**On failure:** The service has `OnFailure=notify-failure@pi-maintenance.service` which
sends an ntfy.sh notification.

---

### Failure Notifications (ntfy.sh)

**Purpose:** Sends push notifications to your phone when critical services fail.

| Property | Value |
|----------|-------|
| Service template | `notify-failure@.service` |
| Topic | `YOUR_NTFY_TOPIC` (on ntfy.sh) |
| Ansible role | `ansible/roles/security/` |

**How it works:**
- Critical services (`pihole-FTL`, `unbound`) have `OnFailure=notify-failure@%n.service`
  configured via systemd drop-in files
- When a service crashes, systemd starts the notify-failure template unit
- The template unit sends a `curl` POST to `ntfy.sh` with the failed service name

**Drop-in locations on Pi:**
- `/etc/systemd/system/pihole-FTL.service.d/notify.conf`
- `/etc/systemd/system/unbound.service.d/notify.conf`

**Test:** `curl -d "Test notification" https://ntfy.sh/YOUR_NTFY_TOPIC`

---

## Monitoring Stack

### Architecture {#monitoring-architecture}

```
Pi-hole ──API──→ pihole-exporter (:9617)
                        │
                    Prometheus (:9090) ←── scrapes every 15s
                        │
                    Grafana (:3000) ←── queries Prometheus

Uptime Kuma (:3001) ──polls──→ Pi-hole, DNS, internet endpoints
                        │
                    ntfy.sh ──→ phone (on downtime)
```

All monitoring services run as native systemd units. Ansible role: `ansible/roles/monitoring/`.

---

### Uptime Kuma

**Purpose:** Uptime monitoring dashboard. Polls endpoints and sends alerts via ntfy.sh
when services go down.

| Property | Value |
|----------|-------|
| Service | `uptime-kuma.service` |
| Port | 3001 |
| URL | `http://192.168.1.5:3001` |
| Install path | `/opt/uptime-kuma` |
| Runs as | `uptimekuma` system user |
| Runtime | Node.js 20.x |
| Ansible role | `ansible/roles/monitoring/` |

**Common operations:**

```bash
sudo systemctl status uptime-kuma      # Check status
sudo systemctl restart uptime-kuma     # Restart
journalctl -u uptime-kuma -f           # Tail logs
```

**First-run setup (one-time):** Go to `http://192.168.1.5:3001`, create an admin account,
add monitors for DNS, Pi-hole UI, and internet connectivity, then configure the ntfy.sh
notification channel for alerts.

**Configuration is done via the web UI** — monitors, notifications, and status pages are
stored in `/opt/uptime-kuma/data/kuma.db`.

---

### Prometheus

**Purpose:** Time-series metrics store. Scrapes pihole-exporter and node metrics, stores
them for Grafana to query.

| Property | Value |
|----------|-------|
| Service | `prometheus.service` |
| Port | 9090 |
| URL | `http://192.168.1.5:9090` |
| Config | `/etc/prometheus/prometheus.yml` |
| Ansible role | `ansible/roles/monitoring/` |

**Scrape targets:**
- `localhost:9617` — pihole-exporter (Pi-hole stats)
- `localhost:9090` — Prometheus self-metrics

**Common operations:**

```bash
sudo systemctl status prometheus         # Check status
curl -s http://localhost:9090/-/healthy   # Health check
curl -s http://localhost:9090/api/v1/targets | python3 -m json.tool  # List targets
```

---

### Grafana

**Purpose:** Visualization dashboards. Queries Prometheus for Pi-hole metrics and displays
them in graphs and panels.

| Property | Value |
|----------|-------|
| Service | `grafana-server.service` |
| Port | 3000 |
| URL | `http://192.168.1.5:3000` |
| Config | `/etc/grafana/grafana.ini` |
| Ansible role | `ansible/roles/monitoring/` |

**Default login:** `admin` / `admin` (change on first login).

**Data source:** Prometheus at `http://localhost:9090` — configure via Grafana UI.

**Common operations:**

```bash
sudo systemctl status grafana-server    # Check status
sudo systemctl restart grafana-server   # Restart
journalctl -u grafana-server -f         # Tail logs
```

---

### Pi-hole Exporter

**Purpose:** Exposes Pi-hole stats as Prometheus metrics. Queries the Pi-hole API and
serves metrics in Prometheus format.

| Property | Value |
|----------|-------|
| Service | `pihole-exporter.service` |
| Port | 9617 |
| Binary | `/usr/local/bin/pihole_exporter` |
| Env file | `/etc/pihole-exporter.env` |
| Ansible role | `ansible/roles/monitoring/` |

**Key environment variables (in `/etc/pihole-exporter.env`):**
- `PIHOLE_HOSTNAME` — Pi-hole address (HTTPS)
- `PIHOLE_API_TOKEN` — API password for Pi-hole v6
- TLS verification is skipped (mkcert self-signed cert)

**Verify:** `curl -s http://localhost:9617/metrics | head -20`

---

## Scripts

All scripts live in `scripts/` in this repo and are deployed to `/home/admin/pi/scripts/`
on the Pi via Ansible.

**Running `check_health.sh` remotely (no SSH needed):**

```bash
ansible raspberrypi -i ansible/inventory.yml -m script -a scripts/check_health.sh --become
```

| Script | Where | Purpose |
|--------|-------|---------|
| `backup.sh` | Mac | Rsync Pi-hole and Unbound config to `~/backups/pi/` |
| `check_health.sh` | Mac (via Ansible) | Print versions, disk, memory, services, SD health, bans |
| `notify-failure@.service` | Pi (systemd) | Template unit that sends ntfy.sh alerts on service failure |
| `pi-maintenance.service` | Pi (systemd) | Monthly maintenance service (apt + pihole updates) |
| `pi-maintenance.timer` | Pi (systemd) | Timer: first Sunday of month at 03:00 |
| `pi-notify.env` | Pi | Environment variables for notification scripts |
| `pihole-FTL-notify.conf` | Pi (drop-in) | OnFailure drop-in for pihole-FTL service |
| `unbound-notify.conf` | Pi (drop-in) | OnFailure drop-in for unbound service |

---

## Ansible Management

All infrastructure is managed by Ansible. The playbook is idempotent — running it
multiple times produces `changed=0`.

| Path | Purpose |
|------|---------|
| `ansible/inventory.yml` | Pi host definition (`192.168.1.5`) |
| `ansible/site.yml` | Main playbook — imports all roles |
| `ansible/group_vars/pi/vars.yml` | Pi-specific variables (subnet, API keys) |
| `ansible/roles/pihole/` | Pi-hole config (`pihole.toml`) |
| `ansible/roles/unbound/` | Unbound config (`pi-hole.conf`) |
| `ansible/roles/security/` | SSH, Fail2ban, UFW, Log2RAM, scripts, notifications, maintenance |
| `ansible/roles/monitoring/` | Uptime Kuma, Prometheus, Grafana, pihole-exporter |

**Common commands:**

```bash
# Dry-run (preview changes, make none)
ansible-playbook ansible/site.yml --check --diff

# Apply changes
ansible-playbook ansible/site.yml

# Idempotency check (second run should show changed=0)
ansible-playbook ansible/site.yml
```

---

## Troubleshooting

### DNS not resolving

1. `systemctl is-active pihole-FTL unbound` — both must be `active`
2. `dig google.com @127.0.0.1 -p 5335 +short` — test Unbound directly
3. `dig google.com @192.168.1.5 +short` — test Pi-hole
4. If Unbound is down: `sudo systemctl restart unbound && journalctl -u unbound -n 20`
5. If Pi-hole is down: `sudo systemctl restart pihole-FTL && journalctl -u pihole-FTL -n 20`

### Locked out of SSH

1. Physical access required — connect monitor + keyboard to the Pi
2. Login as `admin` locally
3. Check `/etc/ssh/sshd_config.d/99-hardening.conf` for `AllowUsers`
4. Verify your SSH key is in `~admin/.ssh/authorized_keys`
5. `sudo systemctl restart sshd`

### Monitoring service down

1. Check all services: `systemctl is-active uptime-kuma pihole-exporter prometheus grafana-server`
2. View logs: `journalctl -u <service-name> -n 50`
3. Restart: `sudo systemctl restart <service-name>`
4. If Uptime Kuma won't start: check Node.js is installed (`node --version`)
5. If pihole-exporter won't start: verify `/etc/pihole-exporter.env` has correct API token

### SD card degradation

1. Run `ansible raspberrypi -i ansible/inventory.yml -m script -a scripts/check_health.sh --become` — check the SD Card Health section
2. `dmesg | grep -i "mmcblk\|mmc0" | grep -i "error\|fail"` — kernel-level errors
3. `vcgencmd get_throttled` — `0x0` is healthy, anything else indicates power/thermal issues
4. If errors appear: plan SSD migration (see `POSTPONED.md`, P8-02)

### Service failed and ntfy.sh notification received

1. Check which service failed: `systemctl --failed`
2. View failure logs: `journalctl -u <failed-service> -n 50`
3. Restart: `sudo systemctl restart <service-name>`
4. If it keeps failing, check disk space (`df -h /`) and memory (`free -h`)
