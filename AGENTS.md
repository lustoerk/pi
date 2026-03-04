# Claude Instructions — Pi Repo

This repo tracks configuration, scripts, and documentation for the Raspberry Pi at `192.168.1.5`.

## Current State

**Phases 0-6 are complete.** The Pi is fully managed by Ansible with idempotent roles.

- **Pi State:** Operational with Pi-hole, Unbound, SSH hardening, Fail2ban, UFW, Log2RAM, automated maintenance, and monitoring stack
- **Ansible State:** Complete infrastructure with 4 roles (pihole, unbound, security, monitoring) — fully idempotent
- **Task Status:** Phases 0-6 archived to `history/`. Phases 7-8 documented in `POSTPONED.md` for future implementation

**Execution Strategy:** Work through ROADMAP.md phases sequentially:
- ✅ Phase 0: Manual setup (archived in `history/phase-0-pre-ansible/`)
- ✅ Phase 1: Ansible foundation complete (archived in `history/phase-1-ansible-foundation/`)
- ✅ Phase 2: Core DNS complete with idempotent roles (archived in `history/phase-2-core-dns/`)
- ✅ Phase 3: Security hardening complete (archived in `history/phase-3-security/`)
- ✅ Phase 4: Operational tooling complete (archived in `history/phase-4-operational/`)
- ✅ Phase 5: DNS tuning complete — 1.7M+ domains, 17 regex filters (P5-01 skipped, archived in `history/phase-5-dns-tuning/`)
- ✅ Phase 6: Monitoring stack complete — Uptime Kuma, Grafana, Prometheus, Pi-hole Exporter (archived in `history/phase-6-monitoring/`)
- ⏸️ Phase 7-8: Postponed — see `POSTPONED.md` for details

Each task file in `roadmap/` contains step-by-step instructions. Prerequisites include verification commands — run these first to confirm dependencies are met.

## Session Management

**Before starting work:** Read `SESSION_CONTEXT.md` to understand the current state from the previous session.

**After completing work:** Update `SESSION_CONTEXT.md` with:
- What was completed this session
- Current task status
- Any blockers or issues encountered
- Notes for the next session

This ensures continuity between sessions when working with different LLMs.

## Access

- SSH: `ssh admin@192.168.1.5` — key-based only, password auth is disabled.
- Pi-hole web UI: `pi.hole` or `https://192.168.1.5`
- Read the README before any session; it is the source of truth for current versions and config.

## Repo layout

```
.bashrc                         deployed to /home/admin/.bashrc on the Pi
scripts/backup.sh               run from Mac — rsync Teleporter backup to ~/backups/pi/
scripts/update.sh               run on Pi (sudo) — OS + Pi-hole + gravity update
scripts/check_health.sh         run on Pi — prints versions, disk, services, SD health, bans
scripts/configure_ufw.sh        run on Pi (sudo) — re-apply UFW rules after prefix changes
scripts/pi-maintenance.service  systemd service for automated maintenance
scripts/pi-maintenance.timer    systemd timer (first Sunday of month at 03:00)
```

Scripts in this repo are the canonical versions. They are deployed automatically via Ansible (`roles/security/tasks/main.yml`). Manual deployment:
```bash
rsync -av scripts/ admin@192.168.1.5:~/pi/scripts/
```

## Safety rules

- **Never reboot without a backup.** Run `scripts/backup.sh` from the Mac first.
- **During upgrades: keep the SSH session open** and only reboot once all packages are configured cleanly (`sudo dpkg --audit` returns nothing).
- **`--force-confold`** when running non-interactive apt: preserves custom configs over package defaults.
- **Do not `git add -A`** — the `.gitignore` excludes databases and keys, but always stage files explicitly.
- **Verify services** after every change: `systemctl is-active pihole-FTL unbound ssh ufw fail2ban log2ram uptime-kuma pihole-exporter prometheus grafana-server`.
- The unattended-upgrades config (`/etc/apt/apt.conf.d/51pi-security`) applies security patches only — never do a full unattended upgrade.

## After any OS or Pi-hole change

1. `pihole status` — confirm blocking enabled and FTL listening on 53
2. `nslookup google.com 192.168.1.5` — resolves
3. `nslookup doubleclick.net 192.168.1.5` — returns `0.0.0.0`
4. `sudo sshd -T | grep passwordauthentication` — must be `no`
5. `sudo fail2ban-client status sshd` — jail active

## Assistant Behavioral Guidelines

