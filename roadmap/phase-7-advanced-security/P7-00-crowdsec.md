# CrowdSec — Collaborative Threat Intelligence

> **Phase:** 7 | **Task:** 00 | **ID:** P7-00 | **Effort:** medium | **Risk:** low

## Goal

Install CrowdSec alongside Fail2ban to add collaborative threat intelligence (community
blocklists) to SSH and web service protection on the Pi.

## Prerequisites

- [ ] P2-03 — Full Ansible playbook must be verified and committed.

## Context

CrowdSec is an open-source security agent that parses logs (like Fail2ban) but also shares
threat intelligence with a community network — attackers seen on one node are blocked
globally. On the Pi, it protects SSH and the Pi-hole web UI. The `cs-firewall-bouncer-nftables`
bouncer enforces blocks via nftables (compatible with Debian 12). CrowdSec and Fail2ban can
run simultaneously without conflict — they watch the same logs but maintain separate block
lists. CrowdSec uses port 8080 (API, localhost only) and 6060 (metrics, localhost only).

**Do not replace Fail2ban** — keep both. CrowdSec adds the community blocklist layer; Fail2ban
handles local log-based banning.

## Steps

### Step 1 — Run backup before making changes

**Where:** Mac

```bash
bash ~/Git/pi/scripts/backup.sh
```

**Expected output:**
```
[✓] Backup complete: /Users/<you>/backups/pi
```

---

### Step 2 — Add the CrowdSec apt repository

**Where:** Pi

```bash
curl -fsSL https://packagecloud.io/crowdsec/crowdsec/gpgkey \
  | sudo gpg --dearmor -o /usr/share/keyrings/crowdsec-archive-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/crowdsec-archive-keyring.gpg] \
  https://packagecloud.io/crowdsec/crowdsec/debian/ bookworm main" \
  | sudo tee /etc/apt/sources.list.d/crowdsec.list
sudo apt update
```

**Expected output:**
```
...
Hit:N https://packagecloud.io/crowdsec/crowdsec/debian bookworm InRelease
...
```

---

### Step 3 — Install CrowdSec

**Where:** Pi

```bash
sudo apt install crowdsec -y
```

**Expected output:**
```
Setting up crowdsec ...
```

CrowdSec auto-detects installed services during setup. Verify it detected SSH:

```bash
sudo cscli collections list
```

**Expected output:** Should list `crowdsecurity/sshd` (auto-installed).

---

### Step 4 — Install the firewall bouncer

**Where:** Pi

The bouncer enforces CrowdSec decisions by adding blocked IPs to nftables:

```bash
sudo apt install crowdsec-firewall-bouncer-nftables -y
sudo systemctl is-active crowdsec-firewall-bouncer
```

**Expected output:** `active`

---

### Step 5 — Enroll with CrowdSec Central API (optional but recommended)

**Where:** Pi

Create a free account at https://app.crowdsec.net, then:

```bash
sudo cscli console enroll <YOUR_ENROLLMENT_KEY>
sudo systemctl restart crowdsec
```

**Notes:** Enrollment links your instance to the CrowdSec dashboard for metrics and enables
the community blocklist (IPs that have attacked other CrowdSec users). Skip this step if
you prefer to run fully offline — CrowdSec still does local log-based blocking without it.

---

### Step 6 — Add the Pi-hole web collection

**Where:** Pi

```bash
sudo cscli collections install crowdsecurity/nginx
sudo systemctl reload crowdsec
```

**Notes:** Pi-hole's web UI runs under lighttpd, not nginx. CrowdSec doesn't have a lighttpd
collection yet — the nginx collection won't match, so this step protects against future
web service additions. Skip if you prefer a minimal install.

---

### Step 7 — Check CrowdSec status and active decisions

**Where:** Pi

```bash
sudo cscli metrics
sudo cscli decisions list
```

**Expected output for metrics:** Table showing parsed log lines per scenario.
**Expected output for decisions:** Empty table (no bans yet) or a list of IPs if attackers
have already been seen.

---

### Step 8 — Verify Fail2ban is still active

**Where:** Pi

CrowdSec should not affect Fail2ban. Confirm both are running:

```bash
systemctl is-active fail2ban crowdsec crowdsec-firewall-bouncer
sudo fail2ban-client status sshd
```

**Expected output:**
```
active
active
active
Status for the jail: sshd
...
```

---

### Step 9 — Verify all services healthy

**Where:** Pi

```bash
systemctl is-active pihole-FTL unbound ssh ufw fail2ban crowdsec crowdsec-firewall-bouncer
```

**Expected output:** All lines show `active`.

## Verification Checklist

- [ ] `systemctl is-active crowdsec` → `active`
- [ ] `systemctl is-active crowdsec-firewall-bouncer` → `active`
- [ ] `sudo cscli collections list` shows `crowdsecurity/sshd` as installed
- [ ] `sudo cscli metrics` runs without error
- [ ] `sudo cscli decisions list` runs without error
- [ ] `systemctl is-active fail2ban` → `active` (still running alongside CrowdSec)
- [ ] `systemctl is-active pihole-FTL unbound ssh ufw` → all `active`

## Rollback

```bash
# On Pi:
sudo systemctl disable --now crowdsec-firewall-bouncer crowdsec
sudo apt remove --purge crowdsec crowdsec-firewall-bouncer-nftables -y
sudo rm /etc/apt/sources.list.d/crowdsec.list
sudo rm /usr/share/keyrings/crowdsec-archive-keyring.gpg
sudo apt autoremove -y
```

Fail2ban and UFW are unaffected by this rollback.

## Ansible Integration

**Should this become a role/task?** Yes — add to `roles/security/tasks/main.yml`.
Tasks: CrowdSec apt key + repo, package installs (`crowdsec`, `crowdsec-firewall-bouncer-nftables`),
enable services. Parameterize: `crowdsec_enroll_key` (optional, store in Ansible Vault if used).

## Files Modified

| File | Location | Change |
|------|----------|--------|
| `/etc/apt/sources.list.d/crowdsec.list` | Pi | created |
| `/usr/share/keyrings/crowdsec-archive-keyring.gpg` | Pi | created |
| CrowdSec config dir `/etc/crowdsec/` | Pi | created by package |
| nftables rules | Pi | managed by bouncer |
