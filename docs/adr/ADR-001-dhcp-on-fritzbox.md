# ADR-001: DHCP remains on the FritzBox

**Date:** 2026-07-28
**Status:** Accepted

## Decision

DHCP stays on the FritzBox 7530 AX. No client IP reservations are managed by Pi-hole.

## Rationale

The FritzBox is always-on, has no SD card failure mode, and never reboots for Ansible runs. Moving DHCP to the single SD-backed Pi would be a resilience downgrade with no concrete pain to justify it.

## Consequences

- Pi-hole's built-in DHCP server stays disabled (`active = false`).
- All DHCP pool and static-lease scaffolding has been removed from the Pi-hole Ansible role.
- Client DNS is configured on the FritzBox to point at `192.168.1.5` (Pi-hole).
