# Create Ansible Playbook Structure

> **Phase:** 1 | **Task:** 02 | **ID:** P1-02 | **Effort:** low | **Risk:** low

## Goal

Create the full Ansible directory structure — config, site playbook, group vars, and role
skeleton — that all subsequent role tasks will populate.

## Prerequisites

- [ ] P1-01 — Inventory file must exist at `ansible/inventory.yml`.

## Context

Ansible uses a conventional directory layout: a top-level `site.yml` playbook that imports
roles, a `group_vars/` directory for shared variables, an `ansible.cfg` config file that
sets defaults (so you don't have to pass `-i` and `-u` flags every time), and a `roles/`
directory where each role lives in its own subdirectory. After this task, P2-02 through
P3-02 will each add one role to `roles/`.

## Steps

### Step 1 — Create the directory tree

**Where:** Mac

```bash
mkdir -p ~/Git/pi/ansible/roles
mkdir -p ~/Git/pi/ansible/group_vars/pi
```

**Expected output:** (none — silent on success)

---

### Step 2 — Create ansible.cfg

**Where:** Mac

Create the file `~/Git/pi/ansible/ansible.cfg` with exactly this content:

```ini
[defaults]
inventory          = inventory.yml
remote_user        = admin
private_key_file   = ~/.ssh/id_rsa
host_key_checking  = True
retry_files_enabled = False
stdout_callback    = yaml

[privilege_escalation]
become      = True
become_method = sudo
become_user = root
```

**Notes:**
- `become = True` allows Ansible to run tasks with `sudo` automatically. The Pi's `admin`
  user has passwordless sudo (standard for Raspberry Pi OS / Debian setups).
- `stdout_callback = yaml` produces more readable output than the default.
- `host_key_checking = True` keeps SSH security intact — do not set to False.

---

### Step 3 — Create group_vars for the pi group

**Where:** Mac

Create the file `~/Git/pi/ansible/group_vars/pi/vars.yml` with exactly this content:

```yaml
---
# Variables shared across all roles for the pi group.
# Override per-host in host_vars/ if needed.

pi_hostname: pi
pi_ip: 192.168.1.5
pi_local_domain: hole
pi_unbound_port: 5335
pi_lan_subnet_v4: "192.168.1.0/24"
```

---

### Step 4 — Create site.yml

**Where:** Mac

Create the file `~/Git/pi/ansible/site.yml` with exactly this content:

```yaml
---
# Master playbook. Applies all roles to the pi group.
# Run: ansible-playbook site.yml
# Dry run: ansible-playbook site.yml --check --diff

- name: Configure Raspberry Pi
  hosts: pi
  gather_facts: true

  roles:
    - role: pihole
      tags: [pihole]
    - role: unbound
      tags: [unbound]
    - role: security
      tags: [security]
```

**Notes:** Roles are applied in order. Tags let you run a single role:
`ansible-playbook site.yml --tags pihole`

---

### Step 5 — Verify the structure

**Where:** Mac

```bash
find ~/Git/pi/ansible -type f | sort
```

**Expected output:**
```
/Users/<you>/Git/pi/ansible/ansible.cfg
/Users/<you>/Git/pi/ansible/group_vars/pi/vars.yml
/Users/<you>/Git/pi/ansible/inventory.yml
/Users/<you>/Git/pi/ansible/site.yml
```

(`roles/` directory exists but is empty at this point — that is correct.)

---

### Step 6 — Test that ansible-playbook can parse the playbook (syntax check)

**Where:** Mac

```bash
cd ~/Git/pi/ansible
ansible-playbook site.yml --syntax-check
```

**Expected output:**
```
[WARNING]: Could not match supplied host pattern, ignoring: pi
[WARNING]: provided hosts list is empty, only localhost is available...

playbook: site.yml
```

**Notes:** The warnings about missing hosts or roles are expected — the roles directory is
empty and the playbook hasn't run yet. The important thing is no `ERROR` line appears.
Once roles are created in P2-02 through P3-02 and the inventory resolves, this will pass cleanly.

## Verification Checklist

- [ ] `~/Git/pi/ansible/ansible.cfg` exists with `inventory = inventory.yml` and `become = True`
- [ ] `~/Git/pi/ansible/site.yml` exists and lists roles: pihole, unbound, security
- [ ] `~/Git/pi/ansible/group_vars/pi/vars.yml` exists
- [ ] `find ~/Git/pi/ansible -type f | sort` shows all four files
- [ ] `ansible-playbook site.yml --syntax-check` exits without an ERROR line

## Rollback

```bash
rm -rf ~/Git/pi/ansible/ansible.cfg ~/Git/pi/ansible/site.yml ~/Git/pi/ansible/group_vars ~/Git/pi/ansible/roles
```

## Ansible Integration

**Should this become a role/task?** No — this task creates the Ansible structure itself.

## Files Modified

| File | Location | Change |
|------|----------|--------|
| `ansible/ansible.cfg` | repo | created |
| `ansible/site.yml` | repo | created |
| `ansible/group_vars/pi/vars.yml` | repo | created |
| `ansible/roles/` | repo | directory created (empty) |
