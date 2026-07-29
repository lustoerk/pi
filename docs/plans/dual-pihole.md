# Plan: Dual Pi-hole (Active/Active DNS)

**Status:** Not started
**Prerequisite:** Pi 4 powered from wall outlet (not FritzBox USB)
**Hardware:** Raspberry Pi 3B+ (purchased, not yet provisioned)

## Goal

Two Pi-holes serving DNS, both advertised by the FritzBox. If either Pi dies, clients automatically use the other. No manual failover.

## Architecture

```
FritzBox (DHCP) ──advertises──→ DNS1: 192.168.1.5 (Pi 4, primary)
                                DNS2: 192.168.1.6 (Pi 3B+, secondary)

Each Pi runs independently:
  Pi-hole (port 53) → Unbound (port 5335) → Root DNS servers
```

DNS is inherently active/active — clients query whichever server responds. No failover protocol needed. Both Pi-holes maintain their own gravity database.

## Repo refactor

### Inventory: single host → two hosts

```yaml
# ansible/inventory.yml
all:
  children:
    pi:
      hosts:
        pihole-primary:
          ansible_host: 192.168.1.5
          ansible_user: admin
          ansible_ssh_private_key_file: ~/.ssh/id_rsa
          ansible_python_interpreter: /usr/bin/python3
        pihole-secondary:
          ansible_host: 192.168.1.6
          ansible_user: admin
          ansible_ssh_private_key_file: ~/.ssh/id_rsa_pi3b
          ansible_python_interpreter: /usr/bin/python3
```

### Host vars (new)

```yaml
# ansible/host_vars/pihole-primary.yml
pi_hostname: pihole-primary

# ansible/host_vars/pihole-secondary.yml
pi_hostname: pihole-secondary
```

### Template changes

- `pihole.toml.j2`: move `pwhash` to a vault variable so both Pi-holes share the same web UI password (or differ — decide at execution time)
- Everything else (blocklists, Unbound upstream, blocking mode, cache, rate limits) is identical — no changes needed

### What stays the same

- `site.yml` targets group `pi` — adding a second host just works
- All three roles (pihole, unbound, security) have no host-specific logic
- Unbound config is localhost-only — identical on both
- UFW rules use `pi_lan_subnet_v4` — generic
- fail2ban, SSH hardening, Log2RAM, maintenance timer — all generic

### Docs to update

- `docs/network/addressing.md` — add `.6` reservation for Pi 3B+
- `scripts/backup.sh` — loop over both hosts or accept host arg
- `README.md` — mention dual-Pi setup
- `AGENTS.md` — add second host

## Gravity sync

Options (decide at execution time):
1. **Independent gravity** — both Pi-holes pull the same 3 adlists on their own monthly timer. Simple, no sync needed. Regex filters diverge unless managed by Ansible (they currently aren't).
2. **Gravity Sync** — third-party tool that replicates gravity.db between Pi-holes. More moving parts. Only needed if you want regex/whitelist/blacklist changes on one Pi to auto-propagate.

Recommendation: start with independent gravity. The adlists are identical (Ansible-managed), so gravity will be nearly identical. Add Gravity Sync later only if manual whitelist/blacklist drift becomes a problem.

## Bootstrap steps (when ready)

1. Flash Pi 3B+ with Raspberry Pi OS Lite 64-bit (headless, SSH enabled, key-based auth)
2. Configure static IP `192.168.1.6/24` on eth0
3. Run `ansible-playbook site.yml --limit pihole-secondary` to converge
4. Generate mkcert TLS cert for the secondary (SAN: `192.168.1.6`)
5. On FritzBox: add `192.168.1.6` as secondary DNS server
6. Verify: `dig @192.168.1.5 google.com` and `dig @192.168.1.6 google.com` both resolve
7. Verify: unplug primary → clients still resolve via secondary

## Pi 3B+ considerations

- 1 GB RAM (vs 1.8 GB on Pi 4) — sufficient for Pi-hole + Unbound
- No USB-C — uses micro-USB for power (5V @ 2.5A official PSU)
- 100 Mbit Ethernet (vs Gigabit on Pi 4) — irrelevant for DNS
- Slightly slower CPU (1.4 GHz vs 1.5 GHz) — irrelevant for DNS
