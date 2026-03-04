# Unbound: Install, Configure, and Ansible Role

> **Phase:** 2 | **Task:** 00 | **ID:** P2-00 | **Effort:** low | **Risk:** low

## Goal

Install and configure Unbound as a local recursive DNS resolver, and create the Ansible
role that manages it going forward.

## Prerequisites

- [ ] P0-02 — Pi is on bookworm with updated packages.
- [ ] P1-02 — Playbook structure exists at `ansible/`.

## Context

Unbound is a validating, recursive DNS resolver. Rather than forwarding queries to a
third-party resolver (like 8.8.8.8), Unbound resolves names directly against the root
servers, providing full DNSSEC validation and privacy. Pi-hole forwards all DNS queries
to Unbound on port 5335. Unbound must be installed and verified before Pi-hole is installed.

The Ansible role manages only the Pi-hole config drop-in
(`/etc/unbound/unbound.conf.d/pi-hole.conf`), not the base `unbound.conf` (owned by the
package). After deploying the template, the role runs `unbound-checkconf` to validate
syntax before restarting the service.

---

## Part A — Manual install (first-time setup)

### Step A1 — Install Unbound

**Where:** Pi

```bash
sudo apt install unbound -y
```

**Expected output:**
```
Reading package lists... Done
...
Setting up unbound (1.17.x-...) ...
```

---

### Step A2 — Write the Pi-hole Unbound configuration

**Where:** Pi

```bash
sudo tee /etc/unbound/unbound.conf.d/pi-hole.conf <<'EOF'
server:
  verbosity: 0
  interface: 127.0.0.1
  interface: ::1
  port: 5335
  do-ip4: yes
  do-ip6: yes
  do-udp: yes
  do-tcp: yes
  prefer-ip6: no
  # root-hints: "/var/lib/unbound/root.hints"  # leave commented when using dns-root-data
  harden-glue: yes
  harden-dnssec-stripped: yes
  use-caps-for-id: no
  edns-buffer-size: 1232
  prefetch: yes
  num-threads: 1
  so-rcvbuf: 1m
  private-address: 192.168.0.0/16
  private-address: 10.0.0.0/8
  private-address: 172.16.0.0/12
  private-address: 169.254.0.0/16
  private-address: 192.0.2.0/24
  private-address: 198.51.100.0/24
  private-address: 203.0.113.0/24
  private-address: 255.255.255.255/32
  private-address: fd00::/8
  private-address: fe80::/10
  private-address: 2001:db8::/32
EOF
```

**Notes:** `root-hints` is left commented because `dns-root-data` (installed as a dependency)
provides the root hints file. `use-caps-for-id: no` prevents issues with Pi-hole's DNSSEC
validation and 0x20 encoding.

---

### Step A3 — Validate and start Unbound

**Where:** Pi

```bash
sudo unbound-checkconf
sudo systemctl enable --now unbound
```

**Expected output:**
```
unbound-checkconf: no errors in /etc/unbound/unbound.conf
```

---

### Step A4 — Verify Unbound resolves DNS and validates DNSSEC

**Where:** Pi

```bash
dig google.com @127.0.0.1 -p 5335 +short
```

**Expected output:** Any valid IP for `google.com`.

```bash
dig sigfail.verteiltesysteme.net @127.0.0.1 -p 5335
```

**Expected output:** `SERVFAIL` (correct — DNSSEC signature intentionally broken).

```bash
dig sigok.verteiltesysteme.net @127.0.0.1 -p 5335
```

**Expected output:** `NOERROR` with an IP address.

---

## Part B — Ansible role

### Step B1 — Scaffold the role

**Where:** Mac

```bash
cd ~/Git/pi/ansible
ansible-galaxy role init roles/unbound
```

---

### Step B2 — Capture the live config as a template

**Where:** Mac

```bash
scp admin@192.168.1.5:/etc/unbound/unbound.conf.d/pi-hole.conf \
    ~/Git/pi/ansible/roles/unbound/templates/pi-hole.conf.j2
```

Open the template and replace the hardcoded port with a variable:

| Find | Replace with |
|------|-------------|
| `port: 5335` | `port: {{ pi_unbound_port }}` |

All other settings stay hardcoded.

---

### Step B3 — Create tasks/main.yml

**Where:** Mac

```yaml
---
- name: Ensure unbound package is installed
  ansible.builtin.apt:
    name: unbound
    state: present
    update_cache: true

- name: Deploy pi-hole.conf from template
  ansible.builtin.template:
    src: pi-hole.conf.j2
    dest: /etc/unbound/unbound.conf.d/pi-hole.conf
    owner: root
    group: root
    mode: "0644"
  notify: Validate and restart unbound

- name: Ensure unbound service is running and enabled
  ansible.builtin.systemd:
    name: unbound
    state: started
    enabled: true
```

---

### Step B4 — Create handlers/main.yml

**Where:** Mac

```yaml
---
- name: Validate and restart unbound
  block:
    - name: Validate unbound config syntax
      ansible.builtin.command: unbound-checkconf
      changed_when: false

    - name: Restart unbound
      ansible.builtin.systemd:
        name: unbound
        state: restarted
```

The `block` ensures a syntax error aborts the restart.

---

### Step B5 — Run check mode, then apply

**Where:** Mac

```bash
ansible-playbook ansible/site.yml --tags unbound --check --diff
```

All tasks should show `ok` (no changes). If `Deploy pi-hole.conf` shows `changed`, inspect
the diff — whitespace-only differences are acceptable; config differences are not.

```bash
ansible-playbook ansible/site.yml --tags unbound
```

Run again to confirm idempotency:

```bash
ansible-playbook ansible/site.yml --tags unbound
```

**Expected:** `changed=0` on second run.

---

## Verification Checklist

- [ ] `sudo unbound-checkconf` → `no errors`
- [ ] `systemctl is-active unbound` → `active`
- [ ] `dig google.com @127.0.0.1 -p 5335 +short` → returns an IP address
- [ ] `dig sigfail.verteiltesysteme.net @127.0.0.1 -p 5335` → `SERVFAIL`
- [ ] `dig sigok.verteiltesysteme.net @127.0.0.1 -p 5335` → `NOERROR`
- [ ] `ansible/roles/unbound/templates/pi-hole.conf.j2` exists and is non-empty
- [ ] `ansible-playbook site.yml --tags unbound --check` exits with `failed=0`
- [ ] Second real run: `changed=0`

## Rollback

```bash
# On Pi:
sudo systemctl stop unbound
sudo apt remove unbound -y
sudo rm /etc/unbound/unbound.conf.d/pi-hole.conf
```

Restore from backup if the template caused a bad config:

```bash
scp ~/backups/pi/pi-hole.conf admin@192.168.1.5:/tmp/pi-hole.conf
ssh admin@192.168.1.5 'sudo cp /tmp/pi-hole.conf /etc/unbound/unbound.conf.d/pi-hole.conf && sudo unbound-checkconf && sudo systemctl restart unbound'
```

## Files Modified

| File | Location | Change |
|------|----------|--------|
| `/etc/unbound/unbound.conf.d/pi-hole.conf` | Pi | created |
| `ansible/roles/unbound/tasks/main.yml` | repo | created |
| `ansible/roles/unbound/handlers/main.yml` | repo | created |
| `ansible/roles/unbound/templates/pi-hole.conf.j2` | repo | created (captured from Pi) |
