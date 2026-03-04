# Roadmap Task Files

Each `.md` file in the phase subdirectories is a self-contained task with step-by-step
instructions designed to be executed by an LLM agent (Claude) without needing additional research.

See `TEMPLATE.md` for the canonical task file format.
See `../ROADMAP.md` for the full phase list, status tracking, and dependency graph.

---

## Execution Rules

Follow these rules every time you execute a task file.

### Before starting

1. **Check prerequisites.** Open each file listed under "Prerequisites" and confirm
   its verification checklist passes. Do not start if prerequisites are not complete.
2. **Run a backup for any task that modifies the Pi.**
   ```bash
   bash ~/Git/pi/scripts/backup.sh
   ```
   Run this from the Mac before touching the Pi.

### While executing

3. **Follow steps in order.** Do not skip steps or reorder them.
4. **Compare output after every command.** Compare actual terminal output against the
   "Expected output" block in the task file. If they differ materially, stop and report
   the discrepancy before continuing.
5. **Use the exact commands shown.** Do not paraphrase commands or substitute flags
   unless a "Notes" block explicitly allows it.

### After completing

6. **Run the full verification checklist.** Every item must pass. If any check fails,
   do not mark the task complete — diagnose and fix first.
7. **Mark the task complete in ROADMAP.md.** Change `[ ]` to `[x]` for the task row.
8. **Commit the change.**
   ```bash
   cd ~/Git/pi
   git add ROADMAP.md
   git commit -m "roadmap: mark P[phase]-[nn] complete"
   ```

---

## Conventions

| Convention | Meaning |
|------------|---------|
| `Where: Mac` | Run on the local Mac (control node) |
| `Where: Pi` | Run via `ssh admin@192.168.1.5` on the Raspberry Pi |
| `P2-01` | Phase 2, task 01 — see `roadmap/phase-2-core-dns/P2-01-pihole.md` |
| `[ ]` in checklist | Not yet verified |
| `[x]` in checklist | Verified and passing |

---

## Safety

All safety rules from `AGENTS.md` apply here. Key reminders:

- Never reboot the Pi without first running `scripts/backup.sh`
- After every Pi change, verify services: `systemctl is-active pihole-FTL unbound ssh ufw fail2ban`
- Use `--force-confold` when running non-interactive `apt` (preserves custom configs)
- Do not `git add -A` — stage files explicitly

---

## Task File Index

```
phase-0-pre-ansible/
  P0-00-flash-sd-card.md
  P0-01-static-ip.md
  P0-02-debian12-upgrade.md

phase-1-ansible-foundation/
  P1-00-install-ansible.md
  P1-01-create-inventory.md
  P1-02-create-playbook-structure.md

phase-2-core-dns/
  P2-00-unbound.md
  P2-01-pihole.md
  P2-02-mkcert-tls.md
  P2-03-verify-playbook.md

phase-3-security/
  P3-00-unattended-upgrades.md
  P3-01-ssh-fail2ban-ufw.md
  P3-02-role-security.md
  P3-03-service-notifications.md

phase-4-operational/
  P4-00-deploy-scripts.md
  P4-01-log2ram.md
  P4-02-sd-card-health.md
  P4-03-systemd-maintenance-timer.md
  P4-04-hardware-inventory.md

phase-5-dns-tuning/
  P5-00-blocklist-expansion.md
  P5-01-local-dns-records.md
  P5-02-regex-wildcard-filters.md

phase-6-monitoring/
  P6-00-uptime-kuma.md
  P6-01-pihole-stats-dashboard.md

phase-7-advanced-security/
  P7-00-crowdsec.md
  P7-01-ssh-key-rotation.md
  P7-02-port-scan-audit.md

phase-8-networking/
  P8-00-wireguard-vpn.md
  P8-01-selective-vpn-routing.md
  P8-02-ssd-boot.md

DR-00-rebuild-runbook.md    (full disaster recovery runbook)
CB-00-cloud-backup.md       (Mac-side Backblaze B2 backup, independent)
```
