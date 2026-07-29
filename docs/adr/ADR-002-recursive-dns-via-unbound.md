# ADR-002: Recursive DNS via Unbound instead of forwarding

**Date:** 2026-07-29 (retroactive)
**Status:** Accepted

## Context

Pi-hole needs an upstream DNS resolver. The two options are forwarding to a third-party resolver (Cloudflare 1.1.1.1, Google 8.8.8.8) or running a local recursive resolver that queries root servers directly.

## Decision

Run Unbound as a local recursive resolver on localhost:5335. No third-party DNS involved.

## Consequences

- All DNS queries are resolved from root servers — no query data shared with Cloudflare/Google.
- First-query latency is higher (~50-100ms vs ~10-20ms for a forwarder), mitigated by Unbound's prefetch and Pi-hole's 10k-entry cache.
- Adds a service to maintain (Unbound updates, config).
- DNSSEC validation happens locally in Unbound.
