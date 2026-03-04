# Flash SD Card

> **Phase:** 0 | **Task:** 00 | **ID:** P0-00 | **Effort:** low | **Risk:** low

## Goal

Flash a fresh Raspberry Pi OS Lite 64-bit (bookworm) image to the SD card with hostname, user,
SSH key, and locale pre-configured so the Pi boots directly into a usable state.

## Prerequisites

- [ ] None — this is the first task.

## Context

`rpi-imager` supports "advanced settings" (gear icon or Ctrl+Shift+X) that embed hostname,
user credentials, SSH public key, and locale directly into the image before flashing. This
eliminates the need for a monitor/keyboard on first boot. The admin user (`admin`) is created
here with a temporary password; password auth will be disabled in P3-01. The Pi must be
connected via Ethernet for the static IP assignment in P0-01 to work reliably.

## Steps

### Step 1 — Install rpi-imager (if not already installed)

**Where:** Mac

```bash
brew install --cask raspberry-pi-imager
```

**Expected output:**
```
==> Installing Cask raspberry-pi-imager
...
raspberry-pi-imager was successfully installed!
```

**Notes:** If already installed, skip this step. Verify with `ls /Applications/ | grep -i imager`.

---

### Step 2 — Open rpi-imager and select image

**Where:** Mac (GUI)

1. Open **Raspberry Pi Imager** from Applications.
2. Click **"Choose OS"** → **Raspberry Pi OS (other)** → **Raspberry Pi OS Lite (64-bit)**.
   - Confirm the description says "Bookworm" (Debian 12). If it says "Bullseye", scroll down or
     check for a newer release.
3. Click **"Choose Storage"** → select your SD card (typically 16 GB or 32 GB).

**Expected output:** Both fields show the selected image name and SD card device.

**Notes:** Do NOT click "Next/Write" yet — configure advanced settings first.

---

### Step 3 — Configure advanced settings

**Where:** Mac (GUI)

Click the **gear icon** (or press Ctrl+Shift+X) to open OS Customisation. Set the following:

| Setting | Value |
|---------|-------|
| Hostname | `pi` |
| Username | `admin` |
| Password | (set a strong temporary password — you will disable password auth in P3-01) |
| Enable SSH | checked |
| SSH auth type | Use public key |
| Public key | contents of `~/.ssh/id_rsa.pub` |
| Locale / Timezone | `Europe/Berlin` |
| Keyboard layout | `de` |
| Wireless LAN | (leave unconfigured — Pi will use Ethernet) |

Click **Save**.

**Expected output:** Settings saved; gear icon no longer shows a warning indicator.

**Notes:** To get your public key: `cat ~/.ssh/id_rsa.pub` on the Mac. Copy the entire line
including the `ssh-rsa` prefix and trailing comment.

---

### Step 4 — Flash the SD card

**Where:** Mac (GUI)

Click **Write** (or **Next → Write**). Confirm the overwrite warning when prompted.

**Expected output:**
```
Writing...
Verifying...
Write Successful
```

**Notes:** Flashing a 16 GB card takes 3–10 minutes depending on SD card speed.
Do not eject the card until rpi-imager shows the success dialog.

---

### Step 5 — Boot the Pi

**Where:** Physical

1. Eject the SD card from the Mac.
2. Insert the SD card into the Pi.
3. Connect the Pi to the router via Ethernet.
4. Connect the power supply.
5. Wait ~60 seconds for first boot (cloud-init and SSH key injection run on first boot).

**Expected output:** (No terminal output — Pi is booting.)

**Notes:** The green activity LED should blink repeatedly during boot. If it stays solid or
does not light up at all, the SD card may not be seated properly or the image may be corrupt.

---

### Step 6 — Find the DHCP IP address

**Where:** Mac

```bash
arp -n | grep -i "b8:27:eb\|dc:a6:32\|e4:5f:01"
```

**Expected output:**
```
192.168.1.x    b8:27:eb:xx:xx:xx    ...
```

**Notes:** The grep patterns match the three Raspberry Pi MAC address prefixes. If the Pi
does not appear after 90 seconds, check the router's DHCP table at http://192.168.1.1 →
Heimnetz → Netzwerk → IP-Adressen. The DHCP IP will be used only for P0-01; after that the
Pi will always be at `192.168.1.5`.

---

### Step 7 — Verify SSH connectivity

**Where:** Mac

Replace `<dhcp-ip>` with the IP found in Step 6.

```bash
ssh admin@<dhcp-ip> 'echo "SSH OK"'
```

**Expected output:**
```
SSH OK
```

**Notes:** On first connection you will be prompted to accept the host key fingerprint — type
`yes`. If you get "Permission denied (publickey)", ensure `~/.ssh/id_rsa` is loaded:
`ssh-add ~/.ssh/id_rsa`. If you get a connection timeout, the Pi is still booting — wait
another 30 seconds and retry.

---

## Verification Checklist

- [ ] `ssh admin@<dhcp-ip> 'hostname'` → `pi`
- [ ] `ssh admin@<dhcp-ip> 'uname -m'` → `aarch64`
- [ ] `ssh admin@<dhcp-ip> 'lsb_release -cs'` → `bookworm`
- [ ] `ssh admin@<dhcp-ip> 'date'` → current date/time (timezone may show UTC until P0-02)

## Rollback

If the flash fails or the Pi does not boot, re-flash from scratch:

**Where:** Mac (GUI)

Re-open rpi-imager, re-select image and storage, re-apply advanced settings, and click Write again.
The SD card contents will be overwritten completely.

## Ansible Integration

**Should this become a role/task?** No — physical hardware provisioning cannot be automated via Ansible.

## Files Modified

| File | Location | Change |
|------|----------|--------|
| SD card filesystem | Physical SD card | Raspberry Pi OS Lite written |
