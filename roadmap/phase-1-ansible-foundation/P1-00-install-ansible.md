# Install Ansible on Mac (Control Node)

> **Phase:** 1 | **Task:** 00 | **ID:** P1-00 | **Effort:** low | **Risk:** low

## Goal

Install Ansible on the Mac so it can manage the Pi remotely over SSH without a password.

## Prerequisites

- [ ] None — this is the first task.

## Context

Ansible runs on a "control node" (the Mac) and connects to "managed nodes" (the Pi) via SSH.
SSH key-based auth to `admin@192.168.1.5` is already configured, so the only requirement is
installing Ansible itself. Homebrew is the standard installation method on macOS. Python 3 is
required by Ansible and is already present on modern Macs via Homebrew or the system.

## Steps

### Step 1 — Verify SSH key connectivity

**Where:** Mac

```bash
ssh -o BatchMode=yes admin@192.168.1.5 'echo "SSH OK"'
```

**Expected output:**
```
SSH OK
```

**Notes:** If this fails with "Permission denied", ensure your SSH key is loaded:
`ssh-add ~/.ssh/id_rsa`. If the host key is unrecognised, run `ssh-keygen -R 192.168.1.5`
and reconnect once interactively. Do not proceed until this step passes.

---

### Step 2 — Install Ansible via Homebrew

**Where:** Mac

```bash
brew install ansible
```

**Expected output:**
```
==> Fetching ansible
==> Installing ansible
...
==> Summary
🍺  /opt/homebrew/Cellar/ansible/...
```

**Notes:** If Homebrew is not installed:
```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```
If Ansible is already installed (`brew list ansible` returns a path), run `brew upgrade ansible` instead.

---

### Step 3 — Verify Ansible installation

**Where:** Mac

```bash
ansible --version
```

**Expected output:**
```
ansible [core 2.x.x]
  config file = None
  configured module search path = [...]
  ansible python module location = ...
  ansible collection location = ...
  executable location = /opt/homebrew/bin/ansible
  python version = 3.x.x ...
```

**Notes:** Exact version numbers will vary. The important thing is that it runs without error.

---

### Step 4 — Test Ansible can reach the Pi (ad-hoc ping)

**Where:** Mac

```bash
ansible all -i '192.168.1.5,' -u admin --private-key ~/.ssh/id_rsa -m ping
```

**Expected output:**
```
192.168.1.5 | SUCCESS => {
    "changed": false,
    "ping": "pong"
}
```

**Notes:** The trailing comma after the IP (`'192.168.1.5,'`) is required when passing an
ad-hoc inventory on the command line — it tells Ansible this is a list, not a file path.
The `--private-key` flag may be omitted if your SSH agent already has the key loaded
(`ssh-add -l` shows the key).

---

### Step 5 — Install required Ansible collections

**Where:** Mac

```bash
ansible-galaxy collection install community.general
```

**Expected output:**
```
Starting galaxy collection install process
Process install dependency map
Starting collection install process
Downloading https://galaxy.ansible.com/...
Installing 'community.general:x.x.x' to '...'
community.general:x.x.x was installed successfully
```

**Notes:** The `community.general` collection provides the `ufw` module used in P3-02.
If already installed, Ansible will print `Nothing to do. All requested collections are already installed.`

## Verification Checklist

- [ ] `ansible --version` outputs a version string without errors
- [ ] `which ansible-playbook` returns `/opt/homebrew/bin/ansible-playbook` (or similar)
- [ ] `ansible all -i '192.168.1.5,' -u admin -m ping` returns `"ping": "pong"`
- [ ] `ansible-galaxy collection list | grep community.general` shows the collection installed

## Rollback

```bash
brew uninstall ansible
```

## Ansible Integration

**Should this become a role/task?** No — Ansible itself is the control-node prerequisite,
not a managed-node configuration.

## Files Modified

| File | Location | Change |
|------|----------|--------|
| (none in repo) | Mac system | Ansible installed via Homebrew |
