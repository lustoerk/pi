# SSH Hardening + Fail2ban + UFW

> **Phase:** 3 | **Task:** 01 | **ID:** P3-01 | **Effort:** medium | **Risk:** medium

## Goal

Harden SSH (disable password auth, restrict users), install Fail2ban (ban brute-force
attempts), and configure UFW (block all inbound except LAN-specific ports).

## Prerequisites

- [ ] P2-01 — Pi-hole is installed (UFW rules must allow DNS port 53).
  - **Verify:** `ssh admin@192.168.1.5 'systemctl is-active pihole-FTL'` returns `active`
  - **Verify:** `ssh admin@192.168.1.5 'pihole -v'` shows Core version

## Context

This task tightens access to the Pi. The three components work together:
- **SSH hardening** prevents password brute-force and limits login to the `admin` user.
- **Fail2ban** automatically bans IPs that fail SSH authentication (3 failures in 10 min → 1h ban).
- **UFW** blocks all inbound traffic except specific ports from the LAN subnet `192.168.1.0/24`.

**CRITICAL:** Before reloading `sshd`, open a second SSH session. If the new config has an
error, you would otherwise be locked out. The `sshd -t` syntax check reduces this risk, but
the second session is a safety net.

The `configure_ufw.sh` script from the repo handles UFW setup. Deploy it to the Pi first, or
paste its contents directly. The script is idempotent.

## Steps

### Step 1 — Write the SSH hardening config

**Where:** Pi

```bash
sudo tee /etc/ssh/sshd_config.d/99-hardening.conf <<'EOF'
# Hardening applied 2026-03-04
PasswordAuthentication no
PermitRootLogin no
AllowUsers admin
LoginGraceTime 30
MaxAuthTries 3
X11Forwarding no
EOF
```

**Expected output:** (the file contents echoed back by tee)

---

### Step 2 — Validate sshd config syntax

**Where:** Pi

```bash
sudo sshd -t
```

**Expected output:** (no output — silent success means no errors)

**Notes:** Any output means there is a syntax error. Do NOT proceed to Step 4 until this
passes silently. Re-check the file written in Step 1 for typos.

---

### Step 3 — Open a second SSH session

**Where:** Mac (new terminal window/tab)

```bash
ssh admin@192.168.1.5
```

**Expected output:**
```
admin@pi:~$
```

**Notes:** Keep this second session open throughout Steps 4 and 5. If reloading sshd causes
problems, use this session to diagnose and fix without being locked out.

---

### Step 4 — Reload sshd

**Where:** Pi (first session)

```bash
sudo systemctl reload ssh
```

**Expected output:** (no output — silent success)

---

### Step 5 — Verify the hardening is active

**Where:** Pi (second session, or re-SSH from Mac)

```bash
sudo sshd -T | grep -E 'passwordauthentication|permitrootlogin|allowusers|maxauthtries'
```

**Expected output:**
```
passwordauthentication no
permitrootlogin no
allowusers admin
maxauthtries 3
```

Close the second session once confirmed.

---

### Step 6 — Install Fail2ban

**Where:** Pi

```bash
sudo apt install fail2ban -y
```

**Expected output:**
```
Reading package lists... Done
...
Setting up fail2ban (1.0.x-...) ...
```

---

### Step 7 — Write the Fail2ban jail configuration

**Where:** Pi

```bash
sudo tee /etc/fail2ban/jail.local <<'EOF'
[DEFAULT]
bantime  = 1h
findtime = 10m
maxretry = 3
backend  = systemd

[sshd]
enabled  = true
port     = ssh
logpath  = %(sshd_log)s
backend  = systemd
EOF
```

**Expected output:** (the file contents echoed back by tee)

---

### Step 8 — Enable and start Fail2ban

**Where:** Pi

```bash
sudo systemctl enable --now fail2ban
```

**Expected output:**
```
Synchronizing state of fail2ban.service ...
```

---

### Step 9 — Verify Fail2ban SSH jail is active

**Where:** Pi

```bash
sudo fail2ban-client status sshd
```

