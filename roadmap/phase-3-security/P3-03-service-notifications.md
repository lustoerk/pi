# Service Failure Notifications via ntfy.sh

> **Phase:** 3 | **Task:** 03 | **ID:** P3-03 | **Effort:** low | **Risk:** low

## Goal

Send a push notification to your phone when `pihole-FTL` or `unbound` crashes, using
ntfy.sh (free, no account required for basic use).

## Prerequisites

- [ ] P2-03 — Full Ansible playbook must be verified and committed.

## Context

Systemd can call an `OnFailure=` unit when a service fails. This task creates a
`notify-failure@.service` template unit that POSTs to ntfy.sh (a free HTTP-based push
notification service) whenever a monitored service enters a failed state. The template uses
`%i` (the instance name) to include which service failed in the message. ntfy.sh requires
no account — you choose a topic name (a random string), subscribe on your phone, and
receive notifications. No data leaves the Pi except the service name and a timestamp.

## Steps

### Step 1 — Install the ntfy.sh app on your phone

**Where:** Phone

- iOS: search "ntfy" in the App Store and install the app by "Phillipp Heckel".
- Android: same on Google Play or F-Droid.

Choose a topic name — a random string works best (like `pi-alerts-xk7m3q`). The topic is
not secret by default (anyone who knows it can send/receive). Use a hard-to-guess string.

Subscribe to your topic in the app:
1. Open ntfy → tap **+** → enter your topic name → **Subscribe**

---

### Step 2 — Test ntfy.sh manually from the Pi

**Where:** Pi

Replace `pi-alerts-xk7m3q` with your actual topic name:

```bash
curl -d "Test: pihole-FTL is working" https://ntfy.sh/pi-alerts-xk7m3q
```

**Expected output:**
```json
{"id":"...","time":...,"event":"message","topic":"pi-alerts-xk7m3q","message":"Test: pihole-FTL is working"}
```

Check your phone — you should receive the notification.

---

### Step 3 — Create the systemd notifier service template

**Where:** Pi

```bash
sudo tee /etc/systemd/system/notify-failure@.service > /dev/null << 'EOF'
[Unit]
Description=Send ntfy.sh notification on service failure for %i
After=network-online.target

[Service]
Type=oneshot
Environment="NTFY_TOPIC=pi-alerts-xk7m3q"
ExecStart=/bin/bash -c 'curl -s \
  -H "Title: Pi service failure" \
  -H "Priority: urgent" \
  -H "Tags: warning,rotating_light" \
  -d "Service FAILED: %i on $(hostname) at $(date)" \
  https://ntfy.sh/${NTFY_TOPIC}'
EOF
```

**Notes:** Replace `pi-alerts-xk7m3q` with your actual topic. The `%i` is a systemd
specifier that becomes the instance name — e.g. `pihole-FTL` when triggered by
`notify-failure@pihole-FTL.service`.

---

### Step 4 — Add OnFailure hooks to pihole-FTL and unbound

**Where:** Pi

Create a systemd drop-in for pihole-FTL:

```bash
sudo mkdir -p /etc/systemd/system/pihole-FTL.service.d/
sudo tee /etc/systemd/system/pihole-FTL.service.d/notify.conf > /dev/null << 'EOF'
[Unit]
OnFailure=notify-failure@%n.service
EOF
```

Create a systemd drop-in for unbound:

```bash
sudo mkdir -p /etc/systemd/system/unbound.service.d/
sudo tee /etc/systemd/system/unbound.service.d/notify.conf > /dev/null << 'EOF'
[Unit]
OnFailure=notify-failure@%n.service
EOF
```

**Notes:** `%n` is a systemd specifier for the unit name including `.service` suffix. Using
drop-in directories (`.d/`) is safer than editing the service files directly — package
updates won't overwrite your changes.

---

### Step 5 — Reload systemd

**Where:** Pi

```bash
sudo systemctl daemon-reload
```

**Expected output:** (none — silent on success)

---

### Step 6 — Test the notification by simulating a failure

**Where:** Pi

**WARNING:** This will briefly stop pihole-FTL. DNS will be unavailable for a few seconds.

```bash
# Stop pihole-FTL so it enters failed state
sudo systemctl stop pihole-FTL

# Trigger the failure handler manually (simulating what OnFailure does)
sudo systemctl start notify-failure@pihole-FTL.service

# Restart pihole-FTL immediately
sudo systemctl start pihole-FTL
```

