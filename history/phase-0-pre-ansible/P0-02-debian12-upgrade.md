# Debian 12 (Bookworm) Upgrade

> **Phase:** 0 | **Task:** 02 | **ID:** P0-02 | **Effort:** low | **Risk:** low

## Goal

Ensure the Pi is running Debian 12 (bookworm). Upgrade from bullseye if necessary; otherwise
run a standard package upgrade.

## Prerequisites

- [ ] P0-01 — Pi is reachable at `192.168.1.5`.

## Context

Raspberry Pi OS Lite ships in two codename variants: bullseye (Debian 11) and bookworm
(Debian 12). The target state is bookworm. If P0-00 used the latest image, the Pi is already
on bookworm and this task is a quick package update. If the image was older, a dist-upgrade is
required. The `--force-confold` flag preserves any existing config files during upgrades —
important so that the static IP block added in P0-01 is not overwritten.

**Important:** Until Pi-hole is installed (P2-01), `domain_name_servers=127.0.0.1` in
`dhcpcd.conf` means DNS from the Pi itself will fail. For `apt` to work, temporarily override:

```bash
sudo sed -i 's/domain_name_servers=127.0.0.1/domain_name_servers=192.168.1.1/' /etc/dhcpcd.conf
sudo systemctl restart dhcpcd
```

Revert after this task:

```bash
sudo sed -i 's/domain_name_servers=192.168.1.1/domain_name_servers=127.0.0.1/' /etc/dhcpcd.conf
sudo systemctl restart dhcpcd
```

Or simply proceed without rebooting between B1 and B5 — the DNS setting only takes effect
after dhcpcd restarts.

## Steps

### Step 1 — Check current Debian codename

**Where:** Pi

```bash
ssh admin@192.168.1.5 'lsb_release -cs'
```

**Expected output (bookworm — skip to Step 5):**
```
bookworm
```

**Expected output (bullseye — continue with Steps 2–4):**
```
bullseye
```

---

### Step 2 — (bullseye only) Update and upgrade existing packages

**Where:** Pi

```bash
sudo apt update && sudo apt upgrade -y --force-confold
```

**Expected output:**
```
Hit:1 http://... bookworm ...
...
Reading package lists... Done
Building dependency tree... Done
Reading state information... Done
X upgraded, X newly installed, 0 to remove and 0 not upgraded.
```

**Notes:** This may take 5–15 minutes. Let it complete fully before proceeding.

---

### Step 3 — (bullseye only) Update sources.list to bookworm

**Where:** Pi

```bash
sudo sed -i 's/bullseye/bookworm/g' /etc/apt/sources.list
sudo find /etc/apt/sources.list.d/ -name "*.list" -exec sudo sed -i 's/bullseye/bookworm/g' {} \;
```

**Expected output:** (no output — silent success)

Verify:

```bash
grep -r "bullseye\|bookworm" /etc/apt/sources.list /etc/apt/sources.list.d/
```

**Expected output:** All lines show `bookworm`, none show `bullseye`.

---

### Step 4 — (bullseye only) Run full dist-upgrade and reboot

**Where:** Pi

```bash
sudo apt update
sudo apt full-upgrade -y --force-confold
sudo reboot
```

**Expected output (apt full-upgrade):**
```
Reading package lists... Done
Building dependency tree... Done
...
Processing triggers for ...
```

After reboot, re-SSH and verify:

```bash
ssh admin@192.168.1.5 'lsb_release -cs'
```

**Expected output:**
```
bookworm
```

---

### Step 5 — (bookworm) Run standard package upgrade

**Where:** Pi

```bash
sudo apt update && sudo apt upgrade -y --force-confold
```

**Expected output:**
```
...
X upgraded, X newly installed, 0 to remove and 0 not upgraded.
```

**Notes:** If all packages are already up to date, the output ends with
`0 upgraded, 0 newly installed, 0 to remove and 0 not upgraded.` — that is fine.

---

### Step 6 — Remove unused packages

**Where:** Pi

```bash
sudo apt autoremove -y
```

**Expected output:**
```
0 upgraded, 0 newly installed, X to remove and 0 not upgraded.
...
Removing ...
```

---

## Verification Checklist

- [ ] `ssh admin@192.168.1.5 'lsb_release -cs'` → `bookworm`
- [ ] `ssh admin@192.168.1.5 'uname -r'` → kernel version starting with `6.` (e.g. `6.1.21-v8+`)
- [ ] `ssh admin@192.168.1.5 'apt list --upgradable 2>/dev/null | wc -l'` → `1` (just the header line — no pending upgrades)
- [ ] `ssh admin@192.168.1.5 'systemctl is-active ssh'` → `active`

## Rollback

A dist-upgrade from bullseye to bookworm is not easily reversible. If the upgrade fails
mid-way, the system may be in an inconsistent state. Options:

1. Attempt to complete the upgrade: `sudo apt install -f && sudo apt full-upgrade -y --force-confold`
2. If the Pi is unbootable: re-flash the SD card (P0-00) and start over.

For the bookworm-only upgrade path (Step 5), rollback is not needed — it only updates
existing packages and does not change the distribution.

## Ansible Integration

**Should this become a role/task?** Yes — the `security` role (P3-02) includes an `apt`
task to keep packages updated. The dist-upgrade path is a one-time bootstrap action and is
not included in Ansible (Ansible is only run after the Pi is already on bookworm).

## Files Modified

| File | Location | Change |
|------|----------|--------|
| `/etc/apt/sources.list` | Pi | `bullseye` → `bookworm` (bullseye path only) |
| `/etc/apt/sources.list.d/*.list` | Pi | `bullseye` → `bookworm` (bullseye path only) |
| System packages | Pi | Upgraded to latest bookworm versions |
