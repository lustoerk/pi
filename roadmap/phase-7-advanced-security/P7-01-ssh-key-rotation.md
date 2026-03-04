# SSH Key Rotation

> **Phase:** 7 | **Task:** 01 | **ID:** P7-01 | **Effort:** low | **Risk:** medium

## Goal

Rotate the Ed25519 SSH key used to authenticate to the Pi: generate a new key on the Mac,
add it to the Pi's `authorized_keys`, verify login, then remove the old key.

## Prerequisites

- [ ] P2-03 — Full Ansible playbook must be verified and committed.

## Context

SSH key rotation reduces the window of exposure if the private key is ever compromised.
The process is: generate a new key pair on the Mac → add the new public key to the Pi →
verify the new key works → remove the old public key. **Risk is medium** because a mistake
in this sequence can lock you out; always verify the new key logs in successfully before
removing the old one. The Pi has password auth disabled, so losing all valid keys means
console recovery (monitor + keyboard on Pi). This task also creates a `rotate_ssh_key.sh`
helper script and documents a recommended rotation cadence in the README.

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

### Step 2 — Identify the current key in use

**Where:** Mac

```bash
# Show what key is currently configured for the Pi host
cat ~/.ssh/config | grep -A5 "192.168.1.5\|pi$"

# List existing SSH keys
ls -lh ~/.ssh/*.pub 2>/dev/null
```

Note the filename of the key currently used to connect to the Pi (e.g., `id_ed25519`).

---

### Step 3 — Generate a new Ed25519 key pair

**Where:** Mac

Choose a descriptive name with a date suffix:

```bash
ssh-keygen -t ed25519 -C "admin@pi-$(date +%Y%m%d)" -f ~/.ssh/pi_ed25519_new
```

**Expected output:**
```
Generating public/private ed25519 key pair.
Enter passphrase (empty for no passphrase): [enter a passphrase or leave empty]
...
Your public key has been saved in /Users/<you>/.ssh/pi_ed25519_new.pub.
```

**Notes:** Using a passphrase is recommended. If using macOS Keychain integration, add
`-o` flag and configure `~/.ssh/config` with `UseKeychain yes`.

---

### Step 4 — Add the new public key to the Pi

**Where:** Mac

```bash
ssh-copy-id -i ~/.ssh/pi_ed25519_new.pub admin@192.168.1.5
```

**Expected output:**
```
Number of key(s) added: 1
Now try logging into the machine...
```

**Notes:** `ssh-copy-id` appends the key to `~/.ssh/authorized_keys` on the Pi without
removing existing keys. This is safe — you still have the old key as a fallback.

---

### Step 5 — Verify login with the new key (CRITICAL — do not skip)

**Where:** Mac

Open a **new terminal window** and test the new key explicitly:

```bash
ssh -i ~/.ssh/pi_ed25519_new admin@192.168.1.5 'echo "New key works: $(hostname)"'
```

**Expected output:**
```
New key works: pi
```

**Do not proceed to Step 6 until this succeeds.**

---

### Step 6 — Update ~/.ssh/config to use the new key

**Where:** Mac

Edit `~/.ssh/config` to point to the new key:

```bash
# View current config entry for the Pi
grep -A5 "192.168.1.5\|Host pi$" ~/.ssh/config
```

Update the `IdentityFile` line:
```
Host pi
  HostName 192.168.1.5
  User admin
  IdentityFile ~/.ssh/pi_ed25519_new
```

Verify the default `ssh admin@192.168.1.5` now uses the new key:

```bash
ssh -v admin@192.168.1.5 'echo ok' 2>&1 | grep "Offering\|Accepted"
```

**Expected output:** Should show `pi_ed25519_new` being offered and accepted.

---

### Step 7 — Remove the old public key from the Pi

**Where:** Mac

First, display the old public key so you can identify it:

```bash
cat ~/.ssh/<old_key>.pub
```

Then on the Pi, remove it from `authorized_keys`:

```bash
ssh admin@192.168.1.5
# Once connected:
nano ~/.ssh/authorized_keys
# Delete the line containing the old key, save and exit
# Or use grep to verify what remains:
grep -c "" ~/.ssh/authorized_keys  # Should show 1 (only the new key)
```

**Notes:** `authorized_keys` has one key per line. Delete the line for the old key. Do not
delete the line for the new key.

---

### Step 8 — Verify login still works after removing the old key

**Where:** Mac

```bash
ssh admin@192.168.1.5 'echo "Login confirmed with new key only"'
```

**Expected output:**
```
Login confirmed with new key only
```

---

### Step 9 — Archive the old private key (do not delete immediately)

**Where:** Mac

```bash
mkdir -p ~/.ssh/retired
mv ~/.ssh/<old_key> ~/.ssh/<old_key>.pub ~/.ssh/retired/
```

