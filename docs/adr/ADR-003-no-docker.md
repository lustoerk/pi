# ADR-003: Native systemd services, no Docker

**Date:** 2026-07-29 (retroactive)
**Status:** Accepted

## Context

Pi-hole, Unbound, and supporting services could run as Docker containers or as native systemd units on the host.

## Decision

All services run natively under systemd. No container runtime is installed.

## Consequences

- Simpler stack on a 1.8 GB RAM Pi 4 — no Docker daemon overhead (~100-200MB).
- Ansible manages config files directly; no Dockerfile/compose layer.
- Harder to reproduce the exact environment on a different OS, but Ansible roles handle this.
- No container networking complexity for DNS (port 53 binding is straightforward).
