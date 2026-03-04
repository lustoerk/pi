# Selective Per-Device VPN Routing (NordLynx)

> **Phase:** 8 | **Task:** 01 | **ID:** P8-01 | **Effort:** high | **Risk:** medium

## Goal

Route only specific LAN client devices (e.g., Mac, phone) through a NordVPN NordLynx
(WireGuard) tunnel on the Pi, while all other household devices go direct to the internet.

## Prerequisites

- [ ] P8-00 — WireGuard server installed and IP forwarding enabled.
- [ ] NordVPN account with NordLynx support.

## Context

This task adds a second WireGuard interface (`wg1`) on the Pi that connects to a NordVPN
NordLynx server. Selected LAN clients have their traffic steered through `wg1` using Linux
policy routing (`ip rule` + `ip route` in a separate routing table). Other LAN devices
route normally. The technique: create a dedicated routing table (e.g., table 100) with a
default route via `wg1`; add `ip rule` entries matching selected source IPs to use table 100.
iptables MASQUERADE handles NAT for the VPN-routed clients.

**Key constraint:** NordLynx requires a NordVPN private key obtained from the NordVPN API.
Step 2 retrieves it. The Pi's NordLynx interface does not use the NordVPN app — it uses
a raw WireGuard config with Nord's server public key and endpoint.

**Do not break the P8-00 WireGuard setup** (`wg0`). This task creates a separate `wg1`.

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

### Step 2 — Retrieve your NordLynx private key from NordVPN API

**Where:** Mac

You need a NordVPN access token (from NordVPN account dashboard):

1. Log in at https://my.nordaccount.com → Services → NordVPN → **Set up NordVPN manually**.
2. Generate an access token.

Fetch your NordLynx private key using the token:

```bash
curl -s -u token:<YOUR_ACCESS_TOKEN> \
  https://api.nordvpn.com/v1/users/services/credentials \
  | python3 -m json.tool | grep nordlynx_private_key
```

**Expected output:**
```json
"nordlynx_private_key": "XXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX="
```

Save this key securely — you'll paste it into the Pi config in Step 4.

---

### Step 3 — Choose a NordVPN NordLynx server endpoint

**Where:** Mac

Get a server recommendation (e.g., nearest recommended server):

```bash
curl -s "https://api.nordvpn.com/v1/servers/recommendations?filters\[servers_technologies\]\[identifier\]=wireguard_udp&limit=1" \
  | python3 -c "
import sys, json
s = json.load(sys.stdin)[0]
tech = [t for t in s['technologies'] if t['identifier']=='wireguard_udp'][0]
pubkey = next(m['value'] for m in tech['metadata'] if m['name']=='public_key')
ip = s['station']
print(f'Endpoint: {ip}:51820')
print(f'PublicKey: {pubkey}')
print(f'Server: {s[\"name\"]}')
"
```

Note the `Endpoint` IP and `PublicKey`.

---

### Step 4 — Create the NordLynx WireGuard interface config

**Where:** Pi

Replace `<NORDLYNX_PRIVATE_KEY>`, `<SERVER_ENDPOINT_IP>`, and `<SERVER_PUBLIC_KEY>`:

```bash
sudo tee /etc/wireguard/wg1.conf > /dev/null << 'EOF'
[Interface]
# NordLynx VPN client interface
Address = 10.5.0.2/32
PrivateKey = <NORDLYNX_PRIVATE_KEY>
# Do NOT set DNS here — we keep Pi-hole for all DNS
# PostUp/PostDown manage policy routing for selected LAN clients
PostUp   = ip route add default dev wg1 table 100; \
           ip rule add from 192.168.1.50/32 lookup 100 priority 100; \
           ip rule add from 192.168.1.51/32 lookup 100 priority 100; \
           iptables -t nat -A POSTROUTING -o wg1 -j MASQUERADE
PostDown = ip route del default dev wg1 table 100 2>/dev/null || true; \
           ip rule del from 192.168.1.50/32 lookup 100 2>/dev/null || true; \
           ip rule del from 192.168.1.51/32 lookup 100 2>/dev/null || true; \
           iptables -t nat -D POSTROUTING -o wg1 -j MASQUERADE 2>/dev/null || true

[Peer]
PublicKey = <SERVER_PUBLIC_KEY>
Endpoint = <SERVER_ENDPOINT_IP>:51820
AllowedIPs = 0.0.0.0/0
PersistentKeepalive = 25
EOF
sudo chmod 600 /etc/wireguard/wg1.conf
```

