# WireGuard VPN Server

> **Phase:** 8 | **Task:** 00 | **ID:** P8-00 | **Effort:** high | **Risk:** medium

## Goal

Set up a WireGuard VPN server on the Pi so you can tunnel into the home network from
outside — getting Pi-hole ad-blocking and Unbound DNS while on mobile or travel.

## Prerequisites

- [ ] P2-03 — Full Ansible playbook must be verified and committed.
- [ ] FritzBox router must be configured to forward UDP port 51820 to the Pi (done in Step 9).

## Context

WireGuard is a modern VPN protocol built into the Linux kernel (available in Debian 12
without extra modules). The Pi acts as the VPN server; your Mac and iPhone are clients.
When connected, all client traffic routes through the Pi — using Pi-hole for DNS and
Unbound for recursive resolution. The WireGuard server listens on UDP port 51820. The
FritzBox forwards external UDP/51820 to `192.168.1.5`. The Pi's WireGuard interface gets
subnet `10.8.0.0/24`; the Pi is `10.8.0.1`, clients get `10.8.0.2`, `10.8.0.3`, etc.

**IP forwarding must be enabled** on the Pi for client-to-internet traffic to flow.
`iptables` MASQUERADE rules handle NAT for VPN clients going out to the internet.

**Dynamic IP note:** If your home ISP assigns a dynamic public IP, Step 10 shows how to
handle this with a free DDNS service.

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

### Step 2 — Install WireGuard

**Where:** Pi

WireGuard tools are in the Debian 12 repos:

```bash
sudo apt install wireguard wireguard-tools -y
wg --version
```

**Expected output:**
```
wireguard-tools v1.0.x ...
```

---

### Step 3 — Generate server key pair

**Where:** Pi

```bash
sudo mkdir -p /etc/wireguard
sudo chmod 700 /etc/wireguard
cd /etc/wireguard
sudo wg genkey | sudo tee server_private.key | sudo wg pubkey | sudo tee server_public.key
sudo chmod 600 server_private.key
```

Display the public key — you'll need it for client configs:

```bash
sudo cat /etc/wireguard/server_public.key
```

**Notes:** Keep `server_private.key` secure — it never leaves the Pi.

---

### Step 4 — Generate client key pairs (one per device)

**Where:** Pi

Generate keys for Mac and iPhone (run once per client):

```bash
# Mac client
wg genkey | sudo tee /etc/wireguard/mac_private.key | sudo wg pubkey | sudo tee /etc/wireguard/mac_public.key

# iPhone client
wg genkey | sudo tee /etc/wireguard/iphone_private.key | sudo wg pubkey | sudo tee /etc/wireguard/iphone_public.key

sudo chmod 600 /etc/wireguard/mac_private.key /etc/wireguard/iphone_private.key
```

Display all public keys:

```bash
echo "Server public:  $(sudo cat /etc/wireguard/server_public.key)"
echo "Mac public:     $(sudo cat /etc/wireguard/mac_public.key)"
echo "iPhone public:  $(sudo cat /etc/wireguard/iphone_public.key)"
```

---

### Step 5 — Create the WireGuard server configuration

**Where:** Pi

Replace `<SERVER_PRIVATE_KEY>`, `<MAC_PUBLIC_KEY>`, and `<IPHONE_PUBLIC_KEY>` with the
actual key values from Step 3 and 4:

```bash
sudo tee /etc/wireguard/wg0.conf > /dev/null << 'EOF'
[Interface]
Address = 10.8.0.1/24
ListenPort = 51820
PrivateKey = <SERVER_PRIVATE_KEY>
# NAT: forward VPN client traffic to the internet via eth0
PostUp   = iptables -A FORWARD -i wg0 -j ACCEPT; iptables -A FORWARD -o wg0 -j ACCEPT; iptables -t nat -A POSTROUTING -o eth0 -j MASQUERADE
PostDown = iptables -D FORWARD -i wg0 -j ACCEPT; iptables -D FORWARD -o wg0 -j ACCEPT; iptables -t nat -D POSTROUTING -o eth0 -j MASQUERADE

# Mac client
[Peer]
PublicKey = <MAC_PUBLIC_KEY>
AllowedIPs = 10.8.0.2/32

# iPhone client
[Peer]
PublicKey = <IPHONE_PUBLIC_KEY>
AllowedIPs = 10.8.0.3/32
EOF
sudo chmod 600 /etc/wireguard/wg0.conf
```

