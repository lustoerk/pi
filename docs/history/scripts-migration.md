# Scripts to Ansible Migration Guide

This document tracks how the legacy `scripts/` directory is being replaced by Ansible automation and roadmap tasks.

## Abandonment Plan

**The `scripts/` directory is deprecated and will be removed after all roadmap phases are complete.**

Scripts are only used during the migration to:
1. Document the manual configuration that existed before Ansible (reference)
2. Bridge the gap while Ansible roles are being created (temporary)

**Once Ansible roles are validated:**
- Scripts will be removed from `scripts/` directory
- README will be updated to remove script references
- All management will be via `ansible-playbook site.yml`

**Current phase:** Scripts exist but should not be used for new work. Create Ansible roles instead.

---

## Status Overview

## Status Overview

| Script | Status | Replacement | Notes |
|--------|--------|-------------|-------|
| `backup.sh` | **Kept** | P4-00 (partial), CB-00 (enhanced) | Mac-side backup remains necessary; enhanced by cloud backup in CB-00 |
| `check_health.sh` | **Replaced** | P4-02 (enhanced), P6-00, P6-01 | Replaced by monitoring stack; health checks automated |
| `configure_ufw.sh` | **Replaced** | P3-01, P3-02 | UFW configuration moved to Ansible role |
| `update.sh` | **Replaced** | P4-03 (automated timer) | System updates automated via systemd timer |
| `run_with_prompt.sh` | **Deprecated** | N/A | Development helper, not needed in production |

## Detailed Mappings

### 1. `backup.sh` → P4-00 + CB-00

**Current Purpose:** Mac-side script that rsyncs Pi-hole and Unbound configs to `~/backups/pi/`

**Migration Strategy:**
- **P4-00** deploys this script to the Pi for reference, but it runs on Mac
- **CB-00** adds cloud backup to Backblaze B2, making it a hybrid local+cloud solution
- **Artifact:** Script remains in `scripts/` but is Ansible-managed on the Pi

**Why Not Full Ansible?** The backup pulls *from* the Pi *to* the Mac, which is the reverse of Ansible's push model. Keeping it as a Mac-side script is appropriate.

### 2. `check_health.sh` → P4-02 + Monitoring Stack

**Current Purpose:** Manual health check showing versions, services, disk, memory, fail2ban, UFW status

**Migration Strategy:**
- **P4-02** extends the script with SD card health checks
- **P6-00** (Uptime Kuma) provides continuous uptime monitoring
- **P6-01** (Pi-hole stats dashboard) provides detailed DNS metrics
- **P3-03** (service notifications) alerts on failures automatically

**Why Replaced:** The script provides a point-in-time snapshot. The monitoring stack provides continuous visibility with alerting, making manual health checks less critical.

**Artifact:** Script is deployed by P4-00 for manual troubleshooting, but day-to-day monitoring is automated.

### 3. `configure_ufw.sh` → P3-01 + P3-02

**Current Purpose:** Configures UFW rules for IPv4 LAN and auto-detects IPv6 prefixes

**Migration Strategy:**
- **P3-01** uses this script for initial UFW setup (manual step)
- **P3-02** creates an Ansible role that manages UFW rules idempotently
- **P4-00** deploys the script as a manual fallback for IPv6 prefix changes

**Why Replaced:** Ansible's `community.general.ufw` module provides better idempotency and state management. The script remains as a fallback for edge cases (IPv6 prefix rotation).

**Artifact:** Script is kept in `scripts/` but managed by Ansible role; used only for manual IPv6 prefix updates.

### 4. `update.sh` → P4-03

**Current Purpose:** Runs `apt upgrade`, `pihole -up`, `pihole -g`, and checks services

**Migration Strategy:**
- **P4-03** creates a systemd timer that runs updates automatically
- The timer runs monthly, not on-demand like the script
- Includes rollback capability and failure notifications (P3-03)

**Why Replaced:** Automated updates are more reliable than manual runs. The systemd timer ensures regular maintenance without human intervention.

**Artifact:** The script is replaced by `pi-maintenance.service` and `pi-maintenance.timer` created in P4-03.

### 5. `run_with_prompt.sh` → Deprecated

**Current Purpose:** Helper script for development/testing

**Migration Strategy:** 
- Not migrated; not needed in production
- Can be removed after migration is complete

## Post-Migration Scripts Directory

After all roadmap phases are complete, the `scripts/` directory will contain:

```
scripts/
├── backup.sh          # Mac-side backup (deployed for reference)
├── check_health.sh    # Manual troubleshooting (deployed for reference)
└── configure_ufw.sh   # Manual IPv6 prefix fallback (deployed for reference)
```

All scripts will be:
- **Deployed by Ansible** (P4-00) for consistency
- **Read-only on the Pi** (no modifications on Pi side)
- **Managed in this repo** as the canonical source

## Migration Checklist

Use this to track progress as phases are completed:

- [ ] P3-01 — UFW configured via script (manual, recorded in history)
- [ ] P3-02 — UFW Ansible role created (replaces script functionality)
- [ ] P4-00 — Scripts deployed via Ansible
- [ ] P4-02 — SD health checks added
- [ ] P4-03 — Maintenance timer replaces update.sh
- [ ] P6-00 — Uptime Kuma monitoring active
- [ ] P6-01 — Pi-hole stats dashboard active
- [ ] CB-00 — Cloud backup enhances backup.sh

## When Are Scripts Used During Migration?

### Phase 1-2: Ansible Setup
- **Not used** — focus is on creating Ansible structure

### Phase 3: Security
- **P3-01:** Uses `configure_ufw.sh` for initial UFW setup
- **P3-02:** Creates Ansible role that makes the script obsolete

### Phase 4: Operational
- **P4-00:** Deploys all scripts via Ansible
- **P4-02:** Extends `check_health.sh` with SD card checks
- **P4-03:** Creates timer that replaces `update.sh`

### Phase 6: Monitoring
- Monitoring stack reduces reliance on manual `check_health.sh` runs

### Phase CB: Cloud Backup
- Enhances `backup.sh` with cloud sync

## Summary

The `scripts/` directory represents the **legacy approach** — imperative shell scripts run manually. The roadmap tasks represent the **target state** — declarative Ansible automation with continuous monitoring.

During migration:
1. Scripts are used to establish initial state (P3-01)
2. Ansible roles are created to replace script functionality (P3-02, P4-03)
3. Scripts are deployed as fallback/reference (P4-00)
4. Monitoring reduces need for manual checks (P6-00, P6-01)

After migration, scripts remain as **documentation and fallback tools**, but the primary management interface is Ansible.
