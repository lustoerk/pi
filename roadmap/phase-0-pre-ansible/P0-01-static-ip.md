# Static IP Configuration

> **Phase:** 0 | **Task:** 01 | **ID:** P0-01 | **Effort:** low | **Risk:** low

## Goal

Assign the Pi a permanent static IP address (`192.168.1.5/24`) so it is always reachable at a
predictable address from the Mac and the local network.

## Prerequisites

- [ ] P0-00 — Pi is flashed, booted, and reachable via SSH at its DHCP IP.

## Context

Raspberry Pi OS Lite uses `dhcpcd` for network configuration. Editing `/etc/dhcpcd.conf` to
add a static IP block for `eth0` overrides DHCP on that interface. After rebooting, the Pi
drops its DHCP lease and comes up at `192.168.1.5`. The DNS field in the static block is set
to `127.0.0.1` because Pi-hole (installed in P2-01) will handle DNS; until then, the Pi can
temporarily use `192.168.1.1` (router) for DNS — the task shows both approaches.

## Steps

### Step 1 — SSH to the Pi using the DHCP IP

**Where:** Mac

Replace `<dhcp-ip>` with the address found in P0-00 Step 6.

```bash
ssh admin@<dhcp-ip>
```

**Expected output:**
```
Linux pi 6.x.x aarch64 GNU/Linux
...
admin@pi:~$
```

---

### Step 2 — Back up dhcpcd.conf

**Where:** Pi

```bash
sudo cp /etc/dhcpcd.conf /etc/dhcpcd.conf.bak
```

**Expected output:** (no output — silent success)

---

### Step 3 — Add static IP block to dhcpcd.conf

**Where:** Pi

```bash
sudo tee -a /etc/dhcpcd.conf <<'EOF'

# Static IP
interface eth0
static ip_address=192.168.1.5/24
static routers=192.168.1.1
static domain_name_servers=127.0.0.1
EOF
```

**Expected output:**
```

# Static IP
interface eth0
static ip_address=192.168.1.5/24
static routers=192.168.1.1
static domain_name_servers=127.0.0.1
```

**Notes:** `tee -a` appends to the file. The `domain_name_servers` is set to `127.0.0.1`
even though Pi-hole is not yet installed. Until Pi-hole is running, DNS queries from the Pi
itself will fail. If you need DNS on the Pi before P2-01 (e.g. to run `apt update`), you can
temporarily change this to `192.168.1.1` and revert it later — or just proceed sequentially
through P0-02–B5 without rebooting between tasks (using the DHCP IP session).

---

### Step 4 — Verify the block was appended

**Where:** Pi

```bash
tail -8 /etc/dhcpcd.conf
```

**Expected output:**
```

# Static IP
interface eth0
static ip_address=192.168.1.5/24
static routers=192.168.1.1
static domain_name_servers=127.0.0.1
```

---

### Step 5 — Reboot the Pi

**Where:** Pi

```bash
sudo reboot
```

**Expected output:** SSH connection closes immediately.

---

### Step 6 — Clear stale known_hosts entries

**Where:** Mac

```bash
ssh-keygen -R <dhcp-ip>
ssh-keygen -R 192.168.1.5
```

**Expected output:**
```
# Host <dhcp-ip> found: line X
/Users/lucas/.ssh/known_hosts updated.
...
```

**Notes:** If `192.168.1.5` was not in known_hosts, the second command prints
"Host 192.168.1.5 not found in /Users/lucas/.ssh/known_hosts" — that is fine.

---

### Step 7 — Verify connectivity at the static IP

**Where:** Mac

Wait ~30 seconds for the Pi to finish booting, then:

```bash
ssh admin@192.168.1.5 'ip addr show eth0 | grep inet'
```

**Expected output:**
```
    inet 192.168.1.5/24 brd 192.168.1.255 scope global eth0
```

---

## Verification Checklist

- [ ] `ssh admin@192.168.1.5 'echo "Static IP OK"'` → `Static IP OK`
- [ ] `ssh admin@192.168.1.5 'ip route show default'` → `default via 192.168.1.1 dev eth0`
- [ ] DHCP IP no longer responds: `ssh admin@<dhcp-ip> 'echo test'` → connection refused or timeout
- [ ] Pi is reachable from another LAN device at `192.168.1.5`

## Rollback

**Where:** Pi

```bash
sudo cp /etc/dhcpcd.conf.bak /etc/dhcpcd.conf
sudo reboot
```

The Pi will revert to DHCP and obtain a new IP from the router. Check the router's DHCP table
to find the new address.

## Ansible Integration

**Should this become a role/task?** Yes — already covered in the `security` role (P3-02)
via the `dhcpcd.conf` template. The static block above is exactly what the Ansible role deploys.

## Files Modified

| File | Location | Change |
|------|----------|--------|
| `/etc/dhcpcd.conf` | Pi | Static IP block appended for `eth0` |
| `/etc/dhcpcd.conf.bak` | Pi | Backup of original file created |
