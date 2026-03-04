# Migration History

This directory contains completed phases and historical documentation of the Pi's manual setup.

## Structure

- **`phase-0-pre-ansible/`** — Initial hardware setup and OS installation (completed manually before Ansible migration began)
- **`phase-1-ansible-foundation/`** — Ansible control node setup (reserved for future use)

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

### Phase 1: In Progress
Ansible control node setup is the current focus. See `roadmap/phase-1-ansible-foundation/` for active tasks.

### Phases 2-8: Planned
All remaining phases are in `roadmap/` awaiting execution.

## Viewing Historical Tasks

To see what was done in a completed phase:

```bash
ls history/phase-0-pre-ansible/
```

Task files in `/history` are read-only references. Do not modify them — they represent the state at time of completion.