Check your phone — you should receive a notification: "Service FAILED: pihole-FTL on pi at..."

Check that pihole-FTL recovered:

```bash
systemctl is-active pihole-FTL
```

**Expected output:** `active`

---

### Step 7 — Store the topic in a config file for Ansible management

**Where:** Pi

```bash
sudo tee /etc/pi-notify.env > /dev/null << 'EOF'
NTFY_TOPIC=pi-alerts-xk7m3q
EOF
sudo chmod 600 /etc/pi-notify.env
```

Update the notify-failure service to load from the env file:

```bash
sudo sed -i 's|Environment="NTFY_TOPIC=.*"|EnvironmentFile=/etc/pi-notify.env|' \
  /etc/systemd/system/notify-failure@.service
sudo systemctl daemon-reload
```

**Notes:** This separates the topic (a secret) from the service definition, making it safe
to commit the service file to git without exposing the topic.

---

### Step 8 — Copy files to the repo and add to Ansible

**Where:** Mac

```bash
scp admin@192.168.1.5:/etc/systemd/system/notify-failure@.service \
    ~/Git/pi/scripts/notify-failure@.service

scp admin@192.168.1.5:/etc/systemd/system/pihole-FTL.service.d/notify.conf \
    ~/Git/pi/scripts/pihole-FTL-notify.conf

scp admin@192.168.1.5:/etc/systemd/system/unbound.service.d/notify.conf \
    ~/Git/pi/scripts/unbound-notify.conf
```

Add to `~/Git/pi/ansible/roles/security/tasks/main.yml`:

```yaml
# --- Service failure notifications ---
- name: Deploy notify-failure service template
  ansible.builtin.copy:
    src: "{{ playbook_dir }}/../scripts/notify-failure@.service"
    dest: /etc/systemd/system/notify-failure@.service
    owner: root
    group: root
    mode: "0644"
  notify: Reload systemd

- name: Ensure pihole-FTL OnFailure drop-in directory exists
  ansible.builtin.file:
    path: /etc/systemd/system/pihole-FTL.service.d
    state: directory
    mode: "0755"

- name: Deploy pihole-FTL OnFailure drop-in
  ansible.builtin.copy:
    src: "{{ playbook_dir }}/../scripts/pihole-FTL-notify.conf"
    dest: /etc/systemd/system/pihole-FTL.service.d/notify.conf
    owner: root
    group: root
    mode: "0644"
  notify: Reload systemd

- name: Ensure unbound OnFailure drop-in directory exists
  ansible.builtin.file:
    path: /etc/systemd/system/unbound.service.d
    state: directory
    mode: "0755"

- name: Deploy unbound OnFailure drop-in
  ansible.builtin.copy:
    src: "{{ playbook_dir }}/../scripts/unbound-notify.conf"
    dest: /etc/systemd/system/unbound.service.d/notify.conf
    owner: root
    group: root
    mode: "0644"
  notify: Reload systemd
```

## Verification Checklist

- [ ] ntfy.sh app installed and subscribed to your topic
- [ ] `curl -d "test" https://ntfy.sh/<your-topic>` delivers a notification to your phone
- [ ] `/etc/systemd/system/notify-failure@.service` exists on Pi
- [ ] `systemctl status notify-failure@pihole-FTL.service` can be started without error
- [ ] Manual test (Step 6) delivered a notification and pihole-FTL recovered
- [ ] `systemctl is-active pihole-FTL unbound` → both `active` after test

## Rollback

```bash
# Remove drop-ins
sudo rm -rf /etc/systemd/system/pihole-FTL.service.d/notify.conf
sudo rm -rf /etc/systemd/system/unbound.service.d/notify.conf
sudo rm /etc/systemd/system/notify-failure@.service
sudo systemctl daemon-reload
```

## Ansible Integration

**Should this become a role/task?** Yes — added to `roles/security/tasks/main.yml` in Step 8.

## Files Modified

| File | Location | Change |
|------|----------|--------|
| `/etc/systemd/system/notify-failure@.service` | Pi | created |
| `/etc/systemd/system/pihole-FTL.service.d/notify.conf` | Pi | created |
| `/etc/systemd/system/unbound.service.d/notify.conf` | Pi | created |
| `/etc/pi-notify.env` | Pi | created (topic stored) |
| `scripts/notify-failure@.service` | repo | created |
| `scripts/pihole-FTL-notify.conf` | repo | created |
| `scripts/unbound-notify.conf` | repo | created |
