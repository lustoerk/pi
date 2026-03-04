# mkcert TLS Certificate

> **Phase:** 2 | **Task:** 02 | **ID:** P2-02 | **Effort:** low | **Risk:** low

## Goal

Generate a locally-trusted TLS certificate for Pi-hole's web interface using mkcert, install
it on the Pi, and install the mkcert CA certificate so browsers on the Mac trust the cert.

## Prerequisites

- [ ] P2-01 — Pi-hole is installed and running.

## Context

Pi-hole v6's built-in web server can serve HTTPS if a PEM-format certificate is placed at
the path configured in `pihole.toml`. `mkcert` is a tool that generates certificates trusted
by your local machine's trust store — it creates a local CA on first use and signs certs with
it. The certificate covers three SANs: `pi.hole` (Pi-hole's web domain), `pi.local` (mDNS),
and `192.168.1.5` (direct IP access). The combined PEM file (cert + key) is required by
Pi-hole. The mkcert CA cert is installed on the Pi so tools like `curl` on the Pi also trust
the cert. `mkcert` v1.4.4 is already installed on the Mac at `/usr/local/bin/mkcert`.

**Not Ansible-managed.** mkcert uses a locally-generated CA stored on the Mac at
`$(mkcert -CAROOT)`. The CA private key never leaves the Mac and cannot be stored in the
Ansible repo. On a **fresh device rebuild**, run this task manually after
`ansible-playbook site.yml` completes — it is the only step that cannot be replayed
automatically. The cert path in `pihole.toml` (`/etc/pihole/tls.pem`) is managed by the
pihole Ansible role, so the role will configure the path but the cert file itself must be
copied to the Pi by this task.

## Steps

### Step 1 — Initialise the mkcert local CA (if not already done)

**Where:** Mac

```bash
mkcert -install
```

**Expected output:**
```
The local CA is already installed in the system trust store! 👍
The local CA is already installed in the Firefox and/or Chrome/Chromium trust store! 👍
```

Or, on first run:
```
Created a new local CA 💥
The local CA is now installed in the system trust store! ⚡️
```

**Notes:** If already installed (as is the case for this Pi), this is a no-op.
Run `mkcert -CAROOT` to find the CA directory if needed.

---

### Step 2 — Generate the TLS certificate

**Where:** Mac

```bash
cd /tmp && mkcert -cert-file tls.crt -key-file tls.key pi.hole pi.local 192.168.1.5
```

**Expected output:**
```
Created a new certificate valid for the following names 📜
 - "pi.hole"
 - "pi.local"
 - "192.168.1.5"

Reminder: X.509 wildcards only go one level deep, so this won't match a.b.pi.hole ℹ️

The certificate is at "tls.crt" and the key at "tls.key" ✅

It will expire on X June 2028 🗓
```

---

### Step 3 — Combine certificate and key into a single PEM file

**Where:** Mac

```bash
cat /tmp/tls.crt /tmp/tls.key > /tmp/tls.pem
```

**Expected output:** (no output — silent success)

Verify the PEM contains both parts:

```bash
grep -c "BEGIN" /tmp/tls.pem
```

**Expected output:**
```
2
```

---

### Step 4 — Copy the PEM file to the Pi

**Where:** Mac

```bash
scp /tmp/tls.pem admin@192.168.1.5:/tmp/tls.pem
```

**Expected output:**
```
tls.pem                         100%  X KB  X.X MB/s   00:00
```

---

### Step 5 — Install the certificate on the Pi

**Where:** Pi

```bash
sudo mv /tmp/tls.pem /etc/pihole/tls.pem
sudo chown pihole:pihole /etc/pihole/tls.pem
sudo chmod 600 /etc/pihole/tls.pem
```

**Expected output:** (no output — silent success)

Verify:

```bash
ls -la /etc/pihole/tls.pem
```

**Expected output:**
```
-rw------- 1 pihole pihole XXXX ... /etc/pihole/tls.pem
```

---

### Step 6 — Configure Pi-hole to use the certificate

**Where:** Pi

```bash
sudo pihole setconfig webserver.tls.cert "/etc/pihole/tls.pem"
sudo pihole setconfig webserver.tls.validity 0
```

**Expected output:** (no output — silent success)

**Notes:** `validity = 0` disables Pi-hole's built-in certificate renewal mechanism, since
mkcert certificates have their own multi-year validity and are renewed manually.

---

### Step 7 — Restart pihole-FTL

**Where:** Pi

```bash
sudo systemctl restart pihole-FTL
sleep 3
sudo systemctl status pihole-FTL --no-pager
```

**Expected output:**
```
● pihole-FTL.service ...
     Active: active (running) since ...
```

---

### Step 8 — Copy the mkcert CA certificate to the Pi

**Where:** Mac

Find the CA root directory:

```bash
mkcert -CAROOT
```

**Expected output:**
```
/Users/lucas/Library/Application Support/mkcert
```

Copy the CA certificate to the Pi:

```bash
scp "$(mkcert -CAROOT)/rootCA.pem" admin@192.168.1.5:/tmp/mkcert-local-ca.crt
```

**Expected output:**
```
rootCA.pem                      100%  X KB  X.X MB/s   00:00
```

---

### Step 9 — Install the CA certificate on the Pi

**Where:** Pi

```bash
sudo mv /tmp/mkcert-local-ca.crt /usr/local/share/ca-certificates/mkcert-local-ca.crt
sudo update-ca-certificates
```

**Expected output:**
```
Updating certificates in /etc/ssl/certs...
1 added, 0 removed; done.
Running hooks in /etc/ca-certificates/update.d...
done.
```

---

### Step 10 — Verify HTTPS works from the Mac

**Where:** Mac

```bash
curl -s https://pi.hole/admin | head -5
```

**Expected output:**
```
<!doctype html>
<html lang="en">
...
```

**Notes:** If you get a certificate error, ensure `/etc/hosts` on the Mac (or your local DNS)
resolves `pi.hole` to `192.168.1.5`. With Pi-hole running and your Mac using `192.168.1.5`
as its DNS server (set in router DHCP), `pi.hole` should resolve automatically.

Also verify from the Pi:

```bash
ssh admin@192.168.1.5 'curl -s https://pi.hole/admin | head -5'
```

**Expected output:** Same HTML output (Pi trusts the CA cert installed in Step 9).

---

### Step 11 — Clean up temp files

**Where:** Mac

```bash
rm /tmp/tls.crt /tmp/tls.key /tmp/tls.pem
```

**Expected output:** (no output — silent success)

---

## Verification Checklist

- [ ] `ssh admin@192.168.1.5 'ls -la /etc/pihole/tls.pem'` → file owned by `pihole:pihole`, mode `600`
- [ ] `ssh admin@192.168.1.5 'sudo pihole -c 2>/dev/null || sudo grep cert /etc/pihole/pihole.toml'` → shows `/etc/pihole/tls.pem`
- [ ] `curl -s https://pi.hole/admin | head -1` → `<!doctype html>` (no TLS error)
- [ ] `curl -sI https://192.168.1.5/admin | head -1` → `HTTP/2 200` or similar (no TLS error)
- [ ] `ssh admin@192.168.1.5 'curl -s https://pi.hole/admin | head -1'` → `<!doctype html>` (Pi trusts CA)
- [ ] Certificate expiry: `echo | openssl s_client -connect pi.hole:443 2>/dev/null | openssl x509 -noout -dates` → not before now, not after ~June 2028

## Rollback

**Where:** Pi

```bash
sudo rm /etc/pihole/tls.pem
sudo pihole setconfig webserver.tls.cert ""
sudo systemctl restart pihole-FTL
```

Pi-hole will revert to HTTP-only. Remove the CA from the Pi:

```bash
sudo rm /usr/local/share/ca-certificates/mkcert-local-ca.crt
sudo update-ca-certificates --fresh
```

## Ansible Integration

**Should this become a role/task?** Yes — the `pihole` role (P2-02) deploys `tls.pem` and
sets the `webserver.tls.cert` config. The cert itself is generated on the Mac and committed
to the repo (or copied separately) before running the playbook.

## Files Modified

| File | Location | Change |
|------|----------|--------|
| `/etc/pihole/tls.pem` | Pi | Created — combined cert+key PEM |
| `/usr/local/share/ca-certificates/mkcert-local-ca.crt` | Pi | Created — mkcert local CA |
| `/etc/ssl/certs/` | Pi | Updated by `update-ca-certificates` |
| `/tmp/tls.crt`, `/tmp/tls.key`, `/tmp/tls.pem` | Mac | Created then deleted |
