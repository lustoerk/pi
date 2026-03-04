# Regex and Wildcard Filters

> **Phase:** 5 | **Task:** 02 | **ID:** P5-02 | **Effort:** low | **Risk:** low

## Goal

Add regex-based deny rules to Pi-hole to block entire ad/tracker domain families that slip
through list-based blocking.

## Prerequisites

- [ ] P5-00 — Blocklist expansion should be done first so you know what slips through.

## Context

List-based blocking catches known domains but misses new subdomains and rotated domains
within known tracking families. Pi-hole supports regex patterns (applied to domain queries)
that can block an entire namespace. For example, `(^|\.)doubleclick\.net$` blocks all
subdomains of doubleclick.net. Pi-hole stores regex deny rules in its database; they are
managed via the web UI or the `pihole` CLI. This task adds a small, curated set of
high-confidence regex rules that cover ad/tracker domains not fully addressed by lists.

## Steps

### Step 1 — Review what is already blocked by the current lists

**Where:** Pi-hole web UI

Go to `https://pi.hole/admin` → **Query Log** and look at the last 24-48 hours. Identify
any domains that pass through unblocked (status "OK") that look like trackers or ads. Note
the root domain pattern.

Common examples of domains that slip through:
- `analytics-*.company.com` (rotated analytics subdomains)
- `ad-*.cdn-provider.net`
- Telemetry domains with dynamic subdomains

---

### Step 2 — Add regex deny rules via Pi-hole web UI

**Where:** Browser

Go to `https://pi.hole/admin` → **Domains** → **Add domain**.

Select the **Regex filter** tab (not "Domain" or "Wildcard").

Add the following rules one by one (paste into the Domain field, select "Regex deny", add comment, click Add):

| Regex | Comment |
|-------|---------|
| `(^|\.)doubleclick\.net$` | Google Doubleclick (ads) |
| `(^|\.)googleadservices\.com$` | Google Ad Services |
| `(^|\.)googlesyndication\.com$` | Google AdSense |
| `(^|\.)facebook\.com$.*ads` | Facebook ad endpoints — **CAUTION: may break FB** |
| `(^|\.)scorecardresearch\.com$` | Scorecard Research (analytics) |
| `(^|\.)outbrain\.com$` | Outbrain (content ads) |
| `(^|\.)taboola\.com$` | Taboola (content ads) |

**IMPORTANT:** Do NOT add the Facebook rule if anyone in the household uses Facebook.
Review each rule and only add those that match your household's browsing habits. Start with
just the first three (doubleclick, googleadservices, googlesyndication) and monitor for
two days before adding more.

---

### Step 3 — Add regex rules via CLI (alternative to web UI)

If you prefer command-line:

**Where:** Pi

```bash
# Block doubleclick.net and all subdomains
pihole --regex '(^|\.)doubleclick\.net$'

# Block googleadservices.com
pihole --regex '(^|\.)googleadservices\.com$'

# Block googlesyndication.com
pihole --regex '(^|\.)googlesyndication\.com$'
```

**Expected output for each:**
```
  [i] Adding (^|\.)doubleclick\.net$ to the regex blocklist...
  [✓] Flushing DNS cache
```

---

### Step 4 — Verify regex rules are active

**Where:** Pi-hole web UI

Go to **Domains** → filter by "Regex deny". The added rules should appear in the list with
a green "Enabled" indicator.

**Where:** Pi (CLI test)

```bash
nslookup stats.doubleclick.net 192.168.1.5
```

**Expected output:** Returns `0.0.0.0` (blocked by regex rule).

```bash
nslookup google.com 192.168.1.5
```

**Expected output:** Returns a real IP (not blocked).

---

### Step 5 — Export regex rules for version control

**Where:** Pi

Pi-hole v6 stores regex rules in its SQLite database (`gravity.db`). Export the current
regex deny list:

```bash
pihole --regex list 2>/dev/null || \
  sqlite3 /etc/pihole/gravity.db \
  "SELECT domain FROM domainlist WHERE type=3 ORDER BY domain;" 2>/dev/null
```

**Expected output:** List of your regex patterns, one per line.

Save this list to the repo:

**Where:** Mac

```bash
ssh admin@192.168.1.5 "sqlite3 /etc/pihole/gravity.db \
  'SELECT domain FROM domainlist WHERE type=3 ORDER BY domain;'" \
  > ~/Git/pi/ansible/roles/pihole/files/regex_deny.list
```

---

### Step 6 — Monitor for false positives (2-week period)

**Where:** Pi-hole web UI

Check the Query Log daily for legitimate services that get caught by regex rules. If something
is broken, whitelist the specific domain:

**Domains** → **Add domain** → type the domain → **Whitelist** → **Add**.

---

### Step 7 — (Optional) Add regex deploy to Ansible pihole role

**Where:** Mac

If you want Ansible to manage regex rules, add a task that applies them via the Pi-hole CLI:

```yaml
- name: Apply regex deny rules from file
  ansible.builtin.shell: |
    while IFS= read -r regex; do
      [[ -z "$regex" || "$regex" == \#* ]] && continue
      pihole --regex "$regex" 2>/dev/null || true
    done < /etc/pihole/regex_deny.list
  changed_when: false
  # Note: pihole CLI is idempotent for existing rules
```

And add a copy task before it:

```yaml
- name: Deploy regex deny list
  ansible.builtin.copy:
    src: regex_deny.list
    dest: /etc/pihole/regex_deny.list
    owner: pihole
    group: pihole
    mode: "0644"
```

## Verification Checklist

- [ ] Pi-hole web UI → Domains → Regex deny shows the added rules
- [ ] `nslookup stats.doubleclick.net 192.168.1.5` → `0.0.0.0`
- [ ] `nslookup google.com 192.168.1.5` → real IP (not blocked)
- [ ] `~/Git/pi/ansible/roles/pihole/files/regex_deny.list` exists in repo

## Rollback

Remove a regex rule via web UI: **Domains** → Regex deny → red trash icon next to the rule.

Or via CLI:
```bash
# Pi-hole v6: use the web UI or remove via SQLite
sqlite3 /etc/pihole/gravity.db \
  "DELETE FROM domainlist WHERE type=3 AND domain='(^|\\.)doubleclick\\.net\$';"
pihole restartdns
```

## Ansible Integration

**Should this become a role/task?** Yes — optional tasks added to `roles/pihole` in Step 7.

## Files Modified

| File | Location | Change |
|------|----------|--------|
| Pi-hole database | Pi | regex deny rules added |
| `ansible/roles/pihole/files/regex_deny.list` | repo | created |
