# SSD Boot — Replace SD Card with USB SSD

> **Phase:** 8 | **Task:** 02 | **ID:** P8-02 | **Effort:** high | **Risk:** high

## Goal

Boot the Pi from a USB-attached SSD instead of the SD card for dramatically better
reliability, write endurance, and read/write performance.

## Prerequisites

- [ ] P2-03 — Full Ansible playbook verified and committed (full rebuild capability).
- [ ] A USB SSD or USB thumb drive (USB 3.0 SSD recommended — e.g., Samsung T7, Western
  Digital Elements) with at least 32GB capacity.

## Context

The Pi 4 bootloader can be configured to boot from USB before SD card. This task clones
the existing SD card to the SSD, updates the bootloader boot order, and verifies the Pi
boots from the SSD. The SD card remains as a fallback. **Risk is high** because a mistake
can leave the Pi unbootable — the Ansible playbook (P2-03) provides the recovery path
(full rebuild from scratch). **Do this task during a maintenance window** when a temporary
outage is acceptable. DNS will be unavailable during the reboot sequence.

Key facts for Pi 4:
- USB boot requires `rpi-eeprom` firmware ≥ 2020-09-03 (likely already met on Debian 12).
- USB boot order is set via `rpi-eeprom-config` — no `raspi-config` required.
- After cloning, the SSD partition UUID must be updated in the Pi's boot config.

## Steps

### Step 1 — Run backup before making changes

**Where:** Mac

```bash
bash ~/Git/pi/scripts/backup.sh
```

**Expected output:**
```
[✓] Backup complete: /Users/<you>/backups/pi
```

---

### Step 2 — Check current EEPROM version and boot order

**Where:** Pi

```bash
sudo rpi-eeprom-update
vcgencmd bootloader_version
vcgencmd bootloader_config | grep BOOT_ORDER
```

**Expected output for `BOOT_ORDER`:** Something like `BOOT_ORDER=0xf41` (SD, USB, network)
or `BOOT_ORDER=0x1` (SD only).

Current EEPROM version should be 2020-09-03 or later — any recent Pi 4 meets this.

---

### Step 3 — Update EEPROM to enable USB boot priority

**Where:** Pi

Update the EEPROM firmware to latest stable:

```bash
sudo apt update
sudo apt install rpi-eeprom -y
sudo rpi-eeprom-update -a
```

If an update was applied, reboot before continuing:

```bash
sudo reboot
```

Wait 60 seconds and reconnect:

```bash
sleep 60 && ssh admin@192.168.1.5 'echo "Pi is back"'
```

---

### Step 4 — Set USB boot priority in EEPROM config

**Where:** Pi

```bash
# Extract current EEPROM config
sudo rpi-eeprom-config --out /tmp/boot.conf

# Set USB before SD in boot order
# BOOT_ORDER values: 0x4 = USB-MSD, 0x1 = SD, 0xf = restart cycle
sudo sed -i 's/^BOOT_ORDER=.*/BOOT_ORDER=0xf41/' /tmp/boot.conf

# Apply the updated config
sudo rpi-eeprom-config --apply /tmp/boot.conf

# Verify
vcgencmd bootloader_config | grep BOOT_ORDER
```

**Expected output:**
```
BOOT_ORDER=0xf41
```

**Notes:** `0xf41` = try USB (4) first, then SD (1), then restart (f). The new EEPROM config
takes effect on the next reboot — do not reboot yet.

---

### Step 5 — Attach the USB SSD and identify it

**Where:** Pi

Attach the USB SSD to a USB 3.0 port (blue ports) on the Pi.

```bash
lsblk
```

**Expected output:**
```
NAME        MAJ:MIN RM   SIZE RO TYPE MOUNTPOINT
mmcblk0     179:0    0  31.9G  0 disk
├─mmcblk0p1 179:1    0   256M  0 part /boot/firmware
└─mmcblk0p2 179:2    0  31.6G  0 part /
sda           8:0    0 476.9G  0 disk         <-- USB SSD
```

Note the SSD device name (typically `sda`). **Confirm it's the SSD** — do not mistake it
for an external drive with important data.

```bash
sudo fdisk -l /dev/sda | head -5
```

Verify capacity matches your SSD.

---

### Step 6 — Clone SD card to SSD

**Where:** Pi

Install `rpi-clone` (a safe Pi-aware cloning tool):

```bash
sudo apt install git -y
git clone https://github.com/billw2/rpi-clone.git /tmp/rpi-clone
sudo cp /tmp/rpi-clone/rpi-clone /usr/local/bin/
```

Run the clone (replaces SD contents onto SSD — SSD data will be overwritten):

```bash
sudo rpi-clone sda
```