**Notes:** Keep retired keys for 30 days before deleting, in case you discover another
system that used the same key. After 30 days: `rm -rf ~/.ssh/retired/`.

---

### Step 10 — Create the rotate_ssh_key.sh helper script in the repo

**Where:** Mac

```bash
cat > ~/Git/pi/scripts/rotate_ssh_key.sh << 'SCRIPT'
#!/usr/bin/env bash
# rotate_ssh_key.sh — Generate a new Ed25519 key, add to Pi, verify, then prompt to remove old.
# Usage: bash scripts/rotate_ssh_key.sh
set -euo pipefail

PI_HOST="admin@192.168.1.5"
DATE=$(date +%Y%m%d)
NEW_KEY="$HOME/.ssh/pi_ed25519_${DATE}"

echo "==> Generating new Ed25519 key: ${NEW_KEY}"
ssh-keygen -t ed25519 -C "admin@pi-${DATE}" -f "${NEW_KEY}"

echo "==> Copying new public key to Pi..."
ssh-copy-id -i "${NEW_KEY}.pub" "${PI_HOST}"

echo "==> Verifying new key works..."
ssh -i "${NEW_KEY}" "${PI_HOST}" 'echo "New key verified on $(hostname)"'

echo ""
echo "==> SUCCESS. New key: ${NEW_KEY}"
echo ""
echo "Next steps (manual):"
echo "  1. Update ~/.ssh/config IdentityFile to ${NEW_KEY}"
echo "  2. Remove old public key from Pi: ssh ${PI_HOST} 'nano ~/.ssh/authorized_keys'"
echo "  3. Test: ssh ${PI_HOST} 'echo ok'"
echo "  4. Archive old key: mv ~/.ssh/<old_key>* ~/.ssh/retired/"
SCRIPT
chmod +x ~/Git/pi/scripts/rotate_ssh_key.sh
```

---

### Step 11 — Document rotation cadence in the repo

**Where:** Mac

Update `~/Git/pi/README.md` under the "Maintenance" section to add:

```
### SSH Key Rotation
- **Cadence**: Rotate annually (or immediately if key is compromised or Mac is replaced).
- **Script**: `bash scripts/rotate_ssh_key.sh` — generates new key, copies to Pi, verifies.
- **After rotation**: Update `~/.ssh/config`, remove old key from Pi's `authorized_keys`,
  archive old private key for 30 days.
```

---

### Step 12 — Commit the new script

**Where:** Mac

```bash
cd ~/Git/pi
git add scripts/rotate_ssh_key.sh
git commit -m "scripts: add rotate_ssh_key.sh helper"
```

## Verification Checklist

- [ ] `ssh admin@192.168.1.5 'echo ok'` → `ok` (using new key, no password prompt)
- [ ] `ssh admin@192.168.1.5 'grep -c "" ~/.ssh/authorized_keys'` → `1` (old key removed)
- [ ] `ls ~/.ssh/retired/` → old key files present (not deleted yet)
- [ ] `ls ~/Git/pi/scripts/rotate_ssh_key.sh` → script exists and is executable
- [ ] `systemctl is-active pihole-FTL unbound ssh ufw fail2ban` → all `active`

## Rollback

If you get locked out during this process:

1. Connect a monitor and keyboard to the Pi.
2. Log in as `admin` at the console (requires knowing the `admin` account password).
   - If password login via console is also disabled, boot into single-user mode via `raspi-config`.
3. Edit `~/.ssh/authorized_keys` on the Pi to re-add a working public key.

To re-enable password auth temporarily (emergency only):

```bash
sudo sed -i 's/PasswordAuthentication no/PasswordAuthentication yes/' \
  /etc/ssh/sshd_config.d/99-hardening.conf
sudo systemctl reload ssh
```

Disable password auth again after restoring key access:

```bash
sudo sed -i 's/PasswordAuthentication yes/PasswordAuthentication no/' \
  /etc/ssh/sshd_config.d/99-hardening.conf
sudo systemctl reload ssh
```

## Ansible Integration

**Should this become a role/task?** Partially — the `authorized_keys` public key value can
be stored in `group_vars/pi/vars.yml` as `ssh_authorized_key` and deployed via the security
role's `ansible.posix.authorized_key` task. Updating the variable to the new key and
re-running the playbook then handles the transition idempotently.

## Files Modified

| File | Location | Change |
|------|----------|--------|
| `~/.ssh/pi_ed25519_new` | Mac | created (new private key) |
| `~/.ssh/pi_ed25519_new.pub` | Mac | created (new public key) |
| `~/.ssh/config` | Mac | IdentityFile updated |
| `~/.ssh/authorized_keys` | Pi | old key removed, new key present |
| `scripts/rotate_ssh_key.sh` | repo | created |
