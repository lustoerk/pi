# Claude Instructions — Pi Repo

This repo tracks configuration, scripts, and documentation for the Raspberry Pi at `192.168.1.5`.

## Access

- SSH: `ssh admin@192.168.1.5` — key-based only, password auth is disabled.
- Pi-hole web UI: `http://192.168.1.5/admin` or `https://192.168.1.5:8443`
- Read the README before any session; it is the source of truth for current versions and config.

## Repo layout

```
.bashrc                   deployed to /home/admin/.bashrc on the Pi
scripts/backup.sh         run from Mac — rsync Teleporter backup to ~/backups/pi/
scripts/update.sh         run on Pi (sudo) — OS + Pi-hole + gravity update
scripts/check_health.sh   run on Pi — prints versions, disk, services, bans
scripts/configure_ufw.sh  run on Pi (sudo) — re-apply UFW rules after prefix changes
```

Scripts in this repo are the canonical versions. After editing, deploy to Pi:
```bash
rsync -av scripts/ admin@192.168.1.5:~/pi/scripts/
```

## Safety rules

- **Never reboot without a backup.** Run `scripts/backup.sh` from the Mac first.
- **During upgrades: keep the SSH session open** and only reboot once all packages are configured cleanly (`sudo dpkg --audit` returns nothing).
- **`--force-confold`** when running non-interactive apt: preserves custom configs over package defaults.
- **Do not `git add -A`** — the `.gitignore` excludes databases and keys, but always stage files explicitly.
- **Verify services** after every change: `systemctl is-active pihole-FTL unbound ssh ufw fail2ban`.
- The unattended-upgrades config (`/etc/apt/apt.conf.d/51pi-security`) applies security patches only — never do a full unattended upgrade.

## After any OS or Pi-hole change

1. `pihole status` — confirm blocking enabled and FTL listening on 53
2. `nslookup google.com 192.168.1.5` — resolves
3. `nslookup doubleclick.net 192.168.1.5` — returns `0.0.0.0`
4. `sudo sshd -T | grep passwordauthentication` — must be `no`
5. `sudo fail2ban-client status sshd` — jail active

## Key file locations on Pi

| File | Purpose |
|---|---|
| `/etc/pihole/pihole.toml` | Pi-hole runtime config |
| `/etc/pihole/gravity.db` | Blocklist database |
| `/etc/unbound/unbound.conf.d/pi-hole.conf` | Unbound recursive resolver config |
| `/etc/ssh/sshd_config.d/99-hardening.conf` | SSH hardening drop-in |
| `/etc/fail2ban/jail.local` | Fail2ban SSH jail |
| `/etc/dhcpcd.conf` | Static IP config |
| `/etc/apt/apt.conf.d/51pi-security` | Unattended security upgrades |
| `/home/admin/pre-bookworm-backup/` | Config snapshot taken before Debian 12 upgrade |

## Pi-hole notes

- Pi-hole v6 manages updates via `sudo pihole -up`.
- Gravity updates run automatically (built-in Pi-hole scheduler). Manual: `pihole -g`.
- Upstream DNS is Unbound on `127.0.0.1#5335` — do not change without verifying Unbound is healthy.
- There is a web UI password set (Balloon-SHA256 hash in `pihole.toml`). API calls require auth.
