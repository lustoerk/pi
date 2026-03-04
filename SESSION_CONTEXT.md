# Session Context

This file captures the current state of work for resuming between sessions. Update this at the end of every session.

## Current Focus

**Phase:** 2 - Core DNS  
**Task:** P2-03 - Verify full playbook idempotency  
**Status:** Completed  

## Work Completed This Session

- [x] Phase 0 archived to `history/`
- [x] Directory structure created (`ansible/`, `history/`)
- [x] Paths standardized to relative references
- [x] ROADMAP.md updated with current status
- [x] SESSION_CONTEXT.md created
- [x] P1-00: Ansible installed on Mac (version 2.20.3)
- [x] P1-00: SSH connectivity verified
- [x] P1-00: Ansible ping to Pi successful (pong received)
- [x] P1-00: community.general collection installed
- [x] P1-01: Created `ansible/inventory.yml` with Pi host definition
- [x] P1-01: Inventory parsing verified (JSON output valid)
- [x] P1-01: Connectivity test via inventory successful
- [x] P2-00: Unbound role created and applied

## Blockers / Issues

None currently.

- [x] P2-01: Pi-hole role created and applied
- [x] P2-02: mkcert TLS certificate installed

- [x] P2-03: Playbook verification completed

## Next Steps

1. Verify HTTPS works (`curl -skL https://pi.hole/admin | head -5`)
2. Proceed to Phase 2 – verification step (P2-03)

## Notes for Next Session

- Inventory file ready at `ansible/inventory.yml`
- Can test with: `ansible pi -i ansible/inventory.yml -m ping`
- SSH key: ~/.ssh/id_rsa_pi
- Working directory: /Users/lucas/IdeaProjects/pi

## Notes for Next Session

- Pi is already manually configured with Pi-hole, Unbound, SSH hardening
- This roadmap captures manual config into Ansible roles
- Don't modify Pi directly; create Ansible roles instead
- Scripts in `scripts/` are legacy; will be replaced by roles

---

## Session History (Reverse Chronological)

### 2026-03-04 - Initial Setup
- Created repo structure
- Documented migration strategy
- Moved Phase 0 to history
- Next: Install Ansible (P1-00)
