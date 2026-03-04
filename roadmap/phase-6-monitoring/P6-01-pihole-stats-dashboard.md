# Pi-hole Stats Dashboard (Prometheus + Grafana)

> **Phase:** 6 | **Task:** 01 | **ID:** P6-01 | **Effort:** medium | **Risk:** low

## Goal

Export Pi-hole query metrics to Prometheus and visualise them in Grafana, running entirely
on the Pi, for a live stats dashboard (queries/hour, block rate, top blocked domains).

## Prerequisites

- [ ] P2-03 — Full Ansible playbook must be verified and committed.

## Context

`pihole-exporter` is a small Go binary that scrapes the Pi-hole API and exposes metrics in
Prometheus format on port 9617. Prometheus scrapes it every 30 seconds and stores time-series
data. Grafana reads from Prometheus and renders dashboards. All three run as systemd services
on the Pi. This stack uses ~150–200MB RAM at rest — acceptable on a Pi 4 with 4GB. Grafana
runs on port 3000; Prometheus on port 9090; pihole-exporter on port 9617. Only Grafana
(3000) needs to be accessible from the LAN; the others bind to localhost only.

Pi-hole v6 exposes its API at `http://localhost/api` with an API token. The token must be
retrieved from the Pi-hole settings and passed to `pihole-exporter`.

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

### Step 2 — Retrieve the Pi-hole API token

**Where:** Pi

Pi-hole v6 uses a password-based API. Create an app password:

1. Open `https://pi.hole/admin` → Settings → API → **Create app password**.
2. Copy the generated token (a long hex string).
3. Store it for use in Step 4:

```bash
sudo tee /etc/pihole-exporter.env > /dev/null << 'EOF'
PIHOLE_HOSTNAME=localhost
PIHOLE_PORT=80
PIHOLE_PASSWORD=REPLACE_WITH_YOUR_APP_PASSWORD
PIHOLE_PROTOCOL=http
EOF
sudo chmod 600 /etc/pihole-exporter.env
```

---

### Step 3 — Install pihole-exporter

**Where:** Pi

Download the latest release for ARM64:

```bash
PKGVER=$(curl -s https://api.github.com/repos/eko/pihole-exporter/releases/latest \
  | grep '"tag_name"' | cut -d'"' -f4)
curl -fsSL "https://github.com/eko/pihole-exporter/releases/download/${PKGVER}/pihole_exporter-linux-arm64" \
  -o /tmp/pihole_exporter
sudo install -o root -g root -m 0755 /tmp/pihole_exporter /usr/local/bin/pihole_exporter
pihole_exporter --version
```

**Expected output:**
```
pihole_exporter version v0.x.x
```

---

### Step 4 — Create the pihole-exporter systemd service

**Where:** Pi

```bash
sudo tee /etc/systemd/system/pihole-exporter.service > /dev/null << 'EOF'
[Unit]
Description=Pi-hole Prometheus Exporter
After=network-online.target pihole-FTL.service

[Service]
Type=simple
EnvironmentFile=/etc/pihole-exporter.env
ExecStart=/usr/local/bin/pihole_exporter \
  --pi_hole_hostname ${PIHOLE_HOSTNAME} \
  --pi_hole_port ${PIHOLE_PORT} \
  --pi_hole_password ${PIHOLE_PASSWORD} \
  --pi_hole_protocol ${PIHOLE_PROTOCOL} \
  --port 9617 \
  --bind_addr 127.0.0.1
Restart=on-failure
RestartSec=10
User=nobody

[Install]
WantedBy=multi-user.target
EOF
sudo systemctl daemon-reload
sudo systemctl enable --now pihole-exporter
sudo systemctl status pihole-exporter
```

**Expected output:**
```
● pihole-exporter.service - Pi-hole Prometheus Exporter
   Active: active (running) since ...
```

Verify metrics endpoint:
```bash
curl -s http://localhost:9617/metrics | head -20
```

**Expected output:** Lines starting with `pihole_` metrics.

---

### Step 5 — Install Prometheus

**Where:** Pi

```bash
sudo apt install prometheus -y
```

**Expected output:**
```
Setting up prometheus ...
```

Configure Prometheus to scrape pihole-exporter. Add a job to `/etc/prometheus/prometheus.yml`:

```bash
sudo tee -a /etc/prometheus/prometheus.yml > /dev/null << 'EOF'

  - job_name: 'pihole'
    static_configs:
      - targets: ['localhost:9617']
EOF
```