- **Plan first** – before any mutation, the assistant must generate a markdown TODO list with `[ ]` items and ask for user approval.
- **Confirm** – every `bash`, `edit`, `write`, `git`, or similar command requires an explicit yes/no confirmation from the user.
- **Validate** – each step runs a pre‑check (e.g., `git status`, `ls`, `systemctl is‑active …`) and a post‑check (verify expected output) before being marked complete.
- **Summarise** – after a step finishes, the assistant prints a concise bullet‑point summary of what was done, what was observed, and any anomalies.
- **One active task** – only one `[ ]` item may be `in_progress` at a time; the assistant will not start the next step until the current one is marked `[x]`.

## Validation requirements
When implementing any task from the roadmap, you MUST complete validation before finishing:

1. **Run the full verification checklist** from the task file — every item must pass
2. **Verify service health**: `systemctl is-active pihole-FTL unbound ssh ufw fail2ban`
3. **Update ROADMAP.md** status columns (`Done` and/or `Ansible`) immediately after validation
4. **Run idempotency check** for Ansible changes: `ansible-playbook site.yml --check` then second run for `changed=0`

Do NOT consider a task complete until validation passes. Do NOT skip validation even for "simple" changes.
                                                                                                                                                                                      

## Roadmap tasks

Task files are in `roadmap/`. Each is a self-contained, LLM-executable step-by-step guide.
See `roadmap/README.md` for execution rules (backup first, compare output, verify checklist).
See `ROADMAP.md` for the full task list and current status.

To resume work: open `ROADMAP.md`, find the next task where **Done** or **Ansible** is `[ ]`,
open its file, and follow the steps.

**Prerequisite for Phases 4–8:** Phase 3 must be complete (security hardening + Ansible roles verified).
P8-01 additionally depends on P8-00.

### Updating task status in ROADMAP.md

ROADMAP.md has two status columns per task. Update them at these exact moments:

| Column | When to mark `[x]` |
|--------|---------------------|
| **Done** | After completing all steps in the task file and the verification checklist passes. This means the change is live on the Pi. |
| **Ansible** | After the Ansible role/tasks for this concern exist in `ansible/`, have been run with `ansible-playbook site.yml --check` (no failures), and then applied for real with `changed=0` on a second run. |

Tasks marked `n/a` in the Ansible column are intentionally not Ansible-managed (see task file for reason).

After updating either column, commit:
```bash
cd .
git add ROADMAP.md
git commit -m "roadmap: mark P[N]-[NN] done/ansible"
```

## Ansible

Playbook root: `./ansible/`

| Path | Purpose |
|------|---------|
| `ansible/inventory.yml` | Pi host definition |
| `ansible/site.yml` | Main playbook (imports all roles) |
| `ansible/group_vars/pi/vars.yml` | Pi-specific variables |
| `ansible/roles/pihole/` | Pi-hole config management |
| `ansible/roles/unbound/` | Unbound config management |
| `ansible/roles/security/` | SSH, Fail2ban, UFW, Log2RAM, scripts |
| `ansible/roles/monitoring/` | Uptime Kuma, Prometheus, Grafana, Pi-hole Exporter |

Run a dry-run check: `ansible-playbook -i ansible/inventory.yml ansible/site.yml --check`
Run for real: `ansible-playbook -i ansible/inventory.yml ansible/site.yml`

## Key file locations on Pi

| File | Purpose |
|---|---|
| `/etc/pihole/pihole.toml` | Pi-hole runtime config |
| `/etc/pihole/gravity.db` | Blocklist database |
| `/etc/unbound/unbound.conf.d/pi-hole.conf` | Unbound recursive resolver config |
| `/etc/ssh/sshd_config.d/99-hardening.conf` | SSH hardening drop-in |
| `/etc/fail2ban/jail.local` | Fail2ban SSH jail |
| `/etc/dhcpcd.conf` | Static IP config |
| `/etc/apt/apt.conf.d/51pi-security` | Unattended security upgrades |
| `/home/admin/pre-bookworm-backup/` | Config snapshot taken before Debian 12 upgrade |

## Pi-hole notes

- Pi-hole v6 manages updates via `sudo pihole -up`.
- Gravity updates run automatically (built-in Pi-hole scheduler). Manual: `pihole -g`.
- Upstream DNS is Unbound on `127.0.0.1#5335` — do not change without verifying Unbound is healthy.
- There is a web UI password set (Balloon-SHA256 hash in `pihole.toml`). API calls require auth.
