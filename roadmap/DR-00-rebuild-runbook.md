# Full Rebuild Runbook (Wipe + Restore)

> **ID:** DR-00 | **Effort:** high | **Risk:** high

## Goal

Completely rebuild the Pi from a blank SD card to a fully operational, Ansible-managed state
by running P0-00 through P4-00 in order, then applying the Ansible playbook.

## Prerequisites

- [ ] P0-00–P4-00 task files exist and have been reviewed
- [ ] P1-00–P2-03 are complete — Ansible is installed on the Mac and the playbook passes
- [ ] Mac has `~/Git/pi/` repo cloned and up to date
- [ ] Mac has `mkcert` installed at `/usr/local/bin/mkcert` (v1.4.4 or later)
- [ ] Ansible installed on Mac (`ansible --version` works)
- [ ] Most recent backup exists: `ls ~/Git/pi/backups/` (run `bash ~/Git/pi/scripts/backup.sh` if unsure)

## Context

This runbook is the disaster recovery procedure for the Pi. Use it when:
- The SD card fails or becomes corrupted
- A failed upgrade leaves the Pi in an unbootable state
- Starting fresh after a major configuration error

The runbook assembles all Phase 0 bootstrap tasks in sequence, then runs the Ansible playbook
to verify the final state. The Ansible playbook is idempotent — it can be safely re-run at
any point and will only make changes if something drifts from the desired state.

**Time estimate:** 60–90 minutes end to end (most of which is waiting for flashing, apt
upgrades, and Pi-hole installation).

**Important:** Read each referenced task file before executing it. Do not skip steps or
attempt to combine tasks. The sequence is intentional.

## Steps

### Step 1 — Run a final backup of the old Pi (if it is still accessible)

**Where:** Mac

```bash
bash ~/Git/pi/scripts/backup.sh
```

**Expected output:**
```
[backup] Starting Pi backup...
...
[backup] Done. Archive saved to ~/Git/pi/backups/...
```

**Notes:** Skip this step if the Pi is already unresponsive.

---

### Step 2 — Flash SD card

**Where:** Mac / Physical

Follow all steps in [P0-00: Flash SD Card](b0-flash-sd-card.md).

Key parameters:
- Image: Raspberry Pi OS Lite 64-bit (bookworm)
- Hostname: `pi`
- User: `admin`, temporary password
- SSH key: `~/.ssh/id_rsa.pub`
- Locale: `Europe/Berlin`, keyboard: `de`

**Exit criterion:** `ssh admin@<dhcp-ip> 'hostname'` → `pi`

---

### Step 3 — Set static IP

**Where:** Mac / Pi

Follow all steps in [P0-01: Static IP Configuration](b1-static-ip.md).

**Exit criterion:** `ssh admin@192.168.1.5 'echo OK'` → `OK`

---

### Step 4 — Upgrade to Debian 12 (bookworm)

**Where:** Pi

Follow all steps in [P0-02: Debian 12 Upgrade](b2-debian12-upgrade.md).

**Notes:** If the image from Step 2 is already bookworm, this is a quick `apt update && apt upgrade`.

**Exit criterion:** `ssh admin@192.168.1.5 'lsb_release -cs'` → `bookworm`

---

### Step 5 — Configure unattended security upgrades

**Where:** Pi

Follow all steps in [P3-00: Unattended Security Upgrades](b3-unattended-upgrades.md).

**Exit criterion:** `cat /etc/apt/apt.conf.d/51pi-security` shows both Origins-Pattern entries.

---

### Step 6 — Install Unbound

**Where:** Pi

Follow all steps in [P2-00: Unbound](phase-2-core-dns/P2-00-unbound.md)).

**Exit criterion:** `dig google.com @127.0.0.1 -p 5335 +short` → returns an IP address.

---

### Step 7 — Install Pi-hole

**Where:** Pi

Follow all steps in [P2-01: Pi-hole](phase-2-core-dns/P2-01-pihole.md)).

**Notes:** The Pi-hole installer is interactive (Step 2 of P2-01). Have the upstream DNS
values (`127.0.0.1#5335`, `::1#5335`) ready to enter.

**Exit criterion:** `pihole status` → FTL listening on port 53, blocking enabled.

---

### Step 8 — Install mkcert TLS certificate

**Where:** Mac / Pi

Follow all steps in [P2-02: mkcert TLS Certificate](phase-2-core-dns/P2-02-mkcert-tls.md)).

**Exit criterion:** `curl -s https://pi.hole/admin | head -1` → `<!doctype html>` (no TLS error).

---

### Step 9 — SSH hardening, Fail2ban, UFW

**Where:** Pi

Follow all steps in [P3-01: SSH Hardening + Fail2ban + UFW](b7-ssh-hardening-fail2ban-ufw.md).

