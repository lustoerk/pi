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

## Getting Started

**[Setup Guide](docs/setup.md)** — step-by-step from bare SD card to fully running stack.
Covers manual bootstrap, Ansible deploy, TLS certificate, and monitoring setup.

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