**Notes:** `eth0` is the Pi's LAN interface — verify with `ip link show`. If the interface
is named differently (e.g., `end0`), update the PostUp/PostDown lines.

---

### Step 6 — Enable IP forwarding

**Where:** Pi

```bash
sudo sed -i 's/#net.ipv4.ip_forward=1/net.ipv4.ip_forward=1/' /etc/sysctl.conf
sudo sysctl -p
```

**Expected output:**
```
net.ipv4.ip_forward = 1
```

---

### Step 7 — Open WireGuard port in UFW

**Where:** Pi

```bash
sudo ufw allow 51820/udp comment "WireGuard VPN"
sudo ufw status | grep 51820
```

**Expected output:**
```
51820/udp                  ALLOW IN    Anywhere
```

---

### Step 8 — Enable and start WireGuard

**Where:** Pi

```bash
sudo systemctl enable --now wg-quick@wg0
sudo systemctl status wg-quick@wg0
sudo wg show
```

**Expected output for `wg show`:**
```
interface: wg0
  public key: <SERVER_PUBLIC_KEY>
  private key: (hidden)
  listening port: 51820
```

---

### Step 9 — Configure FritzBox port forwarding

**Where:** Browser (Mac) — FritzBox admin UI at `http://192.168.1.1`

1. Open: Internet → Freigaben → Portfreigaben (Port Sharing).
2. Click **Neue Portfreigabe** (New port sharing).
3. Settings:
   - Protokoll: UDP
   - Von Port / Bis Port: 51820
   - An IPv4-Adresse: 192.168.1.5 (Pi)
   - An Port: 51820
4. Save and activate.

Find your public IP for use in client configs:

```bash
curl -s ifconfig.me
```

**Notes:** If your ISP assigns a dynamic IP, see Step 10 for DDNS setup.

---

### Step 10 — (Optional) Set up DDNS for dynamic public IP

**Where:** Mac / Pi

If your home IP changes periodically, use a free DDNS service (e.g., DuckDNS):

1. Register at https://duckdns.org — create a subdomain (e.g., `myhome.duckdns.org`).
2. Install the DuckDNS update script on the Pi:

```bash
sudo tee /usr/local/bin/duckdns-update.sh > /dev/null << 'SCRIPT'
#!/bin/bash
DOMAIN="myhome"         # your DuckDNS subdomain
TOKEN="your-token-here" # from DuckDNS dashboard
curl -s "https://www.duckdns.org/update?domains=${DOMAIN}&token=${TOKEN}&ip=" \
  >> /var/log/duckdns.log 2>&1
SCRIPT
sudo chmod +x /usr/local/bin/duckdns-update.sh

# Run every 5 minutes via cron
(sudo crontab -l 2>/dev/null; echo "*/5 * * * * /usr/local/bin/duckdns-update.sh") \
  | sudo crontab -
```

Use `myhome.duckdns.org` instead of a bare IP in client configs.

---

### Step 11 — Create client configuration files

**Where:** Pi

**Mac client config** (`/tmp/mac-wg0.conf` — copy to Mac, then delete from Pi):

```bash
sudo tee /tmp/mac-wg0.conf > /dev/null << EOF
[Interface]
PrivateKey = $(sudo cat /etc/wireguard/mac_private.key)
Address = 10.8.0.2/32
DNS = 10.8.0.1

[Peer]
PublicKey = $(sudo cat /etc/wireguard/server_public.key)
Endpoint = <YOUR_PUBLIC_IP_OR_DDNS>:51820
AllowedIPs = 0.0.0.0/0, ::/0
PersistentKeepalive = 25
EOF
```

