# Pi-hole: Install, Configure, and Ansible Role

> **Phase:** 2 | **Task:** 01 | **ID:** P2-01 | **Effort:** medium | **Risk:** medium

## Goal

Install Pi-hole v6.x, configure it to use Unbound as its upstream DNS resolver, and create
the Ansible role that manages it going forward.

## Prerequisites

- [ ] P2-00 — Unbound is installed and responding on `127.0.0.1:5335`.
  - **Verify:** `ssh admin@192.168.1.5 'dig @127.0.0.1 -p 5335 google.com +short'` returns an IP address
- [ ] P1-02 — Playbook structure exists at `ansible/`.
  - **Verify:** `ls ./ansible/ansible.cfg ./ansible/site.yml` shows both files exist

## Context

Pi-hole is a network-wide DNS ad-blocker. Pi-hole v6 uses `pihole-FTL` as a combined DNS
resolver and web server, configured via `/etc/pihole/pihole.toml`. HTTPS requires a TLS
certificate installed in P2-02.

The Ansible role does **not** re-run the curl installer — it manages idempotent state:
package installed, config correct (via Jinja2 template over the full TOML file), service
active. TOML is managed as a whole-file template because Ansible has no native TOML module.

**DNS note for fresh install:** Before running the installer, temporarily restore router DNS
so `apt` and the installer can reach the internet:

```bash
sudo sed -i 's/domain_name_servers=127.0.0.1/domain_name_servers=192.168.1.1/' /etc/dhcpcd.conf
sudo systemctl restart dhcpcd
```

Revert after Pi-hole is running (Step A6).

---

## Part A — Manual install (first-time setup)

### Step A1 — Run the Pi-hole installer

**Where:** Pi

```bash
curl -sSL https://install.pi-hole.net | bash
```

**Expected output:** Full-screen ncurses installer. Takes 2–5 minutes.

---

### Step A2 — Navigate the interactive installer

**Where:** Pi (interactive)

| Prompt | Response |
|--------|----------|
| Welcome screen | OK |
| Free and open source | OK |
| Static IP detected | Continue |
| Select upstream DNS provider | **Custom** (scroll to bottom) |
| Custom upstream DNS 1 | `127.0.0.1#5335` |
| Custom upstream DNS 2 | `::1#5335` |
| Third-party blocklists | Keep default (enabled) |
| Install web interface | Yes |
| Install lighttpd | **No** (Pi-hole v6 uses its own built-in web server) |
| Enable query logging | Yes |
| Privacy mode | Show everything (level 0) |

**Note the web password shown at the end.** Reset it in Step A4.

---

### Step A3 — Apply configuration via setconfig

**Where:** Pi

```bash
sudo pihole setconfig dns.upstreams '["127.0.0.1#5335", "::1#5335"]'
sudo pihole setconfig dns.domainNeeded true
sudo pihole setconfig dns.CNAMEdeepInspect true
sudo pihole setconfig dns.blockESNI true
sudo pihole setconfig dns.EDNS0ECS true
sudo pihole setconfig dns.showDNSSEC true
sudo pihole setconfig webserver.port "80r,443os,[::]:80r,[::]:443os"
sudo pihole setconfig webserver.domain "pi.hole"
sudo systemctl restart pihole-FTL
```

**Notes:** `443os` means "optional SSL" — HTTPS works fully after the TLS cert is installed
in P2-02.

---

### Step A4 — Set the web interface password

**Where:** Pi

```bash
pihole setpassword
```

---

### Step A5 — Verify Pi-hole is operational

**Where:** Pi

```bash
pihole status
dig google.com @127.0.0.1 +short
dig ads.google.com @127.0.0.1 +short
```

**Expected:** FTL listening on port 53; `google.com` returns an IP; `ads.google.com` returns `0.0.0.0`.

---

### Step A6 — Revert DNS to Pi-hole (if workaround was applied)

**Where:** Pi

