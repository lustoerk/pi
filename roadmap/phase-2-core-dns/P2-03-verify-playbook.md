# Verify Full Ansible Playbook

> **Phase:** 2 | **Task:** 03 | **ID:** P2-03 | **Effort:** low | **Risk:** low

## Goal

Run the complete Ansible playbook against the Pi, confirm all tasks pass with zero failures,
and verify idempotency by running it a second time with zero changes.

## Prerequisites

- [ ] P2-02 — Pi-hole role must exist and pass its own check
- [ ] P2-03 — Unbound role must exist and pass its own check
- [ ] P3-02 — Security role must exist and pass its own check

## Context

This task is the final gate for Phase 0. Running all three roles together confirms they
don't conflict and that the full playbook is idempotent — running it twice produces no
changes on the second run. A fully idempotent playbook means the Ansible code accurately
describes the Pi's desired state and can safely be re-applied at any time. After this task
passes, Phase 1-5 tasks can be implemented as additional Ansible roles.

## Steps

### Step 1 — Run backup before the full run

**Where:** Mac

```bash
bash ~/Git/pi/scripts/backup.sh
```

**Expected output:**
```
[+] Syncing Pi-hole config to /Users/<you>/backups/pi
...
[✓] Backup complete: /Users/<you>/backups/pi
```

---

### Step 2 — Run full playbook in check mode

**Where:** Mac

```bash
cd ~/Git/pi/ansible
ansible-playbook site.yml --check --diff
```

**Expected output:** All tasks show `ok` (no changes). Zero `changed`, zero `failed`.

```
PLAY RECAP ***
raspberrypi : ok=N  changed=0  unreachable=0  failed=0  skipped=0
```

**Notes:** If any task shows `changed`, review the diff output. Resolve any differences
before proceeding to the real run. Do not continue if `failed > 0`.

---

### Step 3 — Run the full playbook (real run, first pass)

**Where:** Mac

```bash
cd ~/Git/pi/ansible
ansible-playbook site.yml
```

**Expected output:**
```
PLAY RECAP ***
raspberrypi : ok=N  changed=0  unreachable=0  failed=0  skipped=0
```

All tasks should be `ok` (not `changed`) since the Pi is already in the correct state.

---

### Step 4 — Run the full playbook a second time (idempotency check)

**Where:** Mac

```bash
cd ~/Git/pi/ansible
ansible-playbook site.yml
```

**Expected output:** Identical to Step 3. `changed=0`. A second run must never make changes
if the first run already succeeded. If `changed > 0` on the second run, there is a
non-idempotent task — identify and fix it before marking this task complete.

---

### Step 5 — Run the AGENTS.md verification checklist

**Where:** Mac (via SSH)

```bash
ssh admin@192.168.1.5 'pihole status'
```

**Expected output:**
```
  [✓] FTL is listening on port 53
  [✓] Pi-hole blocking is enabled
```

```bash
ssh admin@192.168.1.5 'nslookup google.com 192.168.1.5'
```

**Expected output:** Returns an IP address (resolution works).

```bash
ssh admin@192.168.1.5 'nslookup doubleclick.net 192.168.1.5'
```

**Expected output:** Returns `0.0.0.0` or `NXDOMAIN` (blocking works).

```bash
ssh admin@192.168.1.5 'sudo sshd -T | grep passwordauthentication'
```

**Expected output:** `passwordauthentication no`

```bash
ssh admin@192.168.1.5 'sudo fail2ban-client status sshd'
```

**Expected output:** Shows `Status for the jail: sshd` with `Currently banned: 0` (or more).

---

### Step 6 — Commit the Ansible directory to git

**Where:** Mac

```bash
cd ~/Git/pi
git add ansible/
git status
```

Review the staged files. Should include: `ansible.cfg`, `inventory.yml`, `site.yml`,
`group_vars/pi/vars.yml`, and all role files (`tasks/`, `handlers/`, `templates/`, `vars/`).

```bash
git commit -m "feat(ansible): add Phase 0 playbook — pihole, unbound, security roles"
```

## Verification Checklist

- [ ] `ansible-playbook site.yml --check` exits with `failed=0, changed=0`
- [ ] First real run exits with `failed=0`
- [ ] Second real run exits with `changed=0` (idempotency confirmed)
- [ ] `pihole status` → blocking enabled, FTL on port 53
- [ ] `nslookup google.com 192.168.1.5` → resolves to an IP
- [ ] `nslookup doubleclick.net 192.168.1.5` → returns `0.0.0.0`
- [ ] `sudo sshd -T | grep passwordauthentication` → `no`
- [ ] `sudo fail2ban-client status sshd` → jail active
- [ ] Ansible directory committed to git

## Rollback

The full playbook is non-destructive (all tasks were already `ok` from Step 2). No rollback
is needed. If a specific component broke, use the rollback instructions in P2-02, P2-03, or
P3-02 for that component.

## Ansible Integration

**Should this become a role/task?** No — this is the verification task for the entire Phase 0.

## Files Modified

| File | Location | Change |
|------|----------|--------|
| `ansible/` (entire directory) | repo | committed to git |
