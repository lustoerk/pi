# Deploy Scripts and .bashrc

> **Phase:** 4 | **Task:** 00 | **ID:** P4-00 | **Effort:** low | **Risk:** low

## Goal

Deploy the Pi management scripts from the Mac repo to `~/pi/scripts/` on the Pi and install
the custom `.bashrc`, then run a health check to confirm all services are operational.

## Prerequisites

- [ ] P3-01 — SSH hardening, Fail2ban, and UFW are all configured and active.
  - **Verify:** `ssh admin@192.168.1.5 'sudo sshd -T | grep passwordauthentication'` returns `no`
  - **Verify:** `ssh admin@192.168.1.5 'systemctl is-active fail2ban'` returns `active`
  - **Verify:** `ssh admin@192.168.1.5 'sudo ufw status | head -1'` returns `Status: active`

## Context

The repo at `../../` contains helper scripts (`scripts/`) and a custom `.bashrc` that
provide useful aliases and health-check tooling for managing the Pi. Deploying these makes
the Pi easier to operate. `rsync` is used for the scripts directory (preserves permissions,
syncs deletions). `scp` is used for `.bashrc` (single file). The `check_health.sh` script
provides a quick overview of all key services and should be run after every significant change.
After this task, the bootstrap is complete and the system is ready for the Ansible playbook.

## Steps

### Step 1 — Run a backup before deploying

**Where:** Mac

```bash
bash ../../scripts/backup.sh
```

**Expected output:**
```
[backup] Starting Pi backup...
...
[backup] Done. Archive saved to ../../backups/...
```

**Notes:** This captures the current Pi state before any changes. If the scripts are not yet
on the Pi, the backup runs from the Mac side (config files pulled via SSH). Proceed even if
some items are not yet present — the script is designed to be tolerant.

---

### Step 2 — Deploy scripts directory

**Where:** Mac

```bash
rsync -av --delete ../../scripts/ admin@192.168.1.5:~/pi/scripts/
```

**Expected output:**
```
sending incremental file list
./
backup.sh
check_health.sh
configure_ufw.sh
...
sent X bytes  received X bytes  X bytes/sec
total size is X  speedup is X
```

**Notes:** The `--delete` flag removes files on the Pi that have been deleted from the Mac
repo. This keeps the Pi's copy in sync. If `~/pi/` does not exist on the Pi, rsync creates it.

---

### Step 3 — Deploy .bashrc

**Where:** Mac

```bash
scp ../../.bashrc admin@192.168.1.5:~/.bashrc
```

**Expected output:**
```
.bashrc                         100%  X KB  X.X MB/s   00:00
```

---

### Step 4 — Verify scripts are executable

**Where:** Pi

```bash
ls -la ~/pi/scripts/
```

**Expected output:**
```
total XX
drwxr-xr-x 2 admin admin XXXX ... .
drwxr-xr-x X admin admin XXXX ... ..
-rwxr-xr-x 1 admin admin XXXX ... backup.sh
-rwxr-xr-x 1 admin admin XXXX ... check_health.sh
-rwxr-xr-x 1 admin admin XXXX ... configure_ufw.sh
...
```

**Notes:** If scripts are not executable, fix permissions:

```bash
chmod +x ~/pi/scripts/*.sh
```

---

### Step 5 — Run the health check

**Where:** Pi

```bash
bash ~/pi/scripts/check_health.sh
```

**Expected output:**
```
=== Pi Health Check ===
[✓] pihole-FTL    active
[✓] unbound       active
[✓] ssh           active
[✓] ufw           active
[✓] fail2ban      active
...
=== Done ===
```

**Notes:** All services should show `active`. If any service shows `inactive` or `failed`,
investigate with `sudo systemctl status <service>` before proceeding.

---

### Step 6 — Source the new .bashrc

**Where:** Pi

```bash
source ~/.bashrc
```

**Expected output:** (no output — silent success, or any aliases/welcome message defined in .bashrc)

---

### Step 7 — Commit the bootstrap completion

**Where:** Mac

```bash
cd ../..
git add ROADMAP.md
git commit -m "roadmap: mark P0-00–B8 complete (bootstrap done)"
```

**Expected output:**
```
[main XXXXXXX] roadmap: mark P0-00–B8 complete (bootstrap done)
 1 file changed, X insertions(+), X deletions(-)
```

**Notes:** This documents that the Pi bootstrap is complete and ready for the Ansible playbook.

---

## Verification Checklist

- [ ] `ssh admin@192.168.1.5 'ls ~/pi/scripts/'` → lists all expected scripts
- [ ] `ssh admin@192.168.1.5 'bash ~/pi/scripts/check_health.sh'` → all services `active`
- [ ] `ssh admin@192.168.1.5 'cat ~/.bashrc | head -5'` → shows expected .bashrc header
- [ ] `ssh admin@192.168.1.5 'systemctl is-active pihole-FTL unbound ssh ufw fail2ban'` → 5 lines, all `active`
- [ ] All P0-00–B8 rows marked `[x] done` in `ROADMAP.md`

## Rollback

Scripts and `.bashrc` are non-destructive — there is nothing to roll back. To restore the
original `.bashrc`:

**Where:** Pi

```bash
cp /etc/skel/.bashrc ~/.bashrc
```

To remove the scripts directory:

```bash
rm -rf ~/pi/scripts/
```

## Ansible Integration

Add the following to `../../ansible/roles/security/tasks/main.yml` (append after the
UFW section). This makes script and `.bashrc` deployment idempotent and replayable on a
fresh device.

```yaml
# --- Management scripts ---
- name: Ensure ~/pi/scripts directory exists
  ansible.builtin.file:
    path: /home/admin/pi/scripts
    state: directory
    owner: admin
    group: admin
    mode: "0755"

- name: Deploy management scripts
  ansible.builtin.copy:
    src: "{{ playbook_dir }}/../scripts/{{ item }}"
    dest: /home/admin/pi/scripts/{{ item }}
    owner: admin
    group: admin
    mode: "0755"
  loop:
    - backup.sh
    - check_health.sh
    - configure_ufw.sh
    - update.sh

# --- .bashrc ---
- name: Deploy .bashrc
  ansible.builtin.copy:
    src: "{{ playbook_dir }}/../../.bashrc"
    dest: /home/admin/.bashrc
    owner: admin
    group: admin
    mode: "0644"
```

**Notes:**
- `backup.sh` is deployed to the Pi for reference, but it is designed to run on the Mac
  (it SSHes into the Pi). Running it on the Pi itself would be a no-op.
- `configure_ufw.sh` is deployed as a manual fallback for when the ISP rotates IPv6
  prefixes. It is not called by Ansible — Ansible manages UFW rules via the
  `community.general.ufw` module. Run `configure_ufw.sh` manually after an IPv6 prefix
  change (see P3-02 rollback section).
- After adding these tasks, run `ansible-playbook site.yml --tags security --check` to
  confirm no unexpected changes.

## Files Modified

| File | Location | Change |
|------|----------|--------|
| `~/pi/scripts/` | Pi | Created — management scripts deployed from Mac repo |
| `~/.bashrc` | Pi | Replaced — custom .bashrc from Mac repo |
| `ansible/roles/security/tasks/main.yml` | repo | Scripts + .bashrc deploy tasks appended |
