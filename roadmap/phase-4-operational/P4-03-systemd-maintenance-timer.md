# Systemd Maintenance Timer

> **Phase:** 4 | **Task:** 03 | **ID:** P4-03 | **Effort:** low | **Risk:** low

## Goal

Replace the manual monthly maintenance routine with a systemd timer that runs `update.sh`
automatically on the first Sunday of each month and logs the output.

## Prerequisites

- [ ] P2-03 — Full Ansible playbook must be verified and committed.

## Context

The current maintenance routine is fully manual ("Recommended monthly routine" in README).
A systemd timer+service pair can automate this. A `.service` unit defines what to run;
a `.timer` unit defines when to run it. Both are placed in `/etc/systemd/system/`. The
timer uses `OnCalendar=Sun *-*-1..7 03:00:00` to fire on the first Sunday of each month
at 3:00 AM. Output is captured by journald (visible via `journalctl -u pi-maintenance`).
The timer is idempotent — it simply calls the existing `update.sh`.

## Steps

### Step 1 — Create the systemd service unit file on the Pi

**Where:** Pi

```bash
sudo tee /etc/systemd/system/pi-maintenance.service > /dev/null << 'EOF'
[Unit]
Description=Pi monthly maintenance (OS update + Pi-hole + gravity)
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
ExecStart=/bin/bash /home/admin/pi/scripts/update.sh
StandardOutput=journal
StandardError=journal
User=root
EOF
```

**Expected output:** (none — silent on success)

---

### Step 2 — Create the systemd timer unit file on the Pi

**Where:** Pi

```bash
sudo tee /etc/systemd/system/pi-maintenance.timer > /dev/null << 'EOF'
[Unit]
Description=Run Pi maintenance on the first Sunday of each month
Requires=pi-maintenance.service

[Timer]
OnCalendar=Sun *-*-1..7 03:00:00
Persistent=true
RandomizedDelaySec=1800

[Install]
WantedBy=timers.target
EOF
```

**Expected output:** (none — silent on success)

**Notes:**
- `OnCalendar=Sun *-*-1..7 03:00:00` means: any Sunday between the 1st and 7th of the month (= first Sunday), at 03:00.
- `Persistent=true` means: if the timer was missed (Pi was off), run it at next boot.
- `RandomizedDelaySec=1800` adds up to 30 minutes of random delay to avoid exact-time load spikes.

---

### Step 3 — Reload systemd and enable the timer

**Where:** Pi

```bash
sudo systemctl daemon-reload
sudo systemctl enable --now pi-maintenance.timer
```

**Expected output:**
```
Created symlink /etc/systemd/system/timers.target.wants/pi-maintenance.timer → /etc/systemd/system/pi-maintenance.timer.
```

---

### Step 4 — Verify the timer is active and shows next trigger

**Where:** Pi

```bash
systemctl status pi-maintenance.timer
```

**Expected output:**
```
● pi-maintenance.timer - Run Pi maintenance on the first Sunday of each month
     Loaded: loaded (/etc/systemd/system/pi-maintenance.timer; enabled; ...)
     Active: active (waiting) since ...
    Trigger: Sun ... 03:xx:xx UTC (X weeks X days left)
```

```bash
systemctl list-timers pi-maintenance.timer
```

**Expected output:**
```
NEXT                          LEFT          LAST PASSED UNIT                   ACTIVATES
Sun ... 03:xx:xx UTC  Xd Xh left  n/a  n/a   pi-maintenance.timer pi-maintenance.service
```

---

### Step 5 — Do a dry-run test (trigger the service manually)

**Where:** Pi

```bash
sudo systemctl start pi-maintenance.service
```

**Expected output:** (none — runs in background)

Wait a few seconds, then check the journal:

```bash
journalctl -u pi-maintenance.service --no-pager | tail -30
```

**Expected output:** Lines from `update.sh`:
```
[+] Updating OS packages
...
[+] Updating Pi-hole
...
[+] Updating gravity blocklists
...
[✓] Update complete.
```

---

### Step 6 — Copy the unit files to the repo

**Where:** Mac

```bash
scp admin@192.168.1.5:/etc/systemd/system/pi-maintenance.service \
    ~/Git/pi/scripts/pi-maintenance.service
scp admin@192.168.1.5:/etc/systemd/system/pi-maintenance.timer \
    ~/Git/pi/scripts/pi-maintenance.timer
```

**Notes:** Keep the unit files in `scripts/` so they're version-controlled and can be
deployed via Ansible.

---

### Step 7 — Add deployment to the Ansible security role

**Where:** Mac

Add the following to `~/Git/pi/ansible/roles/security/tasks/main.yml`:

```yaml
# --- Maintenance timer ---
- name: Deploy pi-maintenance.service unit
  ansible.builtin.copy:
    src: "{{ playbook_dir }}/../scripts/pi-maintenance.service"
    dest: /etc/systemd/system/pi-maintenance.service
    owner: root
    group: root
    mode: "0644"
  notify: Reload systemd

- name: Deploy pi-maintenance.timer unit
  ansible.builtin.copy:
    src: "{{ playbook_dir }}/../scripts/pi-maintenance.timer"
    dest: /etc/systemd/system/pi-maintenance.timer
    owner: root
    group: root
    mode: "0644"
  notify: Reload systemd

- name: Enable and start pi-maintenance timer
  ansible.builtin.systemd:
    name: pi-maintenance.timer
    state: started
    enabled: true
    daemon_reload: true
```

Add to `roles/security/handlers/main.yml`:

```yaml
- name: Reload systemd
  ansible.builtin.systemd:
    daemon_reload: true
```

## Verification Checklist

- [ ] `systemctl is-active pi-maintenance.timer` → `active`
- [ ] `systemctl list-timers pi-maintenance.timer` shows a future trigger date
- [ ] `sudo systemctl start pi-maintenance.service` completes without error
- [ ] `journalctl -u pi-maintenance.service --no-pager | tail -5` shows `[✓] Update complete`
- [ ] `scripts/pi-maintenance.service` and `scripts/pi-maintenance.timer` exist in repo
- [ ] Ansible security role updated with maintenance timer tasks

## Rollback

```bash
# On Pi:
sudo systemctl disable --now pi-maintenance.timer
sudo rm /etc/systemd/system/pi-maintenance.service
sudo rm /etc/systemd/system/pi-maintenance.timer
sudo systemctl daemon-reload
```

## Ansible Integration

**Should this become a role/task?** Yes — added to `roles/security/tasks/main.yml` in Step 7.

## Files Modified

| File | Location | Change |
|------|----------|--------|
| `/etc/systemd/system/pi-maintenance.service` | Pi | created |
| `/etc/systemd/system/pi-maintenance.timer` | Pi | created |
| `scripts/pi-maintenance.service` | repo | created |
| `scripts/pi-maintenance.timer` | repo | created |
| `ansible/roles/security/tasks/main.yml` | repo | maintenance timer tasks appended |