When prompted:
- Accept the partition layout.
- Accept the PARTUUID update (rpi-clone will update `/boot/firmware/cmdline.txt` on the SSD
  to use the SSD's PARTUUID automatically).

**Expected output:**
```
...
Cloning to /dev/sda
...
Done, cloned to /dev/sda
```

**Notes:** The clone typically takes 10–20 minutes depending on SD card size and data volume.

---

### Step 7 — Verify the SSD partition layout

**Where:** Pi

```bash
lsblk /dev/sda
```

**Expected output:**
```
sda           8:0    0 476.9G  0 disk
├─sda1          8:1    0   256M  0 part
└─sda2          8:2    0 476.6G  0 part
```

Verify `cmdline.txt` on the SSD partition points to the SSD's PARTUUID (not the SD card's):

```bash
sudo mkdir -p /mnt/ssdboot
sudo mount /dev/sda1 /mnt/ssdboot
cat /mnt/ssdboot/cmdline.txt
sudo umount /mnt/ssdboot
```

The `root=PARTUUID=...` value must match `blkid /dev/sda2 | grep PARTUUID`.

---

### Step 8 — Reboot and verify the Pi boots from SSD

**Where:** Mac / Pi

Reboot the Pi:

```bash
ssh admin@192.168.1.5 'sudo reboot'
```

Wait ~60 seconds, then reconnect:

```bash
sleep 60 && ssh admin@192.168.1.5 'echo "Pi is back"'
```

Verify boot device on Pi:

```bash
findmnt / | grep -o '/dev/[a-z0-9]*'
```

**Expected output:** `/dev/sda2` (SSD, not `mmcblk0p2`).

```bash
lsblk | grep -E "sda|mmc"
```

The SD card (`mmcblk0`) should be present but unmounted (no MOUNTPOINT).

---

### Step 9 — Verify all services are healthy after SSD boot

**Where:** Pi

```bash
systemctl is-active pihole-FTL unbound ssh ufw fail2ban
pihole status
nslookup google.com 192.168.1.5
nslookup doubleclick.net 192.168.1.5
```

**Expected output:** All `active`; Pi-hole blocking enabled; google.com resolves; doubleclick.net returns `0.0.0.0`.

---

### Step 10 — Keep SD card as emergency fallback

**Where:** Physical (do not remove SD card)

Leave the SD card in the Pi. The EEPROM boot order (`0xf41`) tries USB first, then SD.
If the SSD ever fails to boot, the Pi will automatically fall back to the SD card.

Label the SD card: `"Fallback SD — last cloned <DATE>"`.

Update README to note: "Pi now boots from USB SSD. SD card is fallback only. Re-clone SD
after major changes with: `sudo rpi-clone mmcblk0`".

---

### Step 11 — Commit README update

**Where:** Mac

```bash
cd ~/Git/pi
git add README.md
git commit -m "docs: note Pi now boots from USB SSD, SD is fallback"
```

## Verification Checklist

- [ ] `findmnt /` → `/dev/sda2` (booting from SSD)
- [ ] `vcgencmd bootloader_config | grep BOOT_ORDER` → `BOOT_ORDER=0xf41`
- [ ] `lsblk` shows SSD mounted at `/` and SD card unmounted
- [ ] `systemctl is-active pihole-FTL unbound ssh ufw fail2ban` → all `active`
- [ ] `nslookup google.com 192.168.1.5` → resolves
- [ ] `nslookup doubleclick.net 192.168.1.5` → `0.0.0.0`
- [ ] `df -h /` shows SSD capacity (not SD card size)

## Rollback

If the Pi does not boot from the SSD after reboot:

1. The Pi should automatically fall back to the SD card (boot order `0xf41`).
2. If not, remove the SSD — the Pi will boot from SD card only.
3. To revert EEPROM boot order:

```bash
sudo rpi-eeprom-config --out /tmp/boot.conf
sudo sed -i 's/^BOOT_ORDER=.*/BOOT_ORDER=0x1/' /tmp/boot.conf
sudo rpi-eeprom-config --apply /tmp/boot.conf
sudo reboot
```

## Ansible Integration

**Should this become a role/task?** No — boot media migration is a one-time physical
operation that cannot be automated by Ansible in a meaningful way. The Ansible playbook
(P2-03) still applies after SSD migration — it manages the OS configuration, not the
boot device.

## Files Modified

| File | Location | Change |
|------|----------|--------|
| EEPROM config | Pi | BOOT_ORDER set to 0xf41 |
| `/boot/firmware/cmdline.txt` on SSD | Pi (SSD) | PARTUUID updated by rpi-clone |
| `README.md` | repo | boot device documentation updated |
