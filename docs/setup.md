# Setup Guide

Step-by-step from bare SD card to fully running stack. No need to leave this file.

## What You Need

**Hardware:**
- Raspberry Pi 4 (any RAM variant)
- microSD card (16 GB+, 64 GB recommended)
- Official Raspberry Pi USB-C power supply (5.1V 3A)
- Ethernet cable connected to your router

**Software on your Mac:**
- [Raspberry Pi Imager](https://www.raspberrypi.com/software/) — `brew install --cask raspberry-pi-imager`
- [Ansible](https://docs.ansible.com/) — `brew install ansible`
- [mkcert](https://github.com/FiloSottile/mkcert) — `brew install mkcert`

**Accounts:**
- An [ntfy.sh](https://ntfy.sh) topic for push alerts to your phone

**SSH key pair:**
- An existing key at `~/.ssh/id_rsa` (or similar). If you don't have one: `ssh-keygen -t ed25519`

## Overview

The setup has three phases:

```
Manual bootstrap (Steps 1-4)  →  Ansible deploy (Step 5)  →  Manual post-deploy (Steps 6-7)
        ~20 min                       ~10 min                       ~15 min
```

Steps 1-3 prepare the Pi's OS manually. Step 4 configures Ansible on your Mac. Step 5 deploys the entire stack automatically. Steps 6-7 handle two things that can't be automated: TLS certificates and Uptime Kuma's first-run wizard.

**Estimated total time: ~45 minutes.**

---

## Step 1 — Flash the SD Card

**Where:** Mac (GUI)

### 1a. Install Raspberry Pi Imager

```bash
brew install --cask raspberry-pi-imager
```

If already installed, skip this. Verify with `ls /Applications/ | grep -i imager`.

### 1b. Select image and storage

1. Open **Raspberry Pi Imager** from Applications.
2. Click **"Choose OS"** > **Raspberry Pi OS (other)** > **Raspberry Pi OS Lite (64-bit)**.
   - Confirm the description says "Bookworm" (Debian 12).
3. Click **"Choose Storage"** > select your SD card.

Do NOT click Write yet — configure advanced settings first.

### 1c. Configure advanced settings

Click the **gear icon** (or Ctrl+Shift+X) to open OS Customisation:

| Setting | Value |
|---------|-------|
| Hostname | `pi` |
| Username | `admin` |
| Password | (set a strong temporary password — disabled later by Ansible) |
| Enable SSH | checked |
| SSH auth type | Use public key |
| Public key | contents of `~/.ssh/id_rsa.pub` |
| Locale / Timezone | your timezone (e.g. `Europe/Berlin`) |
| Keyboard layout | your layout (e.g. `de`) |
| Wireless LAN | leave unconfigured — the Pi uses Ethernet |

Click **Save**.

> **Note:** To get your public key: `cat ~/.ssh/id_rsa.pub`. Copy the entire line including the `ssh-rsa` (or `ssh-ed25519`) prefix.

### 1d. Flash

Click **Write**. Confirm the overwrite warning.

```
Writing...
Verifying...
Write Successful
```

Flashing takes 3-10 minutes depending on your SD card speed. Do not eject until the success dialog appears.

### 1e. Boot the Pi

1. Eject the SD card from the Mac.
2. Insert it into the Pi.
3. Connect the Pi to the router via Ethernet.
4. Connect the power supply.
5. Wait ~60 seconds for first boot.

> **Note:** The green activity LED should blink during boot. If it stays solid or doesn't light up, the SD card may not be seated properly.

### 1f. Find the Pi's DHCP IP

```bash
arp -n | grep -i "b8:27:eb\|dc:a6:32\|e4:5f:01"
```

**Expected output:**
```
192.168.1.x    b8:27:eb:xx:xx:xx    ...
```

The grep patterns match Raspberry Pi MAC address prefixes. If the Pi doesn't appear after 90 seconds, check your router's DHCP table (e.g. http://192.168.1.1).

### 1g. Verify SSH

Replace `<dhcp-ip>` with the IP from above:

```bash
ssh admin@<dhcp-ip> 'echo "SSH OK"'
```

**Expected output:** `SSH OK`

> **Note:** Accept the host key fingerprint on first connection (type `yes`). If you get "Permission denied (publickey)", run `ssh-add ~/.ssh/id_rsa`.

---

## Step 2 — Configure Static IP

**Where:** Pi via SSH

The Pi needs a static IP (`192.168.1.5`) so it's always reachable at a predictable address.

### 2a. SSH into the Pi

```bash
ssh admin@<dhcp-ip>
```

### 2b. Back up the network config

```bash
sudo cp /etc/dhcpcd.conf /etc/dhcpcd.conf.bak
```

### 2c. Add static IP block

```bash
sudo tee -a /etc/dhcpcd.conf <<'EOF'

# Static IP
interface eth0
static ip_address=192.168.1.5/24
static routers=192.168.1.1
static domain_name_servers=127.0.0.1
EOF
```

> **DNS chicken-and-egg note:** `domain_name_servers` is set to `127.0.0.1` because Pi-hole (installed in Step 5) will handle DNS. Until then, DNS queries *from the Pi itself* will fail. This is fine — Step 3 includes a temporary workaround for `apt`.

### 2d. Verify the block was appended

```bash
tail -8 /etc/dhcpcd.conf
```

You should see the static IP block at the end.

### 2e. Reboot

```bash
sudo reboot
```

The SSH connection will close.

### 2f. Clear stale SSH host keys

**Where:** Mac

```bash
ssh-keygen -R <dhcp-ip>
ssh-keygen -R 192.168.1.5
```

### 2g. Verify static IP

Wait ~30 seconds, then:

```bash
ssh admin@192.168.1.5 'ip addr show eth0 | grep inet'
```

**Expected output:**
```
    inet 192.168.1.5/24 brd 192.168.1.255 scope global eth0
```

---

## Step 3 — Update Packages

**Where:** Pi via SSH

### 3a. Temporarily fix DNS for apt

Since Pi-hole isn't installed yet, `apt` can't resolve hostnames. Temporarily point DNS to the router:

```bash
sudo sed -i 's/domain_name_servers=127.0.0.1/domain_name_servers=192.168.1.1/' /etc/dhcpcd.conf
sudo systemctl restart dhcpcd
```

### 3b. Check Debian version

```bash
lsb_release -cs
```

**Expected output:** `bookworm`

If this says `bullseye`, you need a dist-upgrade — see [P0-02](history/phase-0-pre-ansible/P0-02-debian12-upgrade.md) Steps 2-4 for the full procedure. If it says `bookworm`, continue below.

### 3c. Upgrade packages

```bash
sudo apt update && sudo apt upgrade -y --force-confold
```

This may take 5-15 minutes. The `--force-confold` flag preserves existing config files (including the static IP block from Step 2).

### 3d. Clean up

```bash
sudo apt autoremove -y
```

### 3e. Revert DNS back to localhost

```bash
sudo sed -i 's/domain_name_servers=192.168.1.1/domain_name_servers=127.0.0.1/' /etc/dhcpcd.conf
sudo systemctl restart dhcpcd
```

### 3f. Verify

```bash
lsb_release -cs        # → bookworm
uname -r               # → 6.x.x (kernel version)
```

---

## Step 4 — Prepare Ansible

**Where:** Mac terminal

### 4a. Install Ansible

```bash
brew install ansible
```

Verify: `ansible --version`

### 4b. Clone this repo

```bash
git clone <repo-url>
cd pi
```

### 4c. Create the secrets file

```bash
mkdir -p ansible/group_vars/pi
```

Create `ansible/group_vars/pi/vault.yml` with:

```yaml
vault_pihole_api_password: "your-pihole-web-password"
vault_ntfy_topic: "your-ntfy-topic-name"
```

Replace the placeholder values with your actual Pi-hole admin password and ntfy.sh topic name.

### 4d. Encrypt the secrets

```bash
ansible-vault encrypt ansible/group_vars/pi/vault.yml
```

You'll be prompted to set a vault password. Remember it — you'll need it for every deploy.

### 4e. Update inventory

Edit `ansible/inventory.yml` and verify:
- The Pi's IP address is `192.168.1.5` (or update to match your network)
- The SSH key path points to your private key (e.g. `~/.ssh/id_rsa`)

---

## Step 5 — Deploy

**Where:** Mac terminal

> **Ansible takes over from here.** One playbook deploys the entire stack: Pi-hole, Unbound recursive DNS, security hardening (SSH, Fail2ban, UFW, unattended upgrades), operational tooling (Log2RAM, maintenance timer, scripts), and the monitoring stack (Uptime Kuma, Prometheus, Grafana, Pi-hole Exporter).

### 5a. Dry run (preview changes)

```bash
ansible-playbook ansible/site.yml --check --diff
```

Review the output. Nothing is changed on the Pi during `--check` mode.

### 5b. Apply

```bash
ansible-playbook ansible/site.yml
```

You'll be prompted for the vault password from Step 4d.

**Expected timing:** 5-10 minutes on a fresh Pi.

**What to expect:** The playbook installs and configures all services. On a successful run, the final output shows a play recap with `failed=0`. A second run should show `changed=0` (idempotent).

---

## Step 6 — TLS Certificate

**Where:** Mac + Pi via SSH

Pi-hole's web UI needs a TLS certificate for HTTPS. This uses `mkcert` to generate a locally-trusted certificate. This step cannot be automated because the mkcert CA private key lives on your Mac.

### 6a. Initialise the mkcert local CA

**Where:** Mac

```bash
mkcert -install
```

If already installed, this is a no-op. You'll see:
```
The local CA is already installed in the system trust store!
```

### 6b. Generate the certificate

**Where:** Mac

```bash
cd /tmp && mkcert -cert-file tls.crt -key-file tls.key pi.hole pi.local 192.168.1.5
```

This creates a certificate valid for three names: `pi.hole`, `pi.local`, and `192.168.1.5`.

### 6c. Combine cert and key into a single PEM

**Where:** Mac

```bash
cat /tmp/tls.crt /tmp/tls.key > /tmp/tls.pem
```

Verify it contains both parts:

```bash
grep -c "BEGIN" /tmp/tls.pem
```

**Expected output:** `2`

### 6d. Copy the PEM to the Pi

**Where:** Mac

```bash
scp /tmp/tls.pem admin@192.168.1.5:/tmp/tls.pem
```

### 6e. Install the certificate on the Pi

**Where:** Pi

```bash
ssh admin@192.168.1.5
sudo mv /tmp/tls.pem /etc/pihole/tls.pem
sudo chown pihole:pihole /etc/pihole/tls.pem
sudo chmod 600 /etc/pihole/tls.pem
```

### 6f. Configure Pi-hole to use the certificate

**Where:** Pi

```bash
sudo pihole setconfig webserver.tls.cert "/etc/pihole/tls.pem"
sudo pihole setconfig webserver.tls.validity 0
```

> **Note:** `validity = 0` disables Pi-hole's built-in certificate renewal, since mkcert certificates have multi-year validity and are renewed manually.

### 6g. Restart Pi-hole

**Where:** Pi

```bash
sudo systemctl restart pihole-FTL
sleep 3
sudo systemctl status pihole-FTL --no-pager
```

Confirm it shows `Active: active (running)`.

### 6h. Install the mkcert CA on the Pi

This lets tools on the Pi (like `curl`) trust the certificate too.

**Where:** Mac

```bash
scp "$(mkcert -CAROOT)/rootCA.pem" admin@192.168.1.5:/tmp/mkcert-local-ca.crt
```

**Where:** Pi

```bash
sudo mv /tmp/mkcert-local-ca.crt /usr/local/share/ca-certificates/mkcert-local-ca.crt
sudo update-ca-certificates
```

**Expected output:**
```
Updating certificates in /etc/ssl/certs...
1 added, 0 removed; done.
```

### 6i. Verify HTTPS

**Where:** Mac

```bash
curl -s https://pi.hole/admin | head -5
```

**Expected output:** HTML starting with `<!doctype html>`.

> **Note:** Your Mac must resolve `pi.hole` to `192.168.1.5`. If your Mac uses the Pi as its DNS server (set via router DHCP), this works automatically. Otherwise, add `192.168.1.5 pi.hole` to `/etc/hosts`.

Also verify from the Pi:

```bash
ssh admin@192.168.1.5 'curl -s https://pi.hole/admin | head -5'
```

### 6j. Clean up temp files

**Where:** Mac

```bash
rm /tmp/tls.crt /tmp/tls.key /tmp/tls.pem
```

---

## Step 7 — Uptime Kuma First-Run

**Where:** Mac browser

Uptime Kuma is installed by Ansible but requires one-time setup via its web UI.

### 7a. Open the dashboard

Navigate to `http://192.168.1.5:3001` in your browser.

### 7b. Create an admin account

On first visit, you'll be prompted to create a username and password. This is the Uptime Kuma admin account — it's separate from the Pi's `admin` user.

### 7c. Add monitors

Click **"Add New Monitor"** and create monitors for:

| Monitor | Type | Target |
|---------|------|--------|
| DNS resolution | DNS | Query `google.com` via `192.168.1.5` |
| Pi-hole web UI | HTTP(s) | `https://192.168.1.5/admin` |
| Internet connectivity | HTTP(s) | `https://1.1.1.1` (or any reliable external endpoint) |

### 7d. Configure ntfy.sh notifications

1. Go to **Settings** > **Notifications**.
2. Click **"Setup Notification"**.
3. Select **ntfy** as the notification type.
4. Enter your ntfy.sh topic URL (e.g. `https://ntfy.sh/your-topic-name`).
5. Click **Test** to verify you receive a push notification on your phone.
6. Enable the notification for all monitors.

---

## Verify Everything Works

Run through this checklist to confirm the full stack is healthy:

**DNS resolution:**
```bash
# From the Mac — query Pi-hole
dig google.com @192.168.1.5 +short
# Expected: an IP address

# Test ad-blocking
dig ads.google.com @192.168.1.5 +short
# Expected: 0.0.0.0
```

**Unbound (recursive resolver):**
```bash
ssh admin@192.168.1.5 'dig google.com @127.0.0.1 -p 5335 +short'
# Expected: an IP address
```

**HTTPS web UI:**
```bash
curl -sI https://pi.hole/admin | head -1
# Expected: HTTP/2 200
```

**Monitoring services:**
```bash
ssh admin@192.168.1.5 'systemctl is-active uptime-kuma pihole-exporter prometheus grafana-server'
# Expected: four lines of "active"
```

**Alerts:**
- Check Uptime Kuma at `http://192.168.1.5:3001` — all monitors should show green.
- Send a test notification from Uptime Kuma to verify ntfy.sh delivery.

**Full health check (remote, no SSH needed):**
```bash
ansible raspberrypi -i ansible/inventory.yml -m script -a scripts/check_health.sh --become
```

---

## What's Next

- **Day-to-day operations:** See [operations.md](operations.md) for per-service config reference, common commands, health checks, and troubleshooting.
- **Build history:** See [history/overview.md](history/overview.md) for the full narrative of how this stack was built phase by phase.
- **DNS tuning:** Optionally customise blocklists and regex filters via the Pi-hole web UI at `https://pi.hole/admin` > Adlists / Regex filter.
