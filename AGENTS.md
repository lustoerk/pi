# Claude Instructions — Pi Repo

This repo tracks configuration, scripts, and documentation for the Raspberry Pi at `192.168.1.5`.

## Current State

**Phases 0-6 are complete.** The Pi is fully managed by Ansible with idempotent roles.
Phases 7-8 are documented in `POSTPONED.md` for future implementation.

## Key Documents

| Document | Purpose |
|----------|---------|
| `OPERATIONS.md` | How every service works, configs, and troubleshooting |
| `ROADMAP.md` | Phase status tables |
| `DISASTER_RECOVERY.md` | Full rebuild runbook |
| `POSTPONED.md` | Deferred work (Phases 7-8, P5-01, DR-00, CB-00) |
| `SESSION_CONTEXT.md` | Current state for session continuity |

## Access

- SSH: `ssh admin@192.168.1.5` — key-based only, password auth disabled
- Pi-hole web UI: `https://pi.hole/admin` or `https://192.168.1.5/admin`
- Uptime Kuma: `http://192.168.1.5:3001`
- Grafana: `http://192.168.1.5:3000`
- Prometheus: `http://192.168.1.5:9090`

## Ansible

```bash
# Dry-run
ansible-playbook ansible/site.yml --check --diff

# Apply
ansible-playbook ansible/site.yml
```

Roles: `pihole`, `unbound`, `security`, `monitoring` — see `OPERATIONS.md` for details.

## Safety Rules

- **Never reboot without a backup.** Run `scripts/backup.sh` from Mac first.
- **Keep SSH session open** during upgrades — only reboot after clean `sudo dpkg --audit`.
- **`--force-confold`** for non-interactive apt.
- **Do not `git add -A`** — stage files explicitly.
- **Verify services** after every change:
  ```bash
  systemctl is-active pihole-FTL unbound ssh ufw fail2ban log2ram uptime-kuma pihole-exporter prometheus grafana-server
  ```

## After Any OS or Pi-hole Change

1. `pihole status` — confirm blocking enabled and FTL on port 53
2. `nslookup google.com 192.168.1.5` — resolves
3. `nslookup doubleclick.net 192.168.1.5` — returns `0.0.0.0`
4. `sudo sshd -T | grep passwordauthentication` — must be `no`
5. `sudo fail2ban-client status sshd` — jail active

## Assistant Behavioral Guidelines

- **Plan first** — before any mutation, generate a TODO list and ask for approval
- **Confirm** — every bash, edit, write, git command requires explicit confirmation
- **Validate** — pre-check and post-check every step
- **Summarise** — concise bullet-point summary after each step
- **One active task** — complete one step before starting the next

## Validation Requirements

1. Run the full verification checklist from the task file
2. Verify service health: `systemctl is-active pihole-FTL unbound ssh ufw fail2ban`
3. Update `ROADMAP.md` status columns immediately after validation
4. Run idempotency check for Ansible changes: second run must show `changed=0`

## Key File Locations on Pi

| File | Purpose |
|------|---------|
| `/etc/pihole/pihole.toml` | Pi-hole runtime config |
| `/etc/pihole/gravity.db` | Blocklist database |
| `/etc/unbound/unbound.conf.d/pi-hole.conf` | Unbound recursive resolver config |
| `/etc/ssh/sshd_config.d/99-hardening.conf` | SSH hardening drop-in |
| `/etc/fail2ban/jail.local` | Fail2ban SSH jail |
| `/etc/dhcpcd.conf` | Static IP config |
| `/etc/apt/apt.conf.d/51pi-security` | Unattended security upgrades |