**Expected output:**
```
Status for the jail: sshd
|- Filter
|  |- Currently failed: 0
|  |- Total failed:     0
|  `- Journal matches:  _SYSTEMD_UNIT=ssh.service
`- Actions
   |- Currently banned: 0
   |- Total banned:     0
   `- Banned IP list:
```

---

### Step 10 — Configure UFW

**Where:** Mac

First, rsync the scripts directory to the Pi if not already done:

```bash
rsync -av ../../scripts/ admin@192.168.1.5:~/pi/scripts/
```

**Expected output:**
```
sending incremental file list
configure_ufw.sh
...
sent X bytes  received X bytes
```

Then run the UFW configuration script:

**Where:** Pi

```bash
bash ~/pi/scripts/configure_ufw.sh
```

**Expected output:**
```
Default: deny (incoming), allow (outgoing), disabled (routed)
...
Rules updated
Rules updated (v6)
Status: active
...
To                         Action      From
--                         ------      ----
22/tcp                     ALLOW IN    192.168.1.0/24
53/udp                     ALLOW IN    192.168.1.0/24
80/tcp                     ALLOW IN    192.168.1.0/24
443/tcp                    ALLOW IN    192.168.1.0/24
```

**Notes:** If the `configure_ufw.sh` script is not available, run these commands manually:

```bash
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow from 192.168.1.0/24 to any port 22 proto tcp
sudo ufw allow from 192.168.1.0/24 to any port 53 proto udp
sudo ufw allow from 192.168.1.0/24 to any port 80 proto tcp
sudo ufw allow from 192.168.1.0/24 to any port 443 proto tcp
sudo ufw --force enable
```

---

### Step 11 — Verify UFW status

**Where:** Pi

```bash
sudo ufw status verbose
```

**Expected output:**
```
Status: active
Logging: on (low)
Default: deny (incoming), allow (outgoing), disabled (routed)
New profiles: skip

To                         Action      From
--                         ------      ----
22/tcp                     ALLOW IN    192.168.1.0/24
53/udp                     ALLOW IN    192.168.1.0/24
80/tcp                     ALLOW IN    192.168.1.0/24
443/tcp                    ALLOW IN    192.168.1.0/24
```

---

## Verification Checklist

- [ ] `ssh admin@192.168.1.5 'echo "SSH OK"'` → `SSH OK` (still able to connect)
- [ ] `ssh admin@192.168.1.5 'sudo sshd -T | grep passwordauthentication'` → `passwordauthentication no`
- [ ] `ssh admin@192.168.1.5 'sudo sshd -T | grep permitrootlogin'` → `permitrootlogin no`
- [ ] `ssh admin@192.168.1.5 'systemctl is-active fail2ban'` → `active`
- [ ] `ssh admin@192.168.1.5 'sudo fail2ban-client status sshd'` → jail is active, 0 banned
- [ ] `ssh admin@192.168.1.5 'sudo ufw status'` → `Status: active` with 4 rules
- [ ] Services still reachable after UFW: `dig @192.168.1.5 google.com +short` → IP address (port 53 open)
- [ ] `curl -sk https://192.168.1.5/admin | head -1` → HTML (port 443 open)

## Rollback

**Where:** Pi

Disable UFW (restores full network access):
```bash
sudo ufw disable
```

Remove Fail2ban:
```bash
sudo systemctl stop fail2ban
sudo systemctl disable fail2ban
sudo apt remove fail2ban -y
sudo rm /etc/fail2ban/jail.local
```

Revert SSH hardening (IMPORTANT — open a second session first):
```bash
sudo rm /etc/ssh/sshd_config.d/99-hardening.conf
sudo systemctl reload ssh
```

## Ansible Integration

**Should this become a role/task?** Yes — fully covered in the `security` role (P3-02).
The SSH config, Fail2ban jail, and UFW rules are all deployed by that role.

## Files Modified

| File | Location | Change |
|------|----------|--------|
| `/etc/ssh/sshd_config.d/99-hardening.conf` | Pi | Created — SSH hardening config |
| `/etc/fail2ban/jail.local` | Pi | Created — Fail2ban SSH jail config |
| UFW rules | Pi | 4 inbound rules added, default deny set |