**Notes:** The `prometheus.yml` file uses YAML — indentation matters. The block above appends
under the existing `scrape_configs:` section. Verify the file is valid after editing:
```bash
promtool check config /etc/prometheus/prometheus.yml
```

Restart Prometheus:
```bash
sudo systemctl restart prometheus
sudo systemctl is-active prometheus
```

**Expected output:** `active`

---

### Step 6 — Install Grafana

**Where:** Pi

```bash
sudo apt install -y apt-transport-https software-properties-common wget
sudo mkdir -p /etc/apt/keyrings/
wget -q -O - https://apt.grafana.com/gpg.key \
  | gpg --dearmor | sudo tee /etc/apt/keyrings/grafana.gpg > /dev/null
echo "deb [signed-by=/etc/apt/keyrings/grafana.gpg] https://apt.grafana.com stable main" \
  | sudo tee /etc/apt/sources.list.d/grafana.list
sudo apt update
sudo apt install grafana -y
sudo systemctl enable --now grafana-server
sudo systemctl is-active grafana-server
```

**Expected output:** `active`

---

### Step 7 — Open port 3000 in UFW (LAN only)

**Where:** Pi

```bash
sudo ufw allow from 192.168.1.0/24 to any port 3000 proto tcp comment "Grafana"
sudo ufw status numbered | grep 3000
```

---

### Step 8 — Configure Grafana dashboard

**Where:** Browser (Mac)

1. Navigate to `http://192.168.1.5:3000`
2. Log in with `admin` / `admin` — change password when prompted.
3. Add data source: Configuration → Data Sources → **Add data source** → Prometheus.
   - URL: `http://localhost:9090`
   - Save & Test → should show "Data source is working".
4. Import a pre-built Pi-hole dashboard:
   - Dashboards → Import → enter ID `10176` (Pi-hole Exporter dashboard from Grafana.com)
   - Select Prometheus as data source → Import.
5. The dashboard should populate with Pi-hole query stats within 1–2 minutes.

---

### Step 9 — Verify services are healthy

**Where:** Pi

```bash
systemctl is-active pihole-FTL unbound ssh ufw fail2ban pihole-exporter prometheus grafana-server
```

**Expected output:** All lines show `active`.

## Verification Checklist

- [ ] `systemctl is-active pihole-exporter` → `active`
- [ ] `curl -s http://localhost:9617/metrics | grep pihole_` → metrics lines present
- [ ] `systemctl is-active prometheus` → `active`
- [ ] Prometheus UI at `http://192.168.1.5:9090` → Status → Targets shows `pihole` as UP
- [ ] `systemctl is-active grafana-server` → `active`
- [ ] Grafana dashboard at `http://192.168.1.5:3000` shows Pi-hole query data
- [ ] UFW allows port 3000 from LAN
- [ ] `systemctl is-active pihole-FTL unbound` → both `active`

## Rollback

```bash
# On Pi:
sudo systemctl disable --now pihole-exporter prometheus grafana-server
sudo apt remove --purge prometheus grafana -y
sudo rm /usr/local/bin/pihole_exporter
sudo rm /etc/systemd/system/pihole-exporter.service
sudo rm /etc/pihole-exporter.env
sudo rm /etc/apt/sources.list.d/grafana.list /etc/apt/keyrings/grafana.gpg
sudo ufw delete allow from 192.168.1.0/24 to any port 3000 proto tcp
sudo systemctl daemon-reload
```

## Ansible Integration

**Should this become a role/task?** Yes — create `roles/monitoring/tasks/main.yml` (shared
with P6-00 Uptime Kuma). Add tasks for: Grafana apt repo + key, package installs,
pihole-exporter binary download (idempotent via checksum), systemd services, UFW rule,
prometheus.yml scrape config. Parameterize: `grafana_port: 3000`,
`prometheus_port: 9090`, `pihole_exporter_port: 9617`.

**Note:** Store the Pi-hole app password in `group_vars/pi/vault.yml` (Ansible Vault) — not
in plaintext. Add a `ansible_vault_password_file` to `ansible.cfg`.

## Files Modified

| File | Location | Change |
|------|----------|--------|
| `/etc/pihole-exporter.env` | Pi | created (app password — mode 600) |
| `/usr/local/bin/pihole_exporter` | Pi | created |
| `/etc/systemd/system/pihole-exporter.service` | Pi | created |
| `/etc/prometheus/prometheus.yml` | Pi | pihole scrape job appended |
| `/etc/apt/sources.list.d/grafana.list` | Pi | created |
| UFW rules | Pi | port 3000 opened for LAN |
