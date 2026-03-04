# Blocklist Expansion (OISD + HaGeZi)

> **Phase:** 5 | **Task:** 00 | **ID:** P5-00 | **Effort:** low | **Risk:** low

## Goal

Add the OISD "big" list and HaGeZi "multi pro" list to Pi-hole's gravity sources to
increase ad and tracker blocking coverage.

## Prerequisites

- [ ] P2-03 — Full Ansible playbook must be verified and committed.

## Context

Pi-hole blocks domains by downloading "adlists" (URL-based blocklists) and compiling them
into a local database (`gravity.db`) via `pihole -g`. The two lists added here are among
the best-maintained, deduplicated, and false-positive-minimised lists available: OISD "big"
covers ads, trackers, phishing, and malware; HaGeZi "multi pro" covers ads, tracking,
telemetry, and threat intelligence. Both are updated daily. After adding lists, a gravity
update re-downloads and compiles them. Review the Pi-hole query log for false positives
over the following two weeks.

## Steps

### Step 1 — Open the Pi-hole web UI

**Where:** Browser (Mac)

Navigate to `https://pi.hole/admin` (or `https://192.168.1.5/admin`) and log in.

---

### Step 2 — Add OISD big list

**Where:** Pi-hole web UI

1. Go to **Adlists** (left sidebar → Lists → Adlists).
2. Click **Add adlist**.
3. Paste the URL: `https://big.oisd.nl/`
4. In the Comment field: `OISD big (ads, trackers, phishing, malware)`
5. Click **Add**.

---

### Step 3 — Add HaGeZi multi pro list

**Where:** Pi-hole web UI

1. Still on the Adlists page, click **Add adlist**.
2. Paste the URL: `https://raw.githubusercontent.com/hagezi/dns-blocklists/main/adblock/pro.plus.txt`
3. In the Comment field: `HaGeZi multi pro+ (ads, tracking, telemetry, threat intel)`
4. Click **Add**.

**Notes:** HaGeZi publishes multiple variants. `pro.plus.txt` is a good balance of coverage
and false positives. If you want more aggressive blocking, use `ultimate.txt` instead —
but expect more false positives to whitelist.

---

### Step 4 — Update gravity to compile the new lists

**Where:** Pi

```bash
pihole -g
```

**Expected output:**
```
  [i] Pi-hole blocking is enabled
  [i] Neutrino emissions detected...
  [✓] Pulling blocklist source list into range
  [✓] Preparing new gravity database
  [i] Target: https://big.oisd.nl/
  [✓] Status: Retrieval successful
  [i] Target: https://raw.githubusercontent.com/hagezi/dns-blocklists/main/adblock/pro.plus.txt
  [✓] Status: Retrieval successful
  ...
  [✓] The new gravity database has been swapped in
  [i] Number of gravity domains: XXX,XXX (was YYY,YYY)
```

The domain count should increase significantly (OISD big adds ~250,000 domains; HaGeZi
pro+ adds ~400,000+ domains).

---

### Step 5 — Verify blocking still works

**Where:** Pi

```bash
nslookup doubleclick.net 192.168.1.5
```

**Expected output:** Returns `0.0.0.0` (blocked).

```bash
nslookup google.com 192.168.1.5
```

**Expected output:** Returns a real IP address (not blocked).

---

### Step 6 — Monitor for false positives over the next 2 weeks

**Where:** Pi-hole web UI

After enabling the new lists, check the **Query Log** and **Top Blocked Domains** in the
Pi-hole dashboard daily for 1-2 weeks. If a legitimate service gets blocked:

1. Find the blocked domain in the query log.
2. Go to **Domains** → **Add domain** → type the domain → select **Whitelist** → **Add to whitelist**.

Common false positives to watch for: CDN endpoints, update servers, smart home device APIs.

---

### Step 7 — Commit the updated adlists to git via backup

**Where:** Mac

The adlists are stored in Pi-hole's database. Back up the config:

```bash
bash ~/Git/pi/scripts/backup.sh
```

**Notes:** The adlist URLs are stored in `/etc/pihole/adlists.list` or the Pi-hole database.
The backup syncs `/etc/pihole/` which includes the adlists configuration.

## Verification Checklist

- [ ] Pi-hole web UI Adlists page shows both new URLs with status "Enabled"
- [ ] `pihole -g` completes with no errors and domain count increased
- [ ] `nslookup doubleclick.net 192.168.1.5` → `0.0.0.0`
- [ ] `nslookup google.com 192.168.1.5` → resolves to a real IP
- [ ] `pihole status` → blocking enabled

## Rollback

If a list causes excessive false positives, disable it:

**Where:** Pi-hole web UI → Adlists → click the toggle next to the list to disable it, then run `pihole -g` to recompile.

Or remove it entirely: click the red trash icon next to the list, then run `pihole -g`.

## Ansible Integration

**Should this become a role/task?** Yes — add to the Pi-hole role. Pi-hole v6 manages
adlists via its TOML config or the `pihole` CLI. The cleanest Ansible approach is a task
that calls `pihole -a adlist add <url>` only if the URL is not already present, or manages
the adlists via the Pi-hole API. A simpler approach: include a `adlists.txt` file and use
a shell task to add missing lists:

```yaml
- name: Ensure OISD big adlist is registered
  ansible.builtin.command:
    cmd: pihole -a adlist add https://big.oisd.nl/
  changed_when: false
  # Note: pihole CLI will report if already exists; this is safe to run repeatedly
```

## Files Modified

| File | Location | Change |
|------|----------|--------|
| Pi-hole adlists database | Pi | two new adlist URLs added |
