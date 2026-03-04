# Create Ansible Inventory

> **Phase:** 1 | **Task:** 01 | **ID:** P1-01 | **Effort:** low | **Risk:** low

## Goal

Create an Ansible inventory file that defines the Pi as a managed host in the `pi` group.

## Prerequisites

- [ ] P1-00 — Ansible must be installed and able to ping the Pi.

## Context

The inventory file tells Ansible which hosts exist and how to connect to them. It lives inside
the `ansible/` directory of this repo. The Pi is at static IP `192.168.1.5`, SSH user is
`admin`, and authentication uses the key at `~/.ssh/id_rsa`. The `ansible/` directory will
also contain the playbooks, roles, and config created in subsequent tasks.

## Steps

### Step 1 — Create the ansible/ directory

**Where:** Mac

```bash
mkdir -p ~/Git/pi/ansible
```

**Expected output:** (none — silent on success)

---

### Step 2 — Create the inventory file

**Where:** Mac

Create the file `~/Git/pi/ansible/inventory.yml` with exactly this content:

```yaml
---
all:
  children:
    pi:
      hosts:
        raspberrypi:
          ansible_host: 192.168.1.5
          ansible_user: admin
          ansible_ssh_private_key_file: ~/.ssh/id_rsa
          ansible_python_interpreter: /usr/bin/python3
```

**Notes:** `ansible_python_interpreter` must be set explicitly for Debian 12, which ships
Python 3 at `/usr/bin/python3`. Without this, Ansible may warn about interpreter discovery.

---

### Step 3 — Verify the inventory is parsed correctly

**Where:** Mac

```bash
cd ~/Git/pi
ansible-inventory -i ansible/inventory.yml --list
```

**Expected output:**
```json
{
    "_meta": {
        "hostvars": {
            "raspberrypi": {
                "ansible_host": "192.168.1.5",
                "ansible_python_interpreter": "/usr/bin/python3",
                "ansible_ssh_private_key_file": "~/.ssh/id_rsa",
                "ansible_user": "admin"
            }
        }
    },
    "all": {
        "children": [
            "pi",
            "ungrouped"
        ]
    },
    "pi": {
        "hosts": [
            "raspberrypi"
        ]
    }
}
```

---

### Step 4 — Test connectivity using the inventory file

**Where:** Mac

```bash
cd ~/Git/pi
ansible pi -i ansible/inventory.yml -m ping
```

**Expected output:**
```
raspberrypi | SUCCESS => {
    "changed": false,
    "ping": "pong"
}
```

## Verification Checklist

- [ ] `~/Git/pi/ansible/inventory.yml` exists and contains the YAML shown in Step 2
- [ ] `ansible-inventory -i ansible/inventory.yml --list` outputs valid JSON with host `raspberrypi`
- [ ] `ansible pi -i ansible/inventory.yml -m ping` returns `"ping": "pong"`

## Rollback

```bash
rm ~/Git/pi/ansible/inventory.yml
```

## Ansible Integration

**Should this become a role/task?** No — this is the inventory definition itself, not a managed-node task.

## Files Modified

| File | Location | Change |
|------|----------|--------|
| `ansible/inventory.yml` | repo | created |