**Notes:**
- `192.168.1.50` and `192.168.1.51` are the LAN IPs of the devices you want routed through
  NordVPN. Assign static DHCP leases to these devices in FritzBox, or hard-code their IPs.
  Replace with your actual device IPs.
- `table 100` is a custom routing table used only for VPN-routed clients.
- DNS remains Pi-hole (`192.168.1.5`) for all devices — NordVPN's DNS servers are not used.

---

### Step 5 — Create routing table 100 entry

**Where:** Pi

```bash
echo "100 nordvpn" | sudo tee -a /etc/iproute2/rt_tables
```

Verify:

```bash
grep nordvpn /etc/iproute2/rt_tables
```

**Expected output:**
```
100	nordvpn
```

---

### Step 6 — Enable and start wg1

**Where:** Pi

```bash
sudo systemctl enable --now wg-quick@wg1
sudo systemctl status wg-quick@wg1
sudo wg show wg1
```

**Expected output for `wg show wg1`:**
```
interface: wg1
  public key: ...
  listening port: ...

peer: <SERVER_PUBLIC_KEY>
  endpoint: <SERVER_ENDPOINT_IP>:51820
  allowed ips: 0.0.0.0/0
  ...
```

---

### Step 7 — Verify routing table 100 is set up

**Where:** Pi

```bash
ip rule show | grep "lookup 100"
ip route show table 100
```

**Expected output for `ip rule`:**
```
100:	from 192.168.1.50 lookup nordvpn
100:	from 192.168.1.51 lookup nordvpn
```

**Expected output for `ip route`:**
```
default dev wg1 scope link
```

---

### Step 8 — Test from a VPN-routed device

**Where:** Mac (if 192.168.1.50 is the Mac)

```bash
curl -s ifconfig.me
```

**Expected output:** An IP address in the NordVPN server's region (not your home public IP).

Test that DNS still uses Pi-hole:

```bash
nslookup doubleclick.net
```

**Expected output:** `0.0.0.0` (blocked by Pi-hole).

---

### Step 9 — Test a non-VPN device

**Where:** Another LAN device (not in the `ip rule` list)

```bash
curl -s ifconfig.me
```

**Expected output:** Your home public IP (not NordVPN's IP).

---

### Step 10 — Verify wg0 (P8-00 home VPN) is unaffected

**Where:** Pi

```bash
sudo wg show wg0
systemctl is-active wg-quick@wg0 wg-quick@wg1
```

**Expected output:** Both `active`.

## Verification Checklist

- [ ] `systemctl is-active wg-quick@wg1` → `active`
- [ ] `sudo wg show wg1` shows peer connected (latest handshake within last minute)
- [ ] `ip rule show` contains rules for selected source IPs using table 100
- [ ] `ip route show table 100` shows default via `wg1`
- [ ] VPN-routed device: `curl ifconfig.me` returns NordVPN exit IP
- [ ] VPN-routed device: `nslookup doubleclick.net` → `0.0.0.0` (Pi-hole still active)
- [ ] Non-VPN device: `curl ifconfig.me` returns home public IP
- [ ] `systemctl is-active wg-quick@wg0` → `active` (P8-00 unaffected)
- [ ] `systemctl is-active pihole-FTL unbound ssh ufw fail2ban` → all `active`

## Rollback

```bash
# On Pi:
sudo systemctl disable --now wg-quick@wg1
sudo rm /etc/wireguard/wg1.conf
sudo sed -i '/nordvpn/d' /etc/iproute2/rt_tables
sudo systemctl daemon-reload
```

wg0 (home VPN) and all other services are unaffected.

## Ansible Integration

**Should this become a role/task?** Yes — extend `roles/wireguard/tasks/main.yml` with
a `wg1.conf` template task. The NordLynx private key must be stored in Ansible Vault.
Parameterize: `vpn_clients` (list of source IPs for routing table), `nordvpn_endpoint`,
`nordvpn_pubkey`. The routing table entry (`/etc/iproute2/rt_tables`) is managed with
`lineinfile`.

## Files Modified

| File | Location | Change |
|------|----------|--------|
| `/etc/wireguard/wg1.conf` | Pi | created (NordLynx config, mode 600) |
| `/etc/iproute2/rt_tables` | Pi | table 100 entry added |
