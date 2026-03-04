# Hardware Inventory Documentation

> **Phase:** 4 | **Task:** 04 | **ID:** P4-04 | **Effort:** low | **Risk:** low

## Goal

Document the Pi's hardware details (SD card, power supply, cooling, case) in README.md so
replacements can be sourced quickly if hardware fails.

## Prerequisites

- [ ] None — this is a documentation-only task.

## Context

The README currently documents software versions but not hardware details. If the Pi fails,
knowing the exact SD card model, power supply spec, and cooling setup saves time sourcing
replacements. This task runs a set of commands on the Pi to gather hardware facts, then
adds a Hardware section to README.md.

## Steps

### Step 1 — Gather CPU and hardware info

**Where:** Pi

```bash
cat /proc/cpuinfo | grep -E "Model|Hardware|Revision|Serial"
```

**Expected output:**
```
Hardware	: BCM2835
Revision	: c03111
Serial		: 10000000xxxxxxxx
Model		: Raspberry Pi 4 Model B Rev 1.1
```

---

### Step 2 — Gather storage info

**Where:** Pi

```bash
lsblk -d -o NAME,SIZE,MODEL,TRAN
```

**Expected output:**
```
NAME    SIZE MODEL                 TRAN
mmcblk0  ...G <SD card model/ID>
```

Also check for any SD card vendor info:

```bash
cat /sys/block/mmcblk0/device/name
cat /sys/block/mmcblk0/device/manfid
cat /sys/block/mmcblk0/device/oemid
```

**Expected output:** Short strings identifying the SD card manufacturer and model. Note these
down for the README.

---

### Step 3 — Check temperature and throttle state

**Where:** Pi

```bash
vcgencmd measure_temp
vcgencmd get_throttled
```

**Expected output:**
```
temp=XX.X'C
throttled=0x0
```

**Notes:** `0x0` means healthy (no throttling). Document the typical idle temperature.

---

### Step 4 — Check power supply (via firmware flags)

**Where:** Pi

```bash
vcgencmd get_throttled
```

The hex value encodes power and temperature events. Decode it:

| Bit | Meaning |
|-----|---------|
| 0 | Under-voltage detected |
| 1 | ARM frequency capped |
| 2 | Currently throttled |
| 16 | Under-voltage occurred since boot |
| 17 | Frequency capped since boot |
| 18 | Throttling occurred since boot |

`0x0` = all clear. `0x50000` = under-voltage has occurred. Document the result.

---

### Step 5 — Gather memory info

**Where:** Pi

```bash
free -h
vcgencmd get_mem arm
vcgencmd get_mem gpu
```

**Expected output:**
```
              total        used        free
Mem:           ...G        ...M        ...G
arm=...M
gpu=...M
```

---

### Step 6 — Add Hardware section to README.md

**Where:** Mac

Open `~/Git/pi/README.md` and add a new `## Hardware` section after the existing
`## Current Overview` section. Fill in the values gathered in Steps 1-5:

```markdown
## Hardware

| Component | Details |
|-----------|---------|
| Board | Raspberry Pi 4 Model B Rev 1.1 |
| RAM | 4 GB (arm=3904M / gpu=76M split) |
| SD card | [model from Step 2] — [size]GB |
| SD card manfid | [value from Step 2] |
| Power supply | [note actual PSU — e.g. "Official Raspberry Pi USB-C 5.1V 3A PSU"] |
| Case | [describe case — e.g. "Argon ONE M.2", "official red/white", "none"] |
| Cooling | [passive/active — e.g. "passive heatsinks only", "Argon fan at 55°C"] |
| Typical idle temp | [value from Step 3]°C |
| Throttle state | 0x0 (healthy as of [date]) |

### Replacement parts
- SD card replacement: [link to same or equivalent card on Amazon/local shop]
- PSU replacement: [official Pi PSU or equivalent 5.1V 3A USB-C]
```

**Notes:** Fill in the bracketed values from the commands above. For parts you don't know
(e.g. case model), open the physical Pi and note the markings, or leave a placeholder.

## Verification Checklist

- [ ] `README.md` contains a `## Hardware` section with a filled-in table
- [ ] SD card model/manfid is documented (even if just "generic" or the manfid hex)
- [ ] Power supply is documented
- [ ] Throttle state confirmed `0x0` and noted with date

## Rollback

Remove the Hardware section from README.md if incorrect (documentation only, no system changes).

## Ansible Integration

**Should this become a role/task?** No — this is a documentation task only.

## Files Modified

| File | Location | Change |
|------|----------|--------|
| `README.md` | repo | Hardware section added |
