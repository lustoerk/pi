# Uptime Kuma — Self-Hosted Monitoring Dashboard

> **Phase:** 6 | **Task:** 00 | **ID:** P6-00 | **Effort:** medium | **Risk:** low

## Goal

Install Uptime Kuma on the Pi to monitor DNS resolution, Pi-hole web UI reachability, and
external internet connectivity — with push notifications when a monitor goes down.

## Prerequisites

- [ ] P3-03 — ntfy.sh notification infrastructure should be in place (reuse the topic for alerts).

## Context

Uptime Kuma is a self-hosted monitoring tool (Node.js) that provides a web dashboard and
sends alerts when services go down. It is installed without Docker using a standalone Node.js
process managed by a systemd service. It runs on port 3001 (HTTP, LAN-only). Monitors to
configure: DNS query to `192.168.1.5`, Pi-hole admin HTTPS, and a TCP/HTTP check to an
external host. Uptime Kuma stores its data in a local SQLite database at
`~/.config/uptime-kuma/kuma.db`.

**Port used:** `3001` — add to UFW rules in this task.

## Steps

### Step 1 — Run backup before making changes

**Where:** Mac

```bash
bash ~/Git/pi/scripts/backup.sh
```

**Expected output:**
```
[✓] Backup complete: /Users/<you>/backups/pi
```

---

### Step 2 — Install Node.js (LTS) on the Pi

**Where:** Pi

```bash
node --version 2>/dev/null || echo "not installed"
```

If Node.js is not installed or version is below 18:

```bash
curl -fsSL https://deb.nodesource.com/setup_20.x | sudo -E bash -
sudo apt install nodejs -y
node --version
```

**Expected output:**
```
v20.x.x
```

**Notes:** Uptime Kuma requires Node.js ≥18. The NodeSource script adds a signed apt
repository — it is the official recommended method for Debian.

---

### Step 3 — Create a dedicated system user for Uptime Kuma

**Where:** Pi

```bash
sudo useradd --system --no-create-home --shell /usr/sbin/nologin uptimekuma
sudo mkdir -p /opt/uptime-kuma
sudo chown uptimekuma:uptimekuma /opt/uptime-kuma
```

**Expected output:** (none — silent on success)

---

### Step 4 — Install Uptime Kuma

**Where:** Pi

```bash
cd /opt/uptime-kuma
sudo -u uptimekuma git clone https://github.com/louislam/uptime-kuma.git .
sudo -u uptimekuma npm install --production
```

**Expected output:**
```
...
added XXX packages in Xs
```

**Notes:** This clones the latest stable release from GitHub. The `--production` flag skips
dev dependencies. Installation takes 3–5 minutes on a Pi 4.

---

### Step 5 — Create the systemd service

**Where:** Pi

```bash
sudo tee /etc/systemd/system/uptime-kuma.service > /dev/null << 'EOF'
[Unit]
Description=Uptime Kuma — self-hosted monitoring
After=network-online.target

[Service]
Type=simple
User=uptimekuma
WorkingDirectory=/opt/uptime-kuma
ExecStart=/usr/bin/node server/server.js
Restart=on-failure
RestartSec=5
Environment=NODE_ENV=production

[Install]
WantedBy=multi-user.target
EOF
```

---

### Step 6 — Open port 3001 in UFW (LAN only)

**Where:** Pi

```bash
sudo ufw allow from 192.168.1.0/24 to any port 3001 proto tcp comment "Uptime Kuma"
sudo ufw status numbered | grep 3001
```

**Expected output:**
```
...  ALLOW IN    192.168.1.0/24            # Uptime Kuma
```

---

### Step 7 — Enable and start Uptime Kuma

**Where:** Pi

```bash
sudo systemctl daemon-reload
sudo systemctl enable --now uptime-kuma
sudo systemctl status uptime-kuma
```

**Expected output:**
```
● uptime-kuma.service - Uptime Kuma — self-hosted monitoring
   Loaded: loaded (/etc/systemd/system/uptime-kuma.service; enabled; ...)
   Active: active (running) since ...
```

---

### Step 8 — Complete first-run setup in the web UI

**Where:** Browser (Mac)

Navigate to `http://192.168.1.5:3001`.

1. Create an admin username and password on the first-run screen.
2. Add the following monitors:

**Monitor 1 — DNS resolution**
- Type: DNS
- Hostname: `google.com`
- Resolver Server: `192.168.1.5`
- Port: `53`
- Resolve Type: `A`
- Heartbeat interval: 60s

**Monitor 2 — Pi-hole web UI**
- Type: HTTPS
- URL: `https://192.168.1.5/admin`
- Heartbeat interval: 60s
- Ignore TLS error: enabled (self-signed cert)

**Monitor 3 — Internet connectivity**
- Type: HTTP(s)
- URL: `https://1.1.1.1`
- Heartbeat interval: 120s

---

### Step 9 — Configure ntfy.sh notifications

**Where:** Uptime Kuma web UI

1. Settings → Notifications → **Add notification**
2. Type: **ntfy**
3. ntfy Server URL: `https://ntfy.sh`
4. Topic: your topic (e.g., `pi-alerts-xk7m3q`)
5. Priority: High
6. Save, then click **Test** — verify notification arrives on phone.
7. Assign this notification to each monitor.

---

### Step 10 — Verify services are still healthy

**Where:** Pi

```bash
systemctl is-active pihole-FTL unbound ssh ufw fail2ban uptime-kuma
```

**Expected output:**
```
active
active
active
active
active
active
```

## Verification Checklist

- [ ] `systemctl is-active uptime-kuma` → `active`
- [ ] `http://192.168.1.5:3001` loads the Uptime Kuma dashboard
- [ ] DNS monitor shows green (UP) within 2 minutes
- [ ] Pi-hole web UI monitor shows green (UP) within 2 minutes
- [ ] Internet connectivity monitor shows green (UP) within 2 minutes
- [ ] Test notification via Settings → Notifications → Test → notification received on phone
- [ ] `sudo ufw status` shows port 3001 open for LAN
- [ ] `systemctl is-active pihole-FTL unbound ssh ufw fail2ban` → all `active`

## Rollback

```bash
# On Pi:
sudo systemctl disable --now uptime-kuma
sudo rm /etc/systemd/system/uptime-kuma.service
sudo systemctl daemon-reload
sudo ufw delete allow from 192.168.1.0/24 to any port 3001 proto tcp
sudo rm -rf /opt/uptime-kuma
sudo userdel uptimekuma
```

## Ansible Integration

**Should this become a role/task?** Yes — create `roles/monitoring/tasks/main.yml`.
Tasks to add: NodeSource repo, nodejs package, uptimekuma user, git clone, npm install,
systemd service file, UFW rule. Parameterize: `uptime_kuma_port: 3001`,
`uptime_kuma_version: latest`.

## Files Modified

| File | Location | Change |
|------|----------|--------|
| `/etc/systemd/system/uptime-kuma.service` | Pi | created |
| `/opt/uptime-kuma/` | Pi | created (Uptime Kuma install) |
| UFW rules | Pi | port 3001 opened for LAN |
