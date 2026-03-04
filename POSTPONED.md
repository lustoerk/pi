# Postponed Work

This document tracks work that has been documented but not yet implemented. These tasks are preserved for future reference but are not currently scheduled.

**Last updated:** 2026-03-04

---

## Phase 7 — Advanced Security

> Community threat intelligence and key hygiene.

### P7-00: CrowdSec
**Status:** Documented in `roadmap/phase-7-advanced-security/P7-00-crowdsec.md`

Install CrowdSec alongside Fail2ban for community-driven threat intelligence and shared blocklists.

**Value:**
- Adds crowdsourced threat intelligence beyond local Fail2ban rules
- Provides community blocklists for known bad actors
- Can share attack patterns with security community

**Prerequisites:**
- Fail2ban already active (P3-01 complete)
- ntfy.sh notifications working (P3-03 complete)

**Postponed because:** Current Fail2ban + UFW setup provides adequate protection for home network

---

### P7-01: SSH Key Rotation
**Status:** Documented in `roadmap/phase-7-advanced-security/P7-01-ssh-key-rotation.md`

Implement annual SSH key rotation using Ed25519 keys and document the rotation process.

**Value:**
- Reduces risk from compromised long-term keys
- Ensures use of modern Ed25519 algorithm
- Establishes key rotation cadence

**Prerequisites:**
- Current SSH key-based auth working (P3-01 complete)
- Backup access method confirmed

**Postponed because:** Current keys are secure; rotation is preventive maintenance

---

### P7-02: Port Scan Self-Audit
**Status:** Documented in `roadmap/phase-7-advanced-security/P7-02-port-scan-audit.md`

Run periodic nmap scans from an external host to verify only expected ports are exposed.

**Value:**
- Validates firewall rules are working as intended
- Identifies unexpected open ports
- Provides security audit trail

**Prerequisites:**
- UFW configured (P3-02 complete)
- External scanning host available

**Postponed because:** UFW rules are well-tested; low priority for home network

---

## Phase 8 — Networking

> VPN access and storage upgrade.

### P8-00: WireGuard VPN Server
**Status:** Documented in `roadmap/phase-8-networking/P8-00-wireguard-vpn.md`

Deploy WireGuard VPN server on the Pi for secure remote access to LAN and DNS.

**Value:**
- Secure remote access to Pi-hole from outside LAN
- Encrypts all traffic from remote devices
- Can be used on mobile devices

**Prerequisites:**
- Port forwarding on router (UDP 51820)
- Dynamic DNS or static IP for remote access

**Postponed because:** Current setup meets needs; remote access not currently required

---

### P8-01: Selective VPN Routing
**Status:** Documented in `roadmap/phase-8-networking/P8-01-selective-vpn-routing.md`

Implement selective VPN routing via NordLynx (WireGuard) for specific devices.

**Value:**
- Route specific devices through VPN while others use direct connection
- Bypass geo-restrictions for streaming devices
- Maintain local DNS (Pi-hole) while using VPN

**Prerequisites:**
- P8-00 (WireGuard server) must be complete
- NordVPN subscription

**Postponed because:** Depends on P8-00; not needed without VPN use case

---

### P8-02: SSD Boot Migration
**Status:** Documented in `roadmap/phase-8-networking/P8-02-ssd-boot.md`

Migrate from SD card to USB SSD boot for better performance and reliability.

**Value:**
- Better performance than SD card
- Higher reliability for long-term operation
- Larger storage capacity

**Prerequisites:**
- Compatible USB SSD and enclosure
- EEPROM updated to support USB boot

**Postponed because:** Current SD card setup is stable; adds hardware complexity

---

## Other Postponed Work

### P5-01: Local DNS Records for LAN Devices
**Status:** Documented in `roadmap/phase-5-dns-tuning/P5-01-local-dns-records.md`

Configure local DNS records for LAN devices using `.hole` domain.

**Value:**
- Access LAN devices by name instead of IP
- Consistent naming convention for home network
- Integration with Pi-hole DNS

**Prerequisites:**
- Inventory of LAN devices and their IPs
- FritzBox DHCP leases configured with hostnames

**Postponed because:** Requires manual inventory of devices; can be done via Pi-hole web UI when needed

**How to do manually:**
1. Open Pi-hole web UI → Local DNS → DNS Records
2. Add entries like: `nas.hole` → `192.168.1.10`
3. Test with `dig nas.hole @192.168.1.5`

---

### DR-00: Disaster Recovery Runbook
**Status:** Documented in `roadmap/DR-00-rebuild-runbook.md`

Create comprehensive disaster recovery documentation.

**Value:**
- Step-by-step rebuild procedure
- Full system documentation
- Recovery time objectives

**Contents:**
- Phase 0 manual steps (flash, static IP, upgrade)
- Ansible playbook execution
- Post-Ansible manual steps (mkcert TLS)
- Data restoration procedures
- Verification checklist

**Postponed because:** Current documentation in README + ROADMAP is sufficient for rebuild

---

### CB-00: Cloud Backup via rclone + Backblaze B2
**Status:** Documented in `roadmap/CB-00-cloud-backup.md`

Implement automated cloud backup to Backblaze B2 using rclone.

**Value:**
- Off-site backup protection
- Versioned backups
- Low cost for small datasets

**Prerequisites:**
- Backblaze B2 account
- rclone configured with encryption

**Postponed because:** Local backup via `backup.sh` is sufficient for current needs

---

## Decision Log

| Date | Decision | Reason |
|------|----------|--------|
| 2026-03-04 | Postpone Phases 7-8 | Current setup stable and meets needs; these are enhancements |
| 2026-03-04 | Skip P5-01 automation | Requires device-specific knowledge; easily done via web UI |
| 2026-03-04 | Defer DR-00 | README + ROADMAP provide sufficient rebuild guidance |
| 2026-03-04 | Defer CB-00 | Local backup sufficient; cloud backup nice-to-have |

---

## When to Resume

Consider implementing postponed work when:

1. **Security needs increase:** If Pi is exposed to internet or threat model changes, implement P7-00 (CrowdSec)
2. **Remote access needed:** If you need DNS/ad-blocking while traveling, implement P8-00 (WireGuard)
3. **Hardware failure:** If SD card shows errors, implement P8-02 (SSD boot)
4. **Compliance requirement:** If audit requirements mandate key rotation, implement P7-01
5. **Backup strategy review:** If local backup proves insufficient, implement CB-00 (cloud backup)

---

## Notes

- All task files are preserved in `roadmap/` for future reference
- Implementation can resume at any time by opening the relevant task file
- Prerequisites listed in each task file should be verified before starting
- Ansible roles for Phases 7-8 do not yet exist and would need to be created
