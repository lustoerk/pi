# ADR-004: Ansible manages config, not OS provisioning

**Date:** 2026-07-29 (retroactive)
**Status:** Accepted

## Context

The Pi's OS could be provisioned automatically (PXE boot, cloud-init, Ansible pull) or manually (flash SD card, SSH in, run Ansible push).

## Decision

OS is flashed manually. Ansible runs from the Mac in push mode to converge config, packages, and services. Ansible does not handle SD card imaging, partitioning, or first-boot setup.

## Consequences

- Bootstrap requires manual steps (flash, set static IP, copy SSH key) before Ansible takes over.
- Simpler Ansible roles — no boot-time orchestration, no inventory bootstrapping.
- Rebuilding from scratch takes ~15 minutes of manual work before `ansible-playbook site.yml`.
