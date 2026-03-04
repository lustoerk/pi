# Install Log2RAM

> **Phase:** 4 | **Task:** 01 | **ID:** P4-01 | **Effort:** low | **Risk:** low

## Goal

Install Log2RAM so the Pi writes systemd journal and log files to a RAM disk, flushing to
the SD card hourly — significantly reducing SD card write wear.

## Prerequisites

- [ ] P2-03 — Full Ansible playbook must be verified and committed.

## Context

SD cards have a finite number of write cycles. The Raspberry Pi writes logs continuously to
the SD card by default. Log2RAM mounts a tmpfs (RAM) filesystem at `/var/log`, redirects
writes there, and syncs to the SD card on a schedule (default: hourly and on shutdown).
Installation requires a reboot to take effect. Log2RAM is installed via its own apt
repository. After installation, a new Ansible role should be created to manage it.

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

### Step 2 — Add the Log2RAM apt repository on the Pi

**Where:** Pi

```bash
echo "deb [signed-by=/usr/share/keyrings/azlux-archive-keyring.gpg] http://packages.azlux.fr/debian/ bookworm main" \
  | sudo tee /etc/apt/sources.list.d/azlux.list
```

**Expected output:**
```
deb [signed-by=/usr/share/keyrings/azlux-archive-keyring.gpg] http://packages.azlux.fr/debian/ bookworm main
```

---

### Step 3 — Download and install the signing key

**Where:** Pi

```bash
sudo wget -qO /usr/share/keyrings/azlux-archive-keyring.gpg \
  https://azlux.fr/repo.gpg
```

**Expected output:** (none — silent on success)

**Notes:** Verify the key was written: `ls -lh /usr/share/keyrings/azlux-archive-keyring.gpg`
should show a file of a few KB.

---

### Step 4 — Install Log2RAM

**Where:** Pi

```bash
sudo apt update
sudo apt install log2ram -y
```

**Expected output:**
```
Reading package lists... Done
...
Setting up log2ram ...
```

---

### Step 5 — Configure Log2RAM

**Where:** Pi

Open `/etc/log2ram.conf` and verify or set these values:

```bash
sudo cat /etc/log2ram.conf
```

The file should contain (key values to check):

```
SIZE=128M
MAIL=false
PATH_DISK=/var/log
ZL2R=false
COMP_ALG=lz4
LOG_DISK_SIZE=256M
```

If `SIZE` is less than `128M`, increase it:

```bash
sudo sed -i 's/^SIZE=.*/SIZE=128M/' /etc/log2ram.conf
```

**Notes:** 128M is sufficient for normal Pi-hole log volume. If Pi-hole query logging is
very high (millions of queries/day), consider 256M.

---

### Step 6 — Reboot the Pi

**Where:** Pi

```bash
sudo reboot
```

**Notes:** Wait 60 seconds for the Pi to come back online, then reconnect:

```bash
# Wait for Pi to come back (run from Mac)
sleep 60 && ssh admin@192.168.1.5 'echo "Pi is back"'
```

---

### Step 7 — Verify Log2RAM is active after reboot

**Where:** Pi

```bash
systemctl status log2ram
```

**Expected output:**
```
● log2ram.service - Log2Ram
   Loaded: loaded (/lib/systemd/system/log2ram.service; enabled; ...)
   Active: active (exited) since ...
```

```bash
df -h | grep log2ram
```

**Expected output:**
```
log2ram         128M  ...M  ...M  ...% /var/log
```

---

### Step 8 — Add Log2RAM to the Ansible security role

**Where:** Mac

Add the following tasks to `~/Git/pi/ansible/roles/security/tasks/main.yml` (append after
the UFW enable task):

```yaml
# --- Log2RAM ---
- name: Ensure azlux signing key is present
  ansible.builtin.get_url:
    url: https://azlux.fr/repo.gpg
    dest: /usr/share/keyrings/azlux-archive-keyring.gpg
    mode: "0644"

- name: Ensure azlux apt repository is configured
  ansible.builtin.apt_repository:
    repo: "deb [signed-by=/usr/share/keyrings/azlux-archive-keyring.gpg] http://packages.azlux.fr/debian/ bookworm main"
    state: present
    filename: azlux

- name: Ensure log2ram is installed
  ansible.builtin.apt:
    name: log2ram
    state: present
    update_cache: true

- name: Configure log2ram SIZE
  ansible.builtin.lineinfile:
    path: /etc/log2ram.conf
    regexp: '^SIZE='
    line: 'SIZE=128M'
  notify: Reboot required notice

- name: Ensure log2ram service is enabled
  ansible.builtin.systemd:
    name: log2ram
    enabled: true
```

Add a handler for the reboot notice (append to `roles/security/handlers/main.yml`):

```yaml
- name: Reboot required notice
  ansible.builtin.debug:
    msg: "Log2RAM config changed. Reboot the Pi manually for changes to take effect: sudo reboot"
```

**Notes:** Ansible cannot safely manage the reboot automatically in this context because
Log2RAM only activates on boot. The debug handler reminds you to reboot manually.

## Verification Checklist

- [ ] `systemctl is-active log2ram` → `active`
- [ ] `df -h | grep log2ram` shows log2ram mounted at `/var/log` with ~128M size
- [ ] `cat /etc/log2ram.conf | grep SIZE` → `SIZE=128M`
- [ ] `systemctl is-active pihole-FTL unbound ssh ufw fail2ban` → all `active` after reboot
- [ ] Ansible security role updated with Log2RAM tasks
- [ ] `ansible-playbook site.yml --tags security --check` exits with `failed=0`

## Rollback

```bash
# On Pi:
sudo apt remove log2ram -y
sudo rm /etc/apt/sources.list.d/azlux.list
sudo rm /usr/share/keyrings/azlux-archive-keyring.gpg
sudo reboot
```

## Ansible Integration

**Should this become a role/task?** Yes — added to `roles/security/tasks/main.yml` in Step 8.

## Files Modified

| File | Location | Change |
|------|----------|--------|
| `/etc/apt/sources.list.d/azlux.list` | Pi | created |
| `/usr/share/keyrings/azlux-archive-keyring.gpg` | Pi | created |
| `/etc/log2ram.conf` | Pi | SIZE set to 128M |
| `ansible/roles/security/tasks/main.yml` | repo | Log2RAM tasks appended |
| `ansible/roles/security/handlers/main.yml` | repo | reboot notice handler added |
