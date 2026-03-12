# Pi — Home DNS & Ad-blocker

Raspberry Pi 4 running Pi-hole + Unbound as a private recursive DNS resolver and network-wide ad-blocker. Fully managed with Ansible — one playbook converges the entire stack.

## Architecture

```
LAN devices ──DNS (53)──→ Pi-hole ──→ Unbound (:5335) ──→ Root DNS servers
                            │
                            ├── blocks ads via gravity.db (1.7M+ domains)
                            └── web UI on :80/:443 (mkcert TLS)

Pi-hole ──API──→ pihole-exporter (:9617) ──→ Prometheus (:9090) ──→ Grafana (:3000)

Uptime Kuma (:3001) ──polls──→ Pi-hole, DNS, internet ──alert──→ ntfy.sh → phone

systemd OnFailure ──→ notify-failure@.service ──→ ntfy.sh → phone
```

## Stack

| Component | Purpose | Port |
|---|---|---|
| Pi-hole v6 | DNS-based ad-blocker, web UI | 53, 80, 443 |
| Unbound | Recursive resolver — no upstream third-party DNS | 5335 (localhost) |
| Fail2ban | SSH intrusion prevention | — |
| UFW | Host firewall (LAN-only ingress) | — |
| Log2RAM | tmpfs for `/var/log` (SD card wear reduction) | — |
| Uptime Kuma | Uptime monitoring + ntfy.sh alerts | 3001 |
| Prometheus | Metrics store | 9090 |
| Grafana | Metrics dashboards | 3000 |
| Pi-hole Exporter | Pi-hole → Prometheus bridge | 9617 (localhost) |

No Docker. All services run as native systemd units.

---

## Reproducing This Setup

### Prerequisites

- Raspberry Pi 4 with Raspberry Pi OS Lite 64-bit (Debian 12 / bookworm)
- Static IP configured and SSH key-based access enabled
- Ansible on your Mac/Linux machine: `brew install ansible`
- An [ntfy.sh](https://ntfy.sh) topic for push alerts

### Phase 0 — Manual bootstrap (one-time, before Ansible)

1. [P0-00: Flash SD card](docs/history/phase-0-pre-ansible/P0-00-flash-sd-card.md)
2. [P0-01: Static IP](docs/history/phase-0-pre-ansible/P0-01-static-ip.md)
3. [P0-02: Upgrade to Debian 12](docs/history/phase-0-pre-ansible/P0-02-debian12-upgrade.md)

### Secrets setup

Create `ansible/group_vars/pi/vault.yml`:

```yaml
vault_pihole_api_password: "your-pihole-web-password"
vault_ntfy_topic: "your-ntfy-topic-name"
```

Encrypt it:

```bash
ansible-vault encrypt ansible/group_vars/pi/vault.yml
```

Update `ansible/inventory.yml` with your Pi's IP and SSH key path.

### Deploy

```bash
# Dry-run — preview changes, make none
ansible-playbook ansible/site.yml --check --diff

# Apply
ansible-playbook ansible/site.yml
```

This deploys Phases 1–6 automatically: Ansible foundation → Pi-hole + Unbound → security hardening → operational tooling → monitoring stack.

### Post-deploy: mkcert TLS (manual)

mkcert TLS cannot be automated. After the playbook completes, follow [P2-02: mkcert TLS](docs/history/phase-2-core-dns/P2-02-mkcert-tls.md).

### Post-deploy: Uptime Kuma first-run

Uptime Kuma requires one-time setup via the web UI at `http://<pi-ip>:3001`:

1. Create an admin account on first visit
2. Add monitors for DNS, Pi-hole UI, and internet connectivity
3. Configure ntfy.sh notification channel

---

## Operations

See [docs/operations.md](docs/operations.md) for per-service config reference, common commands, health checks, and troubleshooting.

**Quick health check (no SSH needed):**

```bash
ansible raspberrypi -i ansible/inventory.yml -m script -a scripts/check_health.sh --become
```

**Recommended monthly routine:**

```bash
bash ./scripts/backup.sh                                                              # backup configs to ~/backups/pi/
ansible raspberrypi -i ansible/inventory.yml -m script -a scripts/check_health.sh --become  # health check
```

Then review Pi-hole's Top Blocked Domains in the web UI.

---

## Ansible

| Path | Purpose |
|---|---|
| `ansible/inventory.yml` | Host definition |
| `ansible/site.yml` | Main playbook |
| `ansible/group_vars/pi/vars.yml` | Variables |
| `ansible/group_vars/pi/vault.yml` | Encrypted secrets (vault) |
| `ansible/roles/pihole/` | Pi-hole config |
| `ansible/roles/unbound/` | Unbound config |
| `ansible/roles/security/` | SSH, Fail2ban, UFW, Log2RAM, notifications |
| `ansible/roles/monitoring/` | Uptime Kuma, Prometheus, Grafana, Pi-hole Exporter |

---

## Hardware

| Component | Details |
|---|---|
| Board | Raspberry Pi 4 Model B Rev 1.1 (1.8 GB RAM) |
| Storage | SanDisk Ultra microSDXC 64GB |
| Power | Official Raspberry Pi USB-C PSU 5.1V 3A |
| Network | Static IP `192.168.1.5` via `eth0` |

---

## Postponed / Future Work

- Phase 7: Advanced Security (CrowdSec, SSH key rotation, port scan audit)
- Phase 8: Networking (WireGuard VPN, selective routing, SSD boot migration)
- P5-01: Local DNS records for LAN devices (can be done manually via Pi-hole web UI)
