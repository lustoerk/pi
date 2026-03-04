# Raspberry Pi Network Services

_Last update: 2026-03-04_

## Current Overview
- Role: Home DNS ad-blocker and recursive resolver for the LAN
- Hardware: Raspberry Pi 4 Model B Rev 1.1
- OS: Debian GNU/Linux 12 (bookworm) 64-bit; kernel 6.1.21-v8+
- Hostname: `pi`
- Network: Static IP `192.168.1.5/24` on `eth0` via `/etc/dhcpcd.conf`; gateway `192.168.1.1`; local DNS loopback `127.0.0.1`
- Access: `ssh admin@192.168.1.5` (key-based authentication; host key refreshed 2025-09-22)

## Hardware

| Component | Details |
|-----------|---------|
| Board | Raspberry Pi 4 Model B Rev 1.1 |
| Revision | b03111 |
| RAM | 1.8 GB |
| SD card | SC64G (SanDisk Ultra) — 64GB |
| SD card manufacturer ID | 0x000003 |
| SD card OEM ID | 0x5344 |
| Power supply | Official Raspberry Pi USB-C Power Supply 5.1V 3A PSU |
| Case | Official Raspberry Pi 4 Case (red/white) |
| Cooling | Passive heatsinks |
| Typical idle temp | Check with `vcgencmd measure_temp` on Pi |
| Throttle state | Check with `vcgencmd get_throttled` on Pi |

### Replacement parts
- **SD card**: SanDisk Ultra microSDXC 64GB (or equivalent Class 10/UHS-I)
- **PSU**: Official Raspberry Pi USB-C Power Supply 5.1V 3A (or equivalent 5V 3A USB-C)
- **Board**: Raspberry Pi 4 Model B 2GB/4GB/8GB variants

## Services
### Pi-hole
- Installed via the `pihole-meta` package; running directly on the host (Docker not present)
- Versions (`pihole -v`): Core v6.4, Web v6.4.1, FTL v6.5
- Service `pihole-FTL.service` enabled and active (`/etc/systemd/system/pihole-FTL.service`)
- Upstream resolvers defined in `/etc/pihole/pihole.toml` as `127.0.0.1#5335` and `::1#5335` (Unbound)
- DNSSEC, EDNS Client Subnet, ESNI blocking, and CNAME deep inspection enabled
- DHCP is done by the FritzBox at `192.168.1.1`
- Local domain set to `hole`; reverse lookups for `192.8.0/24` delegated to `192.168.1.1 (fritz.box)`
- `pihole status` reports blocking enabled. Web UI: `http://pi.hole` (redirects to HTTPS) → `https://pi.hole/admin`; also reachable via `https://192.168.1.5/admin`
- TLS: mkcert-issued cert at `/etc/pihole/tls.pem`; covers `pi.hole`, `pi.local`, `192.168.1.5`; valid until Jun 2028. `validity = 0` prevents Pi-hole from auto-regenerating it. Mac trust: run `mkcert -install` once. mkcert CA on Pi at `/usr/local/share/ca-certificates/mkcert-local-ca.crt`.
- Key files: `/etc/pihole/pihole.toml`, `/var/log/pihole/*`, `/etc/systemd/system/pihole-FTL.service`

### Unbound
- Package version 1.17.1 (`unbound 1.17.1-2+deb12u4`); binary at `/usr/sbin/unbound`.
- Service `unbound.service` enabled and running; listens on localhost port 5335.
- Pi-hole specific config stored in `/etc/unbound/unbound.conf.d/pi-hole.conf` (loopback interfaces, DNSSEC hardening, private-address filters, EDNS buffer set to 1232).
- Root trust anchor maintained via `/var/lib/unbound/root.key` through systemd helpers.

## Other Tooling
- **Fail2ban** installed (`fail2ban` v0.11.2); SSH jail active — 3 failures in 10 min → 1h ban. Config: `/etc/fail2ban/jail.local`.
- **Log2RAM** installed; journals stored in tmpfs (128M) to reduce SD card wear. Config: `/etc/log2ram.conf`.
- Docker/Portainer and WireGuard are not installed at present.

