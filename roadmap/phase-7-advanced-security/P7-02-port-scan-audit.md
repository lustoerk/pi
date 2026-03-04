# Port Scan Self-Audit

> **Phase:** 7 | **Task:** 02 | **ID:** P7-02 | **Effort:** low | **Risk:** low

## Goal

Run `nmap` from the Mac against the Pi to audit its exposed attack surface, and add a
periodic self-audit step to the monthly maintenance routine.

## Prerequisites

- [ ] P2-03 — Full Ansible playbook must be verified and committed.

## Context

As packages are installed and services added over time, the Pi's exposed ports can
silently grow. A periodic `nmap` scan from the Mac verifies that only expected ports are
open and no unexpected services are listening. This task runs `nmap` from the Mac (no
installation on the Pi required). The expected open ports on the Pi are: `22` (SSH),
`53` (DNS), `80` (HTTP — Pi-hole web UI redirect), `443` (HTTPS — Pi-hole web UI).
Ports added in later tasks: `3001` (Uptime Kuma, P6-00), `3000` (Grafana, P6-01).
The scan is run from within the LAN (192.168.1.0/24) — WAN exposure is not covered here.

## Steps

### Step 1 — Install nmap on the Mac (if not already installed)

**Where:** Mac

```bash
nmap --version 2>/dev/null || brew install nmap
```

**Expected output:**
```
Nmap version 7.x.x
```

---

### Step 2 — Run a baseline TCP port scan

**Where:** Mac

```bash
nmap -sV -p- --open 192.168.1.5
```

**Expected output (baseline — before Phase 3 monitoring tasks):**
```
Starting Nmap ...
Host is up (0.00xs latency).
Not shown: XXXXX filtered ports

PORT    STATE SERVICE  VERSION
22/tcp  open  ssh      OpenSSH 9.x (protocol 2.0)
53/tcp  open  domain   (Pi-hole dnsmasq)
80/tcp  open  http     lighttpd 1.4.x
443/tcp open  https    lighttpd 1.4.x

Nmap done: 1 IP address (1 host up) scanned in X.XXs
```

**Notes:**
- `-sV` probes service versions (requires sudo on some systems — if it fails, drop `-sV`).
- `-p-` scans all 65535 ports (takes ~2 minutes on LAN).
- `--open` shows only open ports (not filtered/closed).
- If Uptime Kuma (P6-00) is installed, expect port `3001` as well.
- If Grafana (P6-01) is installed, expect port `3000` as well.

---

### Step 3 — Investigate any unexpected open ports

**Where:** Mac / Pi

If the scan shows ports you did not expect (e.g., 8080, 5000, 9090 from the outside):

```bash
# On Pi — see what is listening on an unexpected port (e.g., 8080):
ssh admin@192.168.1.5 'sudo ss -tlnp | grep :8080'
```

**Expected output:** Empty (port not accessible from outside) or the service name.

For each unexpected port:
1. Identify the service: `sudo ss -tlnp | grep :<PORT>`
2. Determine if it should be LAN-accessible. If not, ensure UFW blocks it:
   ```bash
   sudo ufw status | grep <PORT>
   ```
3. If UFW is not blocking it, add a deny rule or restrict to localhost:
   ```bash
   sudo ufw deny <PORT>/tcp
   ```

**Notes:** Prometheus (9090) and pihole-exporter (9617) should bind to `127.0.0.1` only —
they will not appear in an external scan. If they do appear, the bind address in their
service files needs to be corrected.

---

### Step 4 — Run a UDP scan for DNS

**Where:** Mac

```bash
sudo nmap -sU -p 53 192.168.1.5
```

**Expected output:**
```
PORT   STATE SERVICE
53/udp open  domain
```

**Notes:** UDP scanning requires root/sudo on macOS. If you cannot run as root, skip this
step — the TCP DNS check in Step 2 is sufficient to confirm Pi-hole is responding.

---

### Step 5 — Add the port scan to the monthly maintenance checklist

**Where:** Mac

Update `~/Git/pi/README.md` — find the "Monthly Maintenance" section and add:

```
6. `nmap -sV -p- --open 192.168.1.5` (from Mac) — verify no unexpected ports are open.
   Expected open ports: 22, 53, 80, 443 (plus 3000/3001 if Grafana/Uptime Kuma installed).
```

---

### Step 6 — Commit the README update

**Where:** Mac

```bash
cd ~/Git/pi
git add README.md
git commit -m "docs: add port scan step to monthly maintenance"
```

## Verification Checklist

- [ ] `nmap -sV -p- --open 192.168.1.5` completes and shows only expected ports
- [ ] No unexpected ports are open (anything beyond 22, 53, 80, 443, 3000, 3001)
- [ ] `sudo ss -tlnp | grep LISTEN` on Pi shows Prometheus/pihole-exporter bound to 127.0.0.1 only (if installed)
- [ ] README.md updated with port scan step
- [ ] `systemctl is-active pihole-FTL unbound ssh ufw fail2ban` → all `active`

## Rollback

This task makes no changes to the Pi. If UFW deny rules were added for unexpected ports,
review and remove them if they were added in error:

```bash
sudo ufw status numbered
sudo ufw delete <rule_number>
```

## Ansible Integration

**Should this become a role/task?** No — this is an audit/verification step, not
configuration management. Document in README as a manual periodic check.

## Files Modified

| File | Location | Change |
|------|----------|--------|
| `README.md` | repo | monthly maintenance step added |
