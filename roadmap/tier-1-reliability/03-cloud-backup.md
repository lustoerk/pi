# Cloud Backup with rclone + Backblaze B2

> **Tier:** 1 | **Task:** 03 | **ID:** T1-03 | **Effort:** medium | **Risk:** low

## Goal

Extend `backup.sh` to push an encrypted copy of the Pi config backup to Backblaze B2 so
backups survive Mac failure or loss.

## Prerequisites

- [ ] T0-06 — Full Ansible playbook must be verified and committed.

## Context

The existing `backup.sh` rsync's Pi-hole config to `~/backups/pi/` on the Mac. This task
extends it to also upload that directory to Backblaze B2 using rclone with server-side
encryption (`rclone crypt`). Backblaze B2 has a free tier (10 GB storage, 1 GB/day download).
rclone is a command-line tool that supports 70+ cloud storage backends with optional
client-side encryption. The backup data is small (config files only, no databases or certs),
so well within the free tier.

## Steps

### Step 1 — Create a Backblaze B2 account and bucket

**Where:** Browser

1. Go to `https://www.backblaze.com/sign-up/cloud-storage` and create a free account.
2. After login, go to **Buckets** → **Create a Bucket**.
3. Name it: `pi-backup-<yourname>` (must be globally unique). Set:
   - Files in Bucket are: **Private**
   - Default Encryption: **Disabled** (rclone will handle encryption)
   - Object Lock: **Disabled**
4. Click **Create a Bucket**.
5. Go to **Application Keys** → **Add a New Application Key**.
   - Name: `rclone-pi-backup`
   - Allow access to bucket: select the bucket you just created
   - Type of Access: **Read and Write**
   - Click **Create New Key**
6. **Copy the Application Key ID and the Application Key** — the Application Key is shown only once.

---

### Step 2 — Install rclone on the Mac

**Where:** Mac

```bash
brew install rclone
```

**Expected output:**
```
==> Installing rclone
...
🍺  /opt/homebrew/Cellar/rclone/...
```

Verify:

```bash
rclone version
```

**Expected output:** `rclone v1.x.x` (any version above 1.60 is fine)

---

### Step 3 — Configure rclone B2 remote

**Where:** Mac

```bash
rclone config
```

Follow the interactive prompts:

```
n) New remote
name> b2-pi
Storage> b2
account> <paste Application Key ID from Step 1>
key> <paste Application Key from Step 1>
hard_delete> false
<accept all other defaults by pressing Enter>
```

At the end: `y) Yes this is OK` → Enter.

Verify the remote works:

```bash
rclone lsd b2-pi:
```

**Expected output:**
```
          -1 ... pi-backup-<yourname>
```

---

### Step 4 — Configure rclone encrypted remote layered on B2

**Where:** Mac

```bash
rclone config
```

```
n) New remote
name> b2-pi-crypt
Storage> crypt
remote> b2-pi:pi-backup-<yourname>/pi
filename_encryption> standard
directory_name_encryption> true
Password or pass phrase for encryption: <choose a strong passphrase and save it in your password manager>
Password or pass phrase for salt: <choose a different strong passphrase and save it>
<accept all other defaults>
```

**Notes:** Write both passphrases in your password manager immediately. Without them, the
encrypted data cannot be decrypted. The encrypted remote is named `b2-pi-crypt` — use this
for all upload/download operations, never `b2-pi` directly (which would skip encryption).

Test the encrypted remote:

```bash
rclone lsd b2-pi-crypt:
```

**Expected output:** (empty — no files uploaded yet, but no error)

---

### Step 5 — Test upload manually

**Where:** Mac

```bash
rclone sync ~/backups/pi/ b2-pi-crypt: --progress
```

**Expected output:**
```
Transferred: ... / ... MiB, 100%
Transferred: N files, 0 errors
```

Verify files appear (encrypted names) in B2:

```bash
rclone ls b2-pi-crypt:
```

**Expected output:** List of config file names (decrypted — rclone decrypts names for display).

---

### Step 6 — Extend backup.sh to include the B2 upload

**Where:** Mac

Open `~/Git/pi/scripts/backup.sh` and add the following block at the end, before the final
`echo` line:

```bash
echo "[+] Uploading backup to Backblaze B2 (encrypted)"
if command -v rclone &>/dev/null && rclone listremotes | grep -q "^b2-pi-crypt:"; then
  rclone sync "$LOCAL_BACKUP_DIR/" b2-pi-crypt: \
    --transfers 4 \
    --log-level INFO
  echo "[✓] B2 upload complete"
else
  echo "[!] rclone or b2-pi-crypt remote not configured — skipping B2 upload"
  echo "    See roadmap/tier-1-reliability/03-cloud-backup.md to set up rclone"
fi
```

**Notes:** The guard (`command -v rclone && rclone listremotes`) means the script degrades
gracefully on a machine without rclone configured. The local backup still succeeds even if
B2 upload is skipped.

---

### Step 7 — Test the full updated backup script

**Where:** Mac

```bash
bash ~/Git/pi/scripts/backup.sh
```

**Expected output:**
```
[+] Syncing Pi-hole config to /Users/<you>/backups/pi
...
[✓] Backup complete: /Users/<you>/backups/pi
[+] Uploading backup to Backblaze B2 (encrypted)
...
[✓] B2 upload complete
```

## Verification Checklist

- [ ] `rclone version` runs without error
- [ ] `rclone lsd b2-pi:` shows the B2 bucket
- [ ] `rclone ls b2-pi-crypt:` shows config files after upload
- [ ] `bash ~/Git/pi/scripts/backup.sh` completes with both rsync and B2 upload succeeding
- [ ] B2 bucket in the web console shows uploaded files (with encrypted names)
- [ ] rclone passphrases stored in password manager

## Rollback

To remove the B2 upload from backup.sh: remove the block added in Step 6 and redeploy.

To delete all B2 data:
```bash
rclone purge b2-pi-crypt:
```

To remove the rclone remotes:
```bash
rclone config delete b2-pi-crypt
rclone config delete b2-pi
```

## Ansible Integration

**Should this become a role/task?** No — rclone is a Mac-side tool (control node). The
Pi is not involved in the backup upload. No Pi-side Ansible tasks needed.

## Files Modified

| File | Location | Change |
|------|----------|--------|
| `scripts/backup.sh` | repo + Mac | B2 upload block added |
| `~/.config/rclone/rclone.conf` | Mac | b2-pi and b2-pi-crypt remotes added (auto-managed by rclone) |
