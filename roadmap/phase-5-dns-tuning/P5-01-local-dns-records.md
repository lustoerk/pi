# Local DNS Records for LAN Devices

> **Phase:** 5 | **Task:** 01 | **ID:** P5-01 | **Effort:** low | **Risk:** low

## Goal

Add static A/AAAA DNS records for LAN devices (NAS, printer, TV, smart home hub, etc.)
in Pi-hole so they're reachable by hostname from any device on the network.

## Prerequisites

- [ ] P2-03 — Full Ansible playbook must be verified and committed.

## Context

Pi-hole can serve custom DNS records (local DNS) for LAN devices. These records are defined
in `/etc/pihole/custom.list` (A/AAAA records) and `/etc/pihole/custom_cname.list` (CNAME
records). Adding records here means any device using Pi-hole as its DNS server (i.e., the
whole LAN) can resolve `nas.hole` → NAS IP, `printer.hole` → printer IP, etc. The local
domain is `hole` (set in `pihole.toml`). FritzBox at `192.168.1.1` already handles DHCP and
has its own hostnames — Pi-hole records supplement these with stable, custom names.

## Steps

### Step 1 — Identify the LAN devices you want to name

**Where:** Mac / FritzBox web UI

Log into the FritzBox at `http://192.168.1.1` and go to **Home Network → Network → Network
Connections** to see all connected devices with their current IP addresses.

List the devices you want to give stable DNS names. Set static IP leases in FritzBox for
each device so the IP doesn't change. Example:

| Hostname | IP | Device |
|----------|-----|--------|
| `nas.hole` | 192.168.1.10 | Synology/QNAP NAS |
| `printer.hole` | 192.168.1.20 | Network printer |
| `tv.hole` | 192.168.1.30 | Smart TV |

**Notes:** You only need to add records for devices you actually want to reach by name.
Skip this step for transient devices (phones, laptops) unless you want stable hostnames.

---

### Step 2 — Add custom DNS records via Pi-hole web UI

**Where:** Browser

Navigate to `https://pi.hole/admin` → **Local DNS → DNS Records**.

For each device from Step 1:
1. Enter the **Domain** (e.g. `nas.hole`)
2. Enter the **IP Address** (e.g. `192.168.1.10`)
3. Click **Add**

Repeat for each device.

**Notes:** The `.hole` suffix matches the Pi's local domain. You can use any suffix that
won't conflict with real TLDs — `.hole`, `.lan`, `.home` are common choices.

---

### Step 3 — Verify DNS resolution for each added record

**Where:** Mac

For each record added, run:

```bash
nslookup nas.hole 192.168.1.5
```

**Expected output:**
```
Server:         192.168.1.5
Address:        192.168.1.5#53

Name:   nas.hole
Address: 192.168.1.10
```

---

### Step 4 — (Optional) Add CNAME records for service aliases

**Where:** Pi-hole web UI

If a device runs multiple services on different ports, you may want shorter aliases. Go to
**Local DNS → CNAME Records** and add:

| Domain | Target |
|--------|--------|
| `files.hole` | `nas.hole` |
| `media.hole` | `nas.hole` |

These allow `files.hole` to resolve to the same IP as `nas.hole` without duplicating A records.

---

### Step 5 — Export the records for git via backup

**Where:** Mac

The custom DNS records are stored in `/etc/pihole/custom.list` on the Pi. Capture it:

```bash
scp admin@192.168.1.5:/etc/pihole/custom.list ~/Git/pi/ansible/roles/pihole/files/custom.list
```

**Notes:** This adds the file to the Ansible Pi-hole role so it can be deployed reproducibly.
You'll also need to add a task to `roles/pihole/tasks/main.yml` to copy this file.

---

### Step 6 — Add custom.list deployment to the Ansible pihole role

**Where:** Mac

Add to `~/Git/pi/ansible/roles/pihole/tasks/main.yml`:

```yaml
- name: Deploy custom local DNS records
  ansible.builtin.copy:
    src: custom.list
    dest: /etc/pihole/custom.list
    owner: pihole
    group: pihole
    mode: "0644"
  notify: Restart pihole-FTL
```

**Notes:** After adding new LAN devices in the future, update `custom.list` in the repo and
re-run `ansible-playbook site.yml --tags pihole` to deploy.

## Verification Checklist

- [ ] Pi-hole web UI → Local DNS → DNS Records shows all added records
- [ ] `nslookup <hostname>.hole 192.168.1.5` resolves to the correct IP for each record
- [ ] `~/Git/pi/ansible/roles/pihole/files/custom.list` exists in repo
- [ ] Ansible pihole role updated with custom.list copy task

## Rollback

Remove records via Pi-hole web UI → Local DNS → DNS Records → click the red trash icon.
Or restore the previous `custom.list` from backup:

```bash
scp ~/backups/pi/pihole/custom.list admin@192.168.1.5:/etc/pihole/custom.list
ssh admin@192.168.1.5 'sudo systemctl restart pihole-FTL'
```

## Ansible Integration

**Should this become a role/task?** Yes — added to `roles/pihole/tasks/main.yml` in Step 6.
The `custom.list` file is stored as a static file in `roles/pihole/files/`.

## Files Modified

| File | Location | Change |
|------|----------|--------|
| `/etc/pihole/custom.list` | Pi | LAN device records added |
| `ansible/roles/pihole/files/custom.list` | repo | created (copy from Pi) |
| `ansible/roles/pihole/tasks/main.yml` | repo | custom.list deploy task added |
