# Ansible Role: Security

> **Phase:** 3 | **Task:** 02 | **ID:** P3-02 | **Effort:** medium | **Risk:** medium

## Goal

Create an Ansible role that manages the three security components on the Pi: SSH hardening,
Fail2ban, and UFW firewall rules.

## Prerequisites

- [ ] P1-02 — Playbook structure must exist at `ansible/`.

## Context

Three services form the Pi's security posture: (1) SSH hardening via a drop-in config at
`/etc/ssh/sshd_config.d/99-hardening.conf` (password auth disabled, AllowUsers admin,
PermitRootLogin no), (2) Fail2ban with an SSH jail defined in `/etc/fail2ban/jail.local`
(3 failures in 10 min → 1h ban), (3) UFW firewall (deny inbound, allow outbound; LAN
subnets only for ports 22, 53, 80, 443). The role uses the `community.general.ufw` Ansible
module for idempotent firewall management instead of wrapping the bash `configure_ufw.sh`.

**Why `configure_ufw.sh` is not called by Ansible:** The script exists as a manual fallback
for when the ISP rotates IPv6 prefixes. IPv6 prefixes on a home ISP connection are dynamic
and cannot be templated reliably; Ansible's UFW module only manages the static IPv4 LAN
rules. When an IPv6 prefix changes, run `sudo bash ~/pi/scripts/configure_ufw.sh` manually
on the Pi — it detects current /64 prefixes on `eth0` and rewrites the UFW rules. The script
is deployed to the Pi via the security role (P4-00 Ansible integration).

## Steps

### Step 1 — Scaffold the role directory

**Where:** Mac

```bash
cd ~/Git/pi/ansible
ansible-galaxy role init roles/security
```

**Expected output:**
```
- Role roles/security was created successfully
```

---

### Step 2 — Capture current SSH hardening config

**Where:** Mac

```bash
scp admin@192.168.1.5:/etc/ssh/sshd_config.d/99-hardening.conf \
    ~/Git/pi/ansible/roles/security/templates/99-hardening.conf.j2
```

**Expected output:**
```
99-hardening.conf                          100%  ...
```

---

### Step 3 — Capture current Fail2ban jail config

**Where:** Mac

```bash
scp admin@192.168.1.5:/etc/fail2ban/jail.local \
    ~/Git/pi/ansible/roles/security/templates/jail.local.j2
```

**Expected output:**
```
jail.local                                 100%  ...
```

---

### Step 4 — Create tasks/main.yml

**Where:** Mac

Replace the contents of `~/Git/pi/ansible/roles/security/tasks/main.yml` with:

```yaml
---
# --- SSH hardening ---
- name: Ensure SSH hardening drop-in is deployed
  ansible.builtin.template:
    src: 99-hardening.conf.j2
    dest: /etc/ssh/sshd_config.d/99-hardening.conf
    owner: root
    group: root
    mode: "0600"
  notify: Restart sshd

- name: Verify sshd config is valid before reload
  ansible.builtin.command: sshd -t
  changed_when: false

# --- Fail2ban ---
- name: Ensure fail2ban is installed
  ansible.builtin.apt:
    name: fail2ban
    state: present
    update_cache: true

- name: Deploy jail.local from template
  ansible.builtin.template:
    src: jail.local.j2
    dest: /etc/fail2ban/jail.local
    owner: root
    group: root
    mode: "0644"
  notify: Restart fail2ban

- name: Ensure fail2ban service is running and enabled
  ansible.builtin.systemd:
    name: fail2ban
    state: started
    enabled: true

# --- UFW ---
- name: Ensure ufw is installed
  ansible.builtin.apt:
    name: ufw
    state: present

- name: Set UFW default inbound policy to deny
  community.general.ufw:
    default: deny
    direction: incoming

- name: Set UFW default outbound policy to allow
  community.general.ufw:
    default: allow
    direction: outgoing

- name: Allow LAN SSH (IPv4)
  community.general.ufw:
    rule: allow
    src: "{{ pi_lan_subnet_v4 }}"
    port: "22"
    proto: tcp

- name: Allow LAN DNS TCP (IPv4)
  community.general.ufw:
    rule: allow
    src: "{{ pi_lan_subnet_v4 }}"
    port: "53"
    proto: tcp

- name: Allow LAN DNS UDP (IPv4)
  community.general.ufw:
    rule: allow
    src: "{{ pi_lan_subnet_v4 }}"
    port: "53"
    proto: udp

- name: Allow LAN HTTP (IPv4)
  community.general.ufw:
    rule: allow
    src: "{{ pi_lan_subnet_v4 }}"
    port: "80"
    proto: tcp

- name: Allow LAN HTTPS (IPv4)
  community.general.ufw:
    rule: allow
    src: "{{ pi_lan_subnet_v4 }}"
    port: "443"
    proto: tcp

- name: Enable UFW
  community.general.ufw:
    state: enabled
```

