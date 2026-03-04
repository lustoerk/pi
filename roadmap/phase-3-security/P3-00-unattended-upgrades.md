# Unattended Security Upgrades

> **Phase:** 3 | **Task:** 00 | **ID:** P3-00 | **Effort:** low | **Risk:** low

## Goal

Configure automatic installation of Debian Security and Raspberry Pi Foundation security
updates so the Pi stays patched without manual intervention.

## Prerequisites

- [ ] P0-02 — Pi is running Debian 12 (bookworm) and packages are up to date.

## Context

The `unattended-upgrades` package installs security updates automatically on a daily schedule
via `apt`'s periodic mechanism. The configuration restricts automatic upgrades to only
security-relevant origins (Debian Security and Raspberry Pi Foundation), preventing untested
major version upgrades from being applied automatically. Auto-reboot is disabled — reboots
are done manually to avoid unexpected downtime. This matches the Ansible role in P3-02.

## Steps

### Step 1 — Install unattended-upgrades

**Where:** Pi

```bash
sudo apt install unattended-upgrades -y
```

**Expected output:**
```
Reading package lists... Done
...
Setting up unattended-upgrades (X.X) ...
```

**Notes:** The package may already be installed. If so, apt will print
`unattended-upgrades is already the newest version` — proceed to the next step.

---

### Step 2 — Write the upgrades configuration file

**Where:** Pi

```bash
sudo tee /etc/apt/apt.conf.d/51pi-security <<'EOF'
Unattended-Upgrade::Origins-Pattern {
  "origin=Debian,codename=bookworm,label=Debian-Security";
  "origin=Raspberry Pi Foundation,codename=bookworm,label=Raspberry Pi Foundation";
};
Unattended-Upgrade::Mail "root";
Unattended-Upgrade::MailReport "on-change";
Unattended-Upgrade::Automatic-Reboot "false";
Unattended-Upgrade::Remove-Unused-Dependencies "true";
EOF
```

**Expected output:** (the file contents echoed back by tee)

---

### Step 3 — Write the periodic trigger file

**Where:** Pi

```bash
sudo tee /etc/apt/apt.conf.d/20auto-upgrades <<'EOF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
EOF
```

**Expected output:** (the file contents echoed back by tee)

**Notes:** The `"1"` values mean "run daily". `Update-Package-Lists "1"` refreshes the
package lists; `Unattended-Upgrade "1"` applies eligible upgrades.

---

### Step 4 — Verify the configuration with a dry run

**Where:** Pi

```bash
sudo unattended-upgrades --dry-run --debug 2>&1 | head -30
```

**Expected output:**
```
Starting unattended upgrades script
Allowed origins are: ...Debian-Security...Raspberry Pi Foundation...
...
No packages found that can be upgraded unattended and no pending auto-removals
```

**Notes:** The exact output varies. The key lines to look for are:
- "Allowed origins" includes both patterns from `51pi-security`
- No errors about missing configuration

---

## Verification Checklist

- [ ] `cat /etc/apt/apt.conf.d/51pi-security` → shows both Origins-Pattern entries
- [ ] `cat /etc/apt/apt.conf.d/20auto-upgrades` → shows both `Periodic` lines with value `"1"`
- [ ] `sudo unattended-upgrades --dry-run` exits without errors
- [ ] `systemctl is-enabled apt-daily.timer apt-daily-upgrade.timer` → `enabled` (both lines)

## Rollback

**Where:** Pi

```bash
sudo rm /etc/apt/apt.conf.d/51pi-security
sudo rm /etc/apt/apt.conf.d/20auto-upgrades
```

This disables automatic upgrades without uninstalling the package.

## Ansible Integration

**Should this become a role/task?** Yes — already covered in the `security` role (P3-02).
The two files above are deployed via Ansible templates with identical content.

## Files Modified

| File | Location | Change |
|------|----------|--------|
| `/etc/apt/apt.conf.d/51pi-security` | Pi | Created — unattended-upgrades origins config |
| `/etc/apt/apt.conf.d/20auto-upgrades` | Pi | Created — daily run triggers |
