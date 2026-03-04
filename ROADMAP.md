# Pi Roadmap

_Last updated: 2026-03-04_

**Current State:** All tasks are planned but not yet executed. The Ansible directory structure has been initialized but no roles or playbooks exist yet. Execute tasks sequentially starting from Phase 1 (Phase 0 was manual setup, now archived in `history/`).

Task files live in `roadmap/`. Each file is self-contained and LLM-executable.
See `roadmap/README.md` for execution rules and conventions.

---

## Structure

The roadmap is organized into **phases**. Each phase is logically closed and ends with a
verification step. Phases 2–8 are fully Ansible-managed: running `ansible-playbook site.yml`
on a fresh device (after completing Phase 0 manually) replays the entire setup for disaster recovery.

---

## Status columns

Each task has two status fields:

| Column | Meaning |
|--------|---------|
| **Done** | The task file has been written and the steps have been executed on the Pi at least once. `[ ]` = not yet executed, `[x]` = executed. |
| **Ansible** | The Ansible role/tasks for this concern exist in `ansible/` and have been verified idempotent against the live Pi. `[ ]` = not yet implemented, `[x]` = implemented and verified. |

Phases 0–1 are Mac-side or manual-only — they have no Ansible column.
Tasks that are intentionally never Ansible-managed are marked `n/a`.

---

## Status

### Phase 0 — Pre-Ansible _(manual, one-time)_ ✓ COMPLETE
> Get a bare Pi to a state where Ansible can connect. These steps were completed manually before the Ansible migration began.
> 
> **Location:** Task files archived in `history/phase-0-pre-ansible/`

| ID | Task | Effort | Risk | Done |
|----|------|--------|------|------|
| P0-00 | Flash SD card (Raspberry Pi OS Lite) | low | low | [x] |
| P0-01 | Static IP configuration | low | low | [x] |
| P0-02 | Debian 12 (bookworm) upgrade | low | low | [x] |

**Phase verification:** `ssh admin@192.168.1.5 python3 --version` succeeds.

---

### Phase 1 — Ansible Foundation _(Mac-side)_
> Set up the Ansible control node and project scaffolding.

| ID | Task | Effort | Risk | Done |
|----|------|--------|------|------|
| P1-00 | Install Ansible on Mac | low | low | [x] |
| P1-01 | Create inventory.yml + ansible.cfg | low | low | [x] |
| P1-02 | Create playbook structure (site.yml, group_vars, roles) | low | low | [ ] |

**Phase verification:** `ansible all -m ping` returns `pong`.

---

### Phase 2 — Core DNS
> Working recursive DNS resolver with ad-blocking, managed by Ansible.

| ID | Task | Effort | Risk | Done | Ansible |
|----|------|--------|------|------|---------|
| P2-00 | Unbound: install, configure, and Ansible role | low | low | [ ] | [ ] |
| P2-01 | Pi-hole: install, configure, and Ansible role | medium | medium | [ ] | [ ] |
| P2-02 | mkcert TLS certificate | low | low | [ ] | n/a |
| P2-03 | Verify full playbook idempotency (DNS + security) | low | low | [ ] | n/a |

**Phase verification:** `dig google.com @192.168.1.5` returns answer; Pi-hole web UI accessible over HTTPS; playbook second run has `changed=0`.

**Note — mkcert (P2-02):** The TLS certificate is generated on the Mac using a local CA and cannot be replayed by Ansible. On a fresh rebuild, re-run P2-02 manually after `ansible-playbook site.yml`.

---

### Phase 3 — Security Hardening
> Lock down the Pi. All hardening is Ansible-managed and replayable.

| ID | Task | Effort | Risk | Done | Ansible |
|----|------|--------|------|------|---------|
| P3-00 | Unattended security upgrades | low | low | [ ] | [ ] |
| P3-01 | SSH hardening + Fail2ban + UFW (manual steps) | medium | medium | [ ] | [ ] |
| P3-02 | Ansible role: security (SSH + Fail2ban + UFW) | medium | low | [ ] | [ ] |
| P3-03 | Service failure notifications (ntfy.sh) | low | low | [ ] | [ ] |

**Phase verification:** SSH password auth rejected; `ufw status` shows expected rules; `fail2ban-client status sshd` shows jail active; ntfy.sh notification fires on simulated failure; playbook second run has `changed=0`.

---

### Phase 4 — Operational Tooling
> Scripts, shell config, and day-to-day maintenance automation.

| ID | Task | Effort | Risk | Done | Ansible |
|----|------|--------|------|------|---------|
| P4-00 | Deploy scripts and .bashrc | low | low | [ ] | [ ] |
| P4-01 | Log2RAM (SD wear reduction via tmpfs journal) | low | low | [ ] | [ ] |
| P4-02 | SD card health monitoring (extend check_health.sh) | low | low | [ ] | [ ] |
| P4-03 | Systemd maintenance timer (automated monthly updates) | low | low | [ ] | [ ] |
| P4-04 | Hardware inventory in README | low | none | [ ] | n/a |

**Phase verification:** `systemctl is-active log2ram`; `findmnt /var/log` shows tmpfs; health check script runs cleanly; maintenance timer is enabled; `ansible-playbook site.yml --check` exits with `failed=0 changed=0`.

---

### Phase 5 — DNS Tuning
> Optimize blocklists and add local DNS records.

| ID | Task | Effort | Risk | Done | Ansible |
|----|------|--------|------|------|---------|
| P5-00 | Blocklist expansion (OISD big + HaGeZi pro+) | low | low | [ ] | [ ] |
| P5-01 | Local DNS records for LAN devices (.hole domain) | low | low | [ ] | [ ] |
| P5-02 | Regex/wildcard deny filters | low | low | [ ] | [ ] |