**iPhone client config** (generate QR code for easy import):

```bash
sudo apt install qrencode -y
sudo tee /tmp/iphone-wg0.conf > /dev/null << EOF
[Interface]
PrivateKey = $(sudo cat /etc/wireguard/iphone_private.key)
Address = 10.8.0.3/32
DNS = 10.8.0.1

[Peer]
PublicKey = $(sudo cat /etc/wireguard/server_public.key)
Endpoint = <YOUR_PUBLIC_IP_OR_DDNS>:51820
AllowedIPs = 0.0.0.0/0, ::/0
PersistentKeepalive = 25
EOF

# Display QR code in terminal (scan with WireGuard iOS app)
sudo qrencode -t ANSIUTF8 < /tmp/iphone-wg0.conf
```

Copy Mac config to Mac and delete from Pi:

```bash
# From Mac:
scp admin@192.168.1.5:/tmp/mac-wg0.conf ~/Desktop/mac-wg0.conf
ssh admin@192.168.1.5 'sudo shred -u /tmp/mac-wg0.conf /tmp/iphone-wg0.conf'
```

---

### Step 12 — Import and test Mac client

**Where:** Mac

Install WireGuard from the App Store, then:

1. Open WireGuard → Import tunnel(s) from file → select `~/Desktop/mac-wg0.conf`.
2. Enable the tunnel.
3. Test: `curl ifconfig.me` — should return the Pi's public IP (not your Mac's direct IP).
4. Test DNS: `nslookup doubleclick.net` — should return `0.0.0.0` (Pi-hole blocking).

Delete the config file from the Desktop after import:
```bash
rm ~/Desktop/mac-wg0.conf
```

## Verification Checklist

- [ ] `sudo wg show` on Pi shows interface `wg0` listening on port 51820
- [ ] `systemctl is-active wg-quick@wg0` → `active`
- [ ] FritzBox port forwarding rule for UDP/51820 → 192.168.1.5 is active
- [ ] Mac WireGuard client connects and `curl ifconfig.me` returns home public IP
- [ ] DNS test via VPN: `nslookup doubleclick.net` → `0.0.0.0` (Pi-hole blocking)
- [ ] iPhone WireGuard client connects (scan QR or transfer config)
- [ ] `systemctl is-active pihole-FTL unbound ssh ufw fail2ban` → all `active`

## Rollback

```bash
# On Pi:
sudo systemctl disable --now wg-quick@wg0
sudo ufw delete allow 51820/udp
sudo rm /etc/wireguard/wg0.conf /etc/wireguard/*.key
# Disable IP forwarding:
sudo sed -i 's/^net.ipv4.ip_forward=1/#net.ipv4.ip_forward=1/' /etc/sysctl.conf
sudo sysctl -p
```

Remove FritzBox port forwarding rule via the admin UI.

## Ansible Integration

**Should this become a role/task?** Yes — create `roles/wireguard/tasks/main.yml`.
Tasks: package install, key generation (idempotent — generate only if keys don't exist),
`wg0.conf` template, `sysctl` `ip_forward`, UFW rule, systemd service enable. Store
client public keys and server public key in `group_vars/pi/vars.yml`. Private keys
stay on the Pi only — never in the repo.

## Files Modified

| File | Location | Change |
|------|----------|--------|
| `/etc/wireguard/wg0.conf` | Pi | created (server config, mode 600) |
| `/etc/wireguard/*.key` | Pi | created (key pairs, private keys mode 600) |
| `/etc/sysctl.conf` | Pi | IP forwarding enabled |
| UFW rules | Pi | UDP/51820 opened |
| FritzBox | Router | port forwarding rule added |
