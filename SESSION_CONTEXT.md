# Session Context

This file captures the current state of work for resuming between sessions.

## Current State

**Phase:** 6 Complete — Phases 7-8 postponed
**Date:** 2026-03-04

### Services

```
pihole-FTL       active  (1,726,399 domains, 17 regex filters, 29 adlists)
unbound          active
ssh              active
ufw              active
fail2ban         active
log2ram          active
pi-maintenance.timer  active
uptime-kuma      active  (http://192.168.1.5:3001)
pihole-exporter  active  (metrics on :9617)
prometheus       active  (http://192.168.1.5:9090)
grafana-server   active  (http://192.168.1.5:3000)
```

### Repository

- Phases 0-6 archived to `history/`
- Postponed work documented in `POSTPONED.md`
- All scripts canonical in `scripts/`, deployed via Ansible
- Pi is stable — maintenance is automated

## Quick Commands

```bash
# Health check
ssh admin@192.168.1.5 'bash ~/pi/scripts/check_health.sh'

# Service status
ssh admin@192.168.1.5 'systemctl is-active pihole-FTL unbound ssh ufw fail2ban log2ram uptime-kuma pihole-exporter prometheus grafana-server'

# Pi-hole status
ssh admin@192.168.1.5 'pihole status'

# Test blocking
nslookup doubleclick.net 192.168.1.5

# Ansible dry-run
ansible-playbook ansible/site.yml --check -i ansible/inventory.yml

# Backup (from Mac)
bash scripts/backup.sh
```

## Notes for Next Session

- Pi is stable — no immediate work required
- See `POSTPONED.md` for future work (Phases 7-8)
- Session history is in `git log`