**Notes:** IPv6 rules are not included here because the IPv6 prefixes change when the
ISP rotates them. Use `configure_ufw.sh` to re-apply IPv6 rules after prefix changes.
The `community.general.ufw` module is idempotent — running it multiple times is safe.

---

### Step 5 — Create handlers/main.yml

**Where:** Mac

Replace the contents of `~/Git/pi/ansible/roles/security/handlers/main.yml` with:

```yaml
---
- name: Restart sshd
  ansible.builtin.systemd:
    name: ssh
    state: restarted

- name: Restart fail2ban
  ansible.builtin.systemd:
    name: fail2ban
    state: restarted
```

**Notes:** The SSH service name on Debian is `ssh`, not `sshd`.

---

### Step 6 — Run check mode

**Where:** Mac

```bash
cd ~/Git/pi/ansible
ansible-playbook site.yml --tags security --check --diff
```

**Expected output:** All tasks show `ok` (no changes). If the SSH or Fail2ban template shows
`changed`, inspect the diff carefully before proceeding. SSH changes are high-risk — a bad
SSH config can lock you out of the Pi. Verify the template content exactly matches the live file.

---

### Step 7 — Apply the role (real run)

**Where:** Mac

```bash
cd ~/Git/pi/ansible
ansible-playbook site.yml --tags security
```

**IMPORTANT:** Keep your current SSH session to the Pi open while this runs. If sshd is
restarted with a bad config, you need the existing session to fix it.

## Verification Checklist

- [ ] `~/Git/pi/ansible/roles/security/templates/99-hardening.conf.j2` exists
- [ ] `~/Git/pi/ansible/roles/security/templates/jail.local.j2` exists
- [ ] `ansible-playbook site.yml --tags security --check` exits with `failed=0`
- [ ] After real run: `ssh admin@192.168.1.5 'sudo sshd -T | grep passwordauthentication'` → `passwordauthentication no`
- [ ] `ssh admin@192.168.1.5 'sudo fail2ban-client status sshd'` → shows jail is active with banned IPs section
- [ ] `ssh admin@192.168.1.5 'sudo ufw status verbose'` → shows active, deny incoming, and LAN rules
- [ ] New SSH login still works: open a second terminal and `ssh admin@192.168.1.5` successfully

## Rollback

**SSH config (critical — only if sshd fails to start):**
```bash
# From existing open session on Pi:
sudo mv /etc/ssh/sshd_config.d/99-hardening.conf /etc/ssh/sshd_config.d/99-hardening.conf.bak
sudo systemctl restart ssh
```

**Fail2ban:**
```bash
scp ~/backups/pi/jail.local admin@192.168.1.5:/tmp/jail.local
ssh admin@192.168.1.5 'sudo cp /tmp/jail.local /etc/fail2ban/jail.local && sudo systemctl restart fail2ban'
```

**UFW (if rules are wrong):**
```bash
ssh admin@192.168.1.5 'sudo bash ~/pi/scripts/configure_ufw.sh'
```

## Ansible Integration

**Should this become a role/task?** Already IS the role — this task creates `roles/security`.

## Files Modified

| File | Location | Change |
|------|----------|--------|
| `ansible/roles/security/tasks/main.yml` | repo | created |
| `ansible/roles/security/handlers/main.yml` | repo | created |
| `ansible/roles/security/templates/99-hardening.conf.j2` | repo | created (captured from Pi) |
| `ansible/roles/security/templates/jail.local.j2` | repo | created (captured from Pi) |
