# [Task Title]

> **Tier:** [0-5] | **Task:** [NN] | **ID:** T[tier]-[nn] | **Effort:** [low/medium/high] | **Risk:** [low/medium/high]

## Goal

[One sentence describing the outcome of this task.]

## Prerequisites

- [ ] [P1-00 or "None"] — [Brief reason why this must be done first]

## Context

[2-4 sentences of background. Why this task matters, what it touches, any known gotchas.
This section exists so the executing agent does not need to search for external context.
Include relevant file paths and service names.]

## Steps

### Step 1 — [Step title]

**Where:** Mac | Pi

```bash
exact command here
```

**Expected output:**
```
key lines the terminal should show — not necessarily verbatim, but close enough to verify success
```

**Notes:** [Optional: caveats, flags explained, conditional logic, what to do if output differs]

---

### Step 2 — [Step title]

**Where:** Mac | Pi

```bash
exact command here
```

**Expected output:**
```
...
```

---

<!-- Repeat for each step -->

## Verification Checklist

Run each check and confirm the expected result before marking this task complete.

- [ ] `[command]` → `[expected result]`
- [ ] `[command]` → `[expected result]`
- [ ] Services healthy: `ssh admin@192.168.1.5 'systemctl is-active pihole-FTL unbound ssh ufw fail2ban'` → all lines show `active`

## Rollback

Steps to undo this task if something goes wrong. Run in order.

**Where:** Mac | Pi

```bash
exact rollback command
```

## Ansible Integration

**Should this become a role/task?** Yes / No / Already covered in T0-[nn]

[If Yes: name the role it belongs to, describe the task(s) to add, list any variables to parameterize.]

## Files Modified

| File | Location | Change |
|------|----------|--------|
| `filename` | Pi / Mac / repo | created / modified / deleted |