```bash
sudo sed -i 's/domain_name_servers=192.168.1.1/domain_name_servers=127.0.0.1/' /etc/dhcpcd.conf
sudo systemctl restart dhcpcd
```

---

## Part B — Ansible role

### Step B1 — Scaffold the role

**Where:** Mac

```bash
cd ../../ansible
ansible-galaxy role init roles/pihole
```

---

### Step B2 — Capture the live pihole.toml as a template

**Where:** Mac

```bash
scp admin@192.168.1.5:/etc/pihole/pihole.toml \
    ../../ansible/roles/pihole/templates/pihole.toml.j2
```

Open the template and replace these hardcoded values with Jinja2 variables:

| Find in file | Replace with | Source |
|---|---|---|
| `webserver.domain` value | `"{{ pi_local_domain }}"` | `group_vars/pi/vars.yml` |

Leave the password hash, upstream DNS entries, and all other values hardcoded. The goal is
idempotency, not full abstraction.

---

### Step B3 — Create tasks/main.yml

**Where:** Mac

```yaml
---
- name: Ensure pihole-meta package is installed
  ansible.builtin.apt:
    name: pihole-meta
    state: present
    update_cache: true

- name: Deploy pihole.toml from template
  ansible.builtin.template:
    src: pihole.toml.j2
    dest: /etc/pihole/pihole.toml
    owner: pihole
    group: pihole
    mode: "0640"
  notify: Restart pihole-FTL

- name: Ensure pihole-FTL service is running and enabled
  ansible.builtin.systemd:
    name: pihole-FTL
    state: started
    enabled: true
```

---

### Step B4 — Create handlers/main.yml

**Where:** Mac

```yaml
---
- name: Restart pihole-FTL
  ansible.builtin.systemd:
    name: pihole-FTL
    state: restarted
```

---

### Step B5 — Run check mode, then apply

**Where:** Mac

```bash
ansible-playbook ansible/site.yml --tags pihole --check --diff
```

If `Deploy pihole.toml` shows `changed`, inspect the diff. Meaningful config differences
(upstream DNS, domain) must be resolved before proceeding. Do not run without `--check`
if unexpected changes appear.

```bash
ansible-playbook ansible/site.yml --tags pihole
```

Run again to confirm idempotency:

```bash
ansible-playbook ansible/site.yml --tags pihole
```

**Expected:** `changed=0` on second run.

---

## Verification Checklist

- [ ] `pihole status` → FTL listening on port 53, blocking enabled
- [ ] `systemctl is-active pihole-FTL` → `active`
- [ ] `dig google.com @127.0.0.1 +short` → returns an IP address
- [ ] `dig ads.google.com @127.0.0.1 +short` → `0.0.0.0`
- [ ] `curl -sk http://192.168.1.5/admin | head -5` → HTML output
- [ ] `ansible/roles/pihole/templates/pihole.toml.j2` exists and is non-empty
- [ ] `ansible-playbook site.yml --tags pihole --check` exits with `failed=0`
- [ ] Second real run: `changed=0`

## Rollback

```bash
pihole uninstall
```

Restore from backup if the template caused config issues:

```bash
scp ~/backups/pi/pihole/pihole.toml admin@192.168.1.5:/tmp/pihole.toml
ssh admin@192.168.1.5 'sudo cp /tmp/pihole.toml /etc/pihole/pihole.toml && sudo systemctl restart pihole-FTL'
```

## Files Modified

| File | Location | Change |
|------|----------|--------|
| `/etc/pihole/pihole.toml` | Pi | created by installer, adjusted via setconfig |
| `/etc/dhcpcd.conf` | Pi | DNS reverted to `127.0.0.1` after install |
| `ansible/roles/pihole/tasks/main.yml` | repo | created |
| `ansible/roles/pihole/handlers/main.yml` | repo | created |
| `ansible/roles/pihole/templates/pihole.toml.j2` | repo | created (captured from Pi) |
