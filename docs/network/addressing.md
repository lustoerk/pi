# LAN IPv4 Addressing

Subnet: `192.168.1.0/24`

| Range | Purpose | Notes |
|---|---|---|
| `.1` | FritzBox 7530 AX | Gateway, DHCP server, DNS forwarder (points clients at `.5`) |
| `.2–.19` | Static infrastructure | `.5` Pi-hole primary, `.6` reserved for Pi-hole secondary ([plan](../plans/dual-pihole.md)). Rest unallocated. |
| `.20–.200` | FritzBox DHCP pool | 10-day leases. All client devices float here. |
| `.201–.254` | Unused | Available for future static assignments. |

## Static assignments

| IP | Host | Role |
|---|---|---|
| `192.168.1.1` | FritzBox 7530 AX | Gateway, DHCP, mesh controller |
| `192.168.1.5` | Raspberry Pi 4 | Pi-hole + Unbound (primary DNS) |
| `192.168.1.6` | Raspberry Pi 3B+ | Pi-hole + Unbound (secondary DNS, not yet provisioned) |

## Notes

- The FritzBox is the sole DHCP server. See [ADR-001](../adr/ADR-001-dhcp-on-fritzbox.md).
- No client devices have reserved IPs. All clients use the DHCP pool.
- The FritzRepeater 1200 AX (mesh AP, wired backhaul) floats in the DHCP pool and is managed by the FritzBox mesh system.
- IPv6 addressing is tracked separately (out of scope for this document).