**CRITICAL:** Open a second SSH session before running Step 4 (reload sshd).

**Exit criterion:**
- `sudo sshd -T | grep passwordauthentication` → `passwordauthentication no`
- `sudo fail2ban-client status sshd` → jail active
- `sudo ufw status` → active with 4 rules

---

### Step 10 — Deploy scripts and .bashrc

**Where:** Mac / Pi

Follow all steps in [P4-00: Deploy Scripts and .bashrc](b8-deploy-scripts.md).

**Exit criterion:** `bash ~/pi/scripts/check_health.sh` → all services `active`.

---

### Step 11 — Run Ansible check mode

**Where:** Mac

```bash
cd ~/Git/pi/ansible
ansible-playbook site.yml --check --diff
```

**Expected output:**
```
PLAY RECAP ***
raspberrypi : ok=N  changed=0  unreachable=0  failed=0  skipped=0
```

**Notes:** `changed=0` means the Pi is already in the desired state — the bootstrap was
done correctly. If any task shows `changed`, review the diff and resolve the discrepancy
before running the real playbook.

---

### Step 12 — Run Ansible playbook (first real run)

**Where:** Mac

```bash
cd ~/Git/pi/ansible
ansible-playbook site.yml
```

**Expected output:**
```
PLAY RECAP ***
raspberrypi : ok=N  changed=0  unreachable=0  failed=0  skipped=0
```

**Notes:** `failed=0` is the hard requirement. Some `changed` is acceptable on a fresh build
if the Ansible playbook makes minor adjustments, but aim for `changed=0`. If there are
failures, do NOT proceed — diagnose using the role-specific task files (P2-00, P2-01, P3-02).

---

### Step 13 — Run Ansible playbook (idempotency check)

**Where:** Mac

```bash
cd ~/Git/pi/ansible
ansible-playbook site.yml
```

**Expected output:** Identical to Step 12. `changed=0`. A second run must produce no changes.

---

### Step 14 — Run full verification checklist

**Where:** Mac

```bash
ssh admin@192.168.1.5 'pihole status'
```
→ FTL listening on port 53, blocking enabled

```bash
ssh admin@192.168.1.5 'dig google.com @127.0.0.1 +short'
```
→ Returns IP address

```bash
ssh admin@192.168.1.5 'dig ads.google.com @127.0.0.1 +short'
```
→ `0.0.0.0`

```bash
ssh admin@192.168.1.5 'sudo sshd -T | grep passwordauthentication'
```
→ `passwordauthentication no`

```bash
ssh admin@192.168.1.5 'sudo fail2ban-client status sshd'
```
→ jail active, 0 banned

```bash
ssh admin@192.168.1.5 'sudo ufw status'
```
→ `Status: active`

```bash
curl -s https://pi.hole/admin | head -1
```
→ `<!doctype html>`

```bash
ssh admin@192.168.1.5 'systemctl is-active pihole-FTL unbound ssh ufw fail2ban'
```
→ 5 lines, all `active`

---

### Step 15 — Commit rebuild completion

**Where:** Mac

```bash
cd ~/Git/pi
git add ROADMAP.md
git commit -m "roadmap: mark DR-00 complete (rebuild verified)"
```

---

## Verification Checklist

- [ ] `ansible-playbook site.yml` → `failed=0` (first run)
- [ ] `ansible-playbook site.yml` → `changed=0` (second run — idempotency confirmed)
- [ ] `pihole status` → FTL on port 53, blocking enabled
- [ ] `dig ads.google.com @192.168.1.5 +short` → `0.0.0.0`
- [ ] `sudo sshd -T | grep passwordauthentication` → `passwordauthentication no`
- [ ] `sudo fail2ban-client status sshd` → SSH jail active
- [ ] `sudo ufw status` → active, 4 rules
- [ ] `curl -s https://pi.hole/admin | head -1` → HTML (TLS cert valid)
- [ ] `systemctl is-active pihole-FTL unbound ssh ufw fail2ban` → all `active`

## Rollback

There is no partial rollback for this runbook — it is a full rebuild. If any step fails:

1. Diagnose using the step-specific task file.
2. If the issue cannot be resolved, re-flash the SD card (Step 2) and start over.
3. Keep the backup from Step 1 — it can be used to restore Pi-hole settings via
   `pihole -a -t` (import teleporter backup) after Step 7.

## Ansible Integration

**Should this become a role/task?** No — this is a meta-runbook that orchestrates all other
tasks. The Ansible playbook (`ansible-playbook site.yml`) is the final step, not a replacement
for the manual bootstrap.

## Files Modified

| File | Location | Change |
|------|----------|--------|
| All files from P0-00–P4-00 | Pi | Re-created from scratch |
| `ROADMAP.md` | repo | DR-00 marked complete |
