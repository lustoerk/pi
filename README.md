# Raspberry Pi Network Services

_Last update: 2025-09-22_

## Current Overview
- Role: Home DNS ad-blocker and recursive resolver for the LAN
- Hardware: Raspberry Pi 4 Model B Rev 1.1
- OS: Debian GNU/Linux 11 (bullseye) 64-bit; kernel 6.1.21-v8+
- Hostname: `pi`
- Network: Static IP `192.168.1.5/24` on `eth0` via `/etc/dhcpcd.conf`; gateway `192.168.1.1`; local DNS loopback `127.0.0.1`
- Access: `ssh admin@192.168.1.5` (key-based authentication; host key refreshed 2025-09-22)

## Services
### Pi-hole
- Installed via the `pihole-meta` package; running directly on the host (Docker not present)
- Versions (`pihole -v`): Core v6.1.4, Web v6.2.1, FTL v6.2.3
- Service `pihole-FTL.service` enabled and active (`/etc/systemd/system/pihole-FTL.service`)
- Upstream resolvers defined in `/etc/pihole/pihole.toml` as `127.0.0.1#5335` and `::1#5335` (Unbound)
- DNSSEC, EDNS Client Subnet, ESNI blocking, and CNAME deep inspection enabled
- DHCP is done by the FritzBox at `192.168.1.1`
- Local domain set to `lan`; reverse lookups for `192.168.1.0/24` delegated to `192.168.1.1 (fritz.box)`
- `pihole status` reports blocking enabled. Web UI reachable on http://192.168.1.5/admin and https://192.168.1.5:8443 (certificate at `/etc/pihole/tls.pem`)
- Key files: `/etc/pihole/pihole.toml`, `/var/log/pihole/*`, `/etc/systemd/system/pihole-FTL.service`

### Unbound
- Package version 1.13.1 (`unbound 1.13.1-1+deb11u5`); binary at `/usr/sbin/unbound`.
- Service `unbound.service` enabled and running; listens on localhost port 5335.
- Pi-hole specific config stored in `/etc/unbound/unbound.conf.d/pi-hole.conf` (loopback interfaces, DNSSEC hardening, private-address filters, EDNS buffer set to 1232).
- Root trust anchor maintained via `/var/lib/unbound/root.key` through systemd helpers.

### Other Tooling
- Docker/Portainer, WireGuard, Fail2ban, and Log2RAM are not installed at present.
- No other network services detected; revisit if additional tooling is added later.

### Firewall (UFW)
- Managed by `/usr/sbin/ufw`; configured using `scripts/configure_ufw.sh` (run with `sudo bash scripts/configure_ufw.sh`).
- Default policy: deny inbound, allow outbound; logging enabled (low).
- Allowed LAN ingress:
  - IPv4 `192.168.1.0/24`: SSH (`22/tcp`), DNS (`53/tcp,udp`), Pi-hole UI (`80/tcp`, `8443/tcp`).
  - IPv6 `/64` prefixes detected on `eth0` (currently `fdc4:edf6:c7c5:0::/64` ULA and `2003:ef:2f2f:c600::/64` global) with identical allowances.
- Re-run the script after prefix changes or topology updates; verify with `sudo ufw status verbose`.

## Requirements & Access
- SSH: `ssh admin@192.168.1.5` using your `~/.ssh/id_rsa` key. Ensure the host key fingerprint matches (`ssh-keygen -F 192.168.1.5`).
- System maintenance:
  - OS/Unbound: `sudo apt update && sudo apt upgrade`.
  - Pi-hole: `pihole -up`.
  - Service control: `sudo systemctl restart pihole-FTL` or `sudo systemctl restart unbound` when applying config changes.
- Backups: Manual Pi-hole exports available (Teleporter ZIP, e.g., `pi-hole_pi_teleporter_2025-09-10_22-44-33_CEST.zip`). Automations not documented.

## Notable Configuration Files
- `/etc/dhcpcd.conf` – static IP, gateway, and DNS loopback configuration.
- `/etc/pihole/pihole.toml` – Pi-hole runtime configuration (changes annotated with `### CHANGED`).
- `/etc/unbound/unbound.conf.d/pi-hole.conf` – recursive resolver settings used by Pi-hole.
- `/etc/systemd/system/pihole-FTL.service` – Pi-hole service definition.
- `/lib/systemd/system/unbound.service` – Unbound service definition.

## Items To Clarify / Capture Later
- Decide on firewall and intrusion prevention strategy (UFW, Fail2ban, PSAD, etc.).
- Define regular backup and restore process (Teleporter schedule, config snapshots, SD card cloning).
- Record hardware maintenance details (SD card size/age, power supply, cooling, spare parts).
- Note any automation for gravity updates (`pihole -g`) or OS unattended upgrades if enabled in future.

## Legacy References
Curated resources from earlier notes that remain helpful:
- Pi-hole + Unbound walkthrough: https://medium.com/@puhuresi/how-to-install-pi-hole-and-unbound-a-beginners-guide-285456141ed3
- Pi-hole and LAN hostname guidance: https://discourse.pi-hole.net/t/howto-using-pi-hole-as-lan-dns-server/533
- WireGuard on Raspberry Pi: https://github.com/adrianmihalko/raspberrypiwireguard/blob/master/README.md
- Security hardening references: https://www.thomas-krenn.com/de/wiki/Absicherung_eines_Debian_Servers, https://github.com/imthenachoman/How-To-Secure-A-Linux-Server
- IPv6 notes for Pi-hole + Fritz!Box: https://adminforge.de/dns/pi-hole-ipv6-und-die-fritzbox/
- Pi-hole Docker documentation (for comparison if containerizing later): https://github.com/pi-hole/docker-pi-hole
