# SD Card Health Monitoring

> **Phase:** 4 | **Task:** 02 | **ID:** P4-02 | **Effort:** low | **Risk:** low

## Goal

Add SD card health indicators to `check_health.sh` so each health check surfaces early
warning signs of SD card degradation.

## Prerequisites

- [ ] P2-03 — Full Ansible playbook must be verified and committed.

## Context

SD cards don't support S.M.A.R.T. (so `smartctl` doesn't work for them), but the Linux
kernel exposes block device I/O statistics at `/sys/block/mmcblk0/stat`. The Pi's SD card
is typically `/dev/mmcblk0`. Wear cannot be read directly from most SD cards, but you can
monitor read/write error counts via `dmesg` and track I/O stats over time. Additionally,
`vcgencmd` already reports SD card throttle state. This task adds two checks to
`check_health.sh`: (1) kernel error messages related to the SD card, (2) a one-line
snapshot of I/O stats.

## Steps

### Step 1 — Verify the SD card device name on the Pi

**Where:** Pi

```bash
lsblk -d -o NAME,TYPE,SIZE
```

**Expected output:**
```
NAME    TYPE  SIZE
mmcblk0 disk  ...G
```

**Notes:** The SD card should be `mmcblk0`. If it shows differently (e.g., `sda` because
you're already on SSD — see P8-02), adjust the device name in subsequent steps.

---

### Step 2 — Read current I/O stats manually

**Where:** Pi

```bash
cat /sys/block/mmcblk0/stat
```

**Expected output:** 11 space-separated numbers:
```
  1234    567   89012   3456    789   1011  121314  151617    0  18192  203040
```

Fields (in order): reads completed, reads merged, sectors read, time reading (ms),
writes completed, writes merged, sectors written, time writing (ms), I/Os in progress,
time doing I/Os (ms), weighted time doing I/Os (ms).

**Notes:** A snapshot is useful; trending over time would require a dedicated monitoring
tool. This check surfaces gross anomalies.

---

### Step 3 — Check for kernel SD card errors

**Where:** Pi

```bash
sudo dmesg | grep -i "mmcblk\|mmc\|sd card" | grep -i "error\|fail\|reset\|timeout" | tail -10
```

**Expected output (healthy system):** (no output — silence means no errors)

If errors are present, the output will show lines like:
```
[12345.678] mmcblk0: error -110 sending status command, retrying
```

---

### Step 4 — Add SD health section to check_health.sh

**Where:** Mac

Open `~/Git/pi/scripts/check_health.sh` and add the following block after the `-- SD Card Throttle --` section:

```bash
echo ""
echo "-- SD Card Health --"
echo "  I/O stats (/sys/block/mmcblk0/stat):"
if [[ -f /sys/block/mmcblk0/stat ]]; then
  read -r reads_ok _ sectors_read _ writes_ok _ sectors_written _ _ _ _ \
    < /sys/block/mmcblk0/stat
  echo "    Reads:  ${reads_ok} completed, ${sectors_read} sectors"
  echo "    Writes: ${writes_ok} completed, ${sectors_written} sectors"
else
  echo "    /sys/block/mmcblk0/stat not found (SSD or unusual device?)"
fi

echo "  Kernel errors (last 5):"
dmesg_errors=$(dmesg 2>/dev/null | grep -i "mmcblk\|mmc0" | grep -i "error\|fail\|reset\|timeout" | tail -5)
if [[ -z "$dmesg_errors" ]]; then
  echo "    none"
else
  echo "$dmesg_errors" | sed 's/^/    /'
fi
```

---

### Step 5 — Deploy the updated script to the Pi

**Where:** Mac

```bash
rsync -av ~/Git/pi/scripts/check_health.sh admin@192.168.1.5:~/pi/scripts/check_health.sh
```

**Expected output:**
```
sending incremental file list
check_health.sh
sent ... bytes  received ... bytes
```

---

### Step 6 — Test the updated script

**Where:** Pi

```bash
bash ~/pi/scripts/check_health.sh 2>&1 | grep -A 10 "SD Card"
```

**Expected output:**
```
-- SD Card Health --
  I/O stats (/sys/block/mmcblk0/stat):
    Reads:  XXXXX completed, XXXXXXXX sectors
    Writes: XXXXX completed, XXXXXXXX sectors
  Kernel errors (last 5):
    none
```

## Verification Checklist

- [ ] `check_health.sh` contains the `-- SD Card Health --` section from Step 4
- [ ] Running `bash ~/pi/scripts/check_health.sh` on the Pi shows the SD health section
- [ ] No Python or external tool dependencies are introduced (pure bash)
- [ ] Kernel error check returns "none" on a healthy Pi

## Rollback

Remove the SD health block added in Step 4 from `check_health.sh` and redeploy:

```bash
rsync -av ~/Git/pi/scripts/check_health.sh admin@192.168.1.5:~/pi/scripts/check_health.sh
```

## Ansible Integration

**Should this become a role/task?** Yes — add a task to `roles/security/tasks/main.yml` to
deploy `check_health.sh` from the repo to `~/pi/scripts/check_health.sh` on the Pi:

```yaml
- name: Deploy check_health.sh
  ansible.builtin.copy:
    src: "{{ playbook_dir }}/../scripts/check_health.sh"
    dest: /home/admin/pi/scripts/check_health.sh
    owner: admin
    group: admin
    mode: "0755"
```

## Files Modified

| File | Location | Change |
|------|----------|--------|
| `scripts/check_health.sh` | repo + Pi | SD card health section added |