**Phase verification:** `pihole -g` completes; `dig nas.hole @192.168.1.5` resolves; regex filters appear in Pi-hole UI; monitor 2 weeks for false positives.

---

### Phase 6 — Monitoring Stack
> Visibility into Pi and DNS health.

| ID | Task | Effort | Risk | Done | Ansible |
|----|------|--------|------|------|---------|
| P6-00 | Uptime Kuma dashboard | medium | low | [ ] | [ ] |
| P6-01 | Pi-hole stats (pihole-exporter + Prometheus + Grafana) | medium | low | [ ] | [ ] |

**Phase verification:** Uptime Kuma UI at `:3001` shows green for all monitors; Grafana dashboard at `:3000` shows Pi-hole query stats; ntfy.sh integration fires on simulated downtime.

---

### Phase 7 — Advanced Security
> Community threat intel and key hygiene.

| ID | Task | Effort | Risk | Done | Ansible |
|----|------|--------|------|------|---------|
| P7-00 | CrowdSec (alongside Fail2ban, community blocklist) | medium | low | [ ] | [ ] |
| P7-01 | SSH key rotation (Ed25519, annual cadence) | low | medium | [ ] | [ ] |
| P7-02 | Port scan self-audit (nmap) | low | low | [ ] | n/a |

**Phase verification:** `cscli metrics` shows decisions; nmap scan matches expected open ports; new SSH key works and old key is removed.

---

### Phase 8 — Networking
> VPN access and storage upgrade.

| ID | Task | Effort | Risk | Done | Ansible |
|----|------|--------|------|------|---------|
| P8-00 | WireGuard VPN server (wg0, 10.8.0.0/24) | high | medium | [ ] | [ ] |
| P8-01 | Selective VPN routing via NordLynx (wg1, policy table 100) | high | medium | [ ] | [ ] |
| P8-02 | SSD boot migration (clone SD → USB SSD, EEPROM 0xf41) | high | high | [ ] | n/a |

**Phase verification:** VPN client connects and resolves DNS through Pi-hole; policy-routed device exits via NordVPN; `findmnt /` shows `/dev/sda2`.

---

### Cross-cutting

| ID | Task | Done | Ansible |
|----|------|------|---------|
| DR-00 | Full rebuild runbook (Phase 0 manual → `ansible-playbook site.yml`) | [ ] | n/a |
| CB-00 | Cloud backup via rclone + Backblaze B2 (Mac-side only) | [ ] | n/a |

**DR-00** should be updated after each phase is completed. It documents the full path from bare hardware to current state.

---

## Task file index

```
roadmap/phase-0-pre-ansible/
  P0-00-flash-sd-card.md
  P0-01-static-ip.md
  P0-02-debian12-upgrade.md

roadmap/phase-1-ansible-foundation/
  P1-00-install-ansible.md
  P1-01-create-inventory.md
  P1-02-create-playbook-structure.md

roadmap/phase-2-core-dns/
  P2-00-unbound.md
  P2-01-pihole.md
  P2-02-mkcert-tls.md
  P2-03-verify-playbook.md

roadmap/phase-3-security/
  P3-00-unattended-upgrades.md
  P3-01-ssh-fail2ban-ufw.md
  P3-02-role-security.md
  P3-03-service-notifications.md

roadmap/phase-4-operational/
  P4-00-deploy-scripts.md
  P4-01-log2ram.md
  P4-02-sd-card-health.md
  P4-03-systemd-maintenance-timer.md
  P4-04-hardware-inventory.md

roadmap/phase-5-dns-tuning/
  P5-00-blocklist-expansion.md
  P5-01-local-dns-records.md
  P5-02-regex-wildcard-filters.md

roadmap/phase-6-monitoring/
  P6-00-uptime-kuma.md
  P6-01-pihole-stats-dashboard.md

roadmap/phase-7-advanced-security/
  P7-00-crowdsec.md
  P7-01-ssh-key-rotation.md
  P7-02-port-scan-audit.md

roadmap/phase-8-networking/
  P8-00-wireguard-vpn.md
  P8-01-selective-vpn-routing.md
  P8-02-ssd-boot.md

roadmap/DR-00-rebuild-runbook.md
roadmap/CB-00-cloud-backup.md
```

---

## Dependencies

```
P0-00 → P0-01 → P0-02
                  │
    P1-00 → P1-01 → P1-02
                        │
              P2-00 ────┤
              P2-01 ────┤
              P2-02 ────┤
              P2-03 ────┘
                        │
              P3-00 ────┤
              P3-01 ────┤
              P3-02 ────┤
              P3-03 ────┘
                        │
              ┌──────── Phases 4–8 are independent of each other ────────┐
              │                                                           │
     P4-00..P4-04                                                P8-00 → P8-01
     P5-00..P5-02                                                P8-02 (standalone)
     P6-00..P6-01
     P7-00..P7-02

DR-00 depends on all phases being complete (updated incrementally).
CB-00 is Mac-side only, independent of all Pi phases.
```

**Key rule:** Phases 4–8 all require Phase 3 to be complete. Within each phase, tasks run top to bottom. P8-01 additionally requires P8-00.

---

## Disaster Recovery

To rebuild from a new device:
1. Complete **Phase 0** manually (flash, static IP, Debian upgrade)
2. Run: `ansible-playbook ansible/site.yml`
3. Re-run **P2-02** (mkcert TLS) manually — this cannot be replayed by Ansible

This replays Phases 2–8 in a single command (except mkcert). See `roadmap/DR-00-rebuild-runbook.md` for the full step-by-step guide.

---

## Deferred / Won't Do

| Item | Reason |
|------|--------|
| Docker/Portainer | Ansible approach preferred; Docker adds operational overhead |
| Full network-wide VPN for all devices | Disrupts streaming/banking for other household members |