## Firewall (UFW)
- Managed by `/usr/sbin/ufw`; configured using `scripts/configure_ufw.sh` (run with `sudo bash scripts/configure_ufw.sh`).
- Default policy: deny inbound, allow outbound; logging enabled (low).
- SSH hardened via `/etc/ssh/sshd_config.d/99-hardening.conf`: password auth disabled, `AllowUsers admin`, `PermitRootLogin no`, `LoginGraceTime 30`, `MaxAuthTries 3`.
- Allowed LAN ingress:
  - IPv4 `192.168.1.0/24`: SSH (`22/tcp`), DNS (`53/tcp,udp`), Pi-hole UI (`80/tcp`, `443/tcp`).
  - IPv6 `/64` prefixes detected on `eth0` (currently `fdc4:edf6:c7c5:0::/64` ULA and `2003:ef:2f2f:c600::/64` global) with identical allowances.
- Re-run the script after prefix changes or topology updates; verify with `sudo ufw status verbose`.

## Requirements & Access
- SSH: `ssh admin@192.168.1.5` using your `~/.ssh/id_rsa` key (password auth is disabled). Ensure the host key fingerprint matches (`ssh-keygen -F 192.168.1.5`).
- Unattended security upgrades: enabled via `/etc/apt/apt.conf.d/20auto-upgrades` + `51pi-security` (Debian Security + Raspberry Pi Foundation only; no auto-reboot).
- Service control: `sudo systemctl restart pihole-FTL` or `sudo systemctl restart unbound` when applying config changes.

## Maintenance Scripts
All scripts live in `scripts/` and should be kept in sync with the Pi via git.

| Script | Where to run | Purpose |
|---|---|---|
| `scripts/backup.sh` | Mac | rsync Pi-hole config files to `~/backups/pi/` (Pi-hole v6 removed the teleporter CLI) |
| `scripts/update.sh` | Pi (sudo) | OS upgrade + `pihole -up` + gravity update + service check |
| `scripts/check_health.sh` | Pi | Versions, disk, memory, throttle, Fail2ban bans, UFW rules |
| `scripts/configure_ufw.sh` | Pi (sudo) | Re-apply UFW rules after IPv6 prefix changes |

**Automated Maintenance:**
A systemd timer runs `update.sh` automatically on the first Sunday of each month at 03:00 (with 30-minute random delay). Check timer status: `systemctl list-timers pi-maintenance.timer`. View logs: `journalctl -u pi-maintenance.service`.

**Recommended monthly routine (manual):**
1. `bash ./scripts/backup.sh` (from Mac)
2. `ssh admin@192.168.1.5 'bash ~/pi/scripts/check_health.sh'`
3. `sudo vcgencmd get_throttled` on Pi — confirm `0x0`
4. Review Pi-hole Top Blocked Domains in the web UI

## Notable Configuration Files
- `/etc/dhcpcd.conf` – static IP, gateway, and DNS loopback configuration.
- `/etc/pihole/pihole.toml` – Pi-hole runtime configuration (changes annotated with `### CHANGED`).
- `/etc/unbound/unbound.conf.d/pi-hole.conf` – recursive resolver settings used by Pi-hole.
- `/etc/systemd/system/pihole-FTL.service` – Pi-hole service definition.
- `/lib/systemd/system/unbound.service` – Unbound service definition.

## Items To Clarify / Capture Later
- Record hardware details: SD card size/age, power supply model, cooling, spare parts.
- Consider Log2RAM to reduce SD card wear (writes journal to tmpfs, flushes hourly).
- SSD boot migration (USB SSD boot) – concept from roadmap P8-02, now archived; keep as a future idea.

## Legacy References
Curated resources from earlier notes that remain helpful:
- Pi-hole + Unbound walkthrough: https://medium.com/@puhuresi/how-to-install-pi-hole-and-unbound-a-beginners-guide-285456141ed3
- Pi-hole and LAN hostname guidance: https://discourse.pi-hole.net/t/howto-using-pi-hole-as-lan-dns-server/533
- WireGuard on Raspberry Pi: https://github.com/adrianmihalko/raspberrypiwireguard/blob/master/README.md
- Security hardening references: https://www.thomas-krenn.com/de/wiki/Absicherung_eines_Debian_Servers, https://github.com/imthenachoman/How-To-Secure-A-Linux-Server
- IPv6 notes for Pi-hole + Fritz!Box: https://adminforge.de/dns/pi-hole-ipv6-und-die-fritzbox/
- Pi-hole Docker documentation (for comparison if containerizing later): https://github.com/pi-hole/docker-pi-hole