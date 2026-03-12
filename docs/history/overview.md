# Migration History

> **Deploying from scratch?** See the [Setup Guide](../setup.md).
> This directory is a historical archive of the build process.

This directory contains completed phases and historical documentation of the Pi's manual setup.

## Structure

- **`phase-0-pre-ansible/`** — Initial hardware setup and OS installation (completed manually before Ansible migration began)
- **`phase-1-ansible-foundation/`** — Ansible control node setup (completed)
- **`phase-2-core-dns/`** — Pi-hole + Unbound DNS setup (completed)
- **`phase-3-security/`** — SSH hardening, Fail2ban, UFW, unattended upgrades (completed)
- **`phase-4-operational/`** — Scripts, Log2RAM, maintenance timer, hardware inventory (completed)
- **`phase-5-dns-tuning/`** — Blocklist expansion, regex filters (partial — P5-01 skipped)
- **`phase-6-monitoring/`** — Uptime Kuma, Prometheus, Grafana, Pi-hole Exporter (completed)

## Purpose

The `/history` directory serves as an archive of work that's been completed. When a phase is fully implemented and verified:

1. Task files are moved from `roadmap/` to `history/`
2. ROADMAP.md status is updated to `[x]` for both "Done" and "Ansible" columns
3. The phase directory is removed from `roadmap/`

This creates a clean separation between:
- **Completed work** (in `/history`)
- **Planned/active work** (in `/roadmap`)

## Current Status

### Phase 0: Complete ✓
The Raspberry Pi was manually set up before this migration project began:
- SD card flashed with Raspberry Pi OS Lite
- Static IP configured (192.168.1.5)
- Upgraded to Debian 12 (bookworm)
- SSH key-based authentication enabled

### Phase 1: Complete ✓
Ansible control node setup:
- Ansible installed on Mac (v2.20.3)
- Inventory.yml created with Pi host definition
- Playbook structure (site.yml, group_vars, roles) created
- Connectivity verified: `ansible pi -m ping` returns pong

### Phase 2: Complete ✓
Core DNS infrastructure:
- Unbound recursive resolver installed and configured (port 5335)
- Pi-hole v6 installed with custom pihole.toml
- Full playbook idempotency verified (changed=0 on re-run)
- DNS resolution and ad-blocking verified

### Phase 3: Complete ✓
Security hardening:
- Unattended security upgrades configured
- SSH hardened (password auth disabled, root login disabled, AllowUsers admin)
- Fail2ban installed with SSH jail (3 failures → 1h ban)
- UFW firewall configured (deny incoming, allow LAN: SSH, DNS, HTTP, HTTPS)
- Service failure notifications via ntfy.sh

### Phase 4: Complete ✓
Operational tooling:
- Scripts deployed via Ansible (check_health.sh, update.sh)
- Log2RAM installed and configured (128M tmpfs for /var/log)
- Journald size limited to 50M to prevent overflow
- Systemd maintenance timer (first Sunday of month at 03:00)
- SD card health monitoring in check_health.sh
- Hardware inventory documented in README.md

### Phase 5: Partially Complete ✓
DNS tuning (2/3 tasks completed):
- **P5-00**: OISD big (+222,926 domains) and HaGeZi pro+ (+213,557 domains) added — 1,726,399 total domains
- **P5-01**: Local DNS records — SKIPPED (can be done manually via Pi-hole web UI when needed)
- **P5-02**: Regex deny filters added — 17 total regex filters covering Google ads, analytics, tracking domains

### Phase 6: Complete ✓
Monitoring stack:
- Uptime Kuma installed at `/opt/uptime-kuma` (Node.js 20.x, port 3001)
- Pi-hole Exporter installed (`/usr/local/bin/pihole_exporter`, port 9617)
- Prometheus installed (port 9090), scraping pihole-exporter
- Grafana installed (port 3000), querying Prometheus
- UFW rules added for ports 3000 and 3001
- All monitoring services managed by Ansible (`ansible/roles/monitoring/`)
- ntfy.sh integration via Uptime Kuma for downtime alerts

### Phases 7-8: Postponed
See `POSTPONED.md` for documented future work.

## Viewing Historical Tasks

To see what was done in a completed phase:

```bash
ls history/phase-2-core-dns/
```

Task files in `/history` are read-only references. Do not modify them — they represent the state at time of completion.

## Full Rebuild Path

To rebuild from scratch, follow the [Setup Guide](../setup.md) — it covers everything from flashing the SD card through Ansible deploy, TLS setup, and monitoring configuration.

For reference, the high-level steps are:
1. Complete Phase 0 manually (flash SD, static IP, package update)
2. Run: `ansible-playbook ansible/site.yml`
3. Re-run mkcert TLS manually (cannot be automated)
4. Complete Uptime Kuma first-run wizard
