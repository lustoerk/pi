# Phase 0 – Fresh Pi Setup Workflow

This document describes the end‑to‑end procedure for taking a brand‑new Raspberry Pi (or a freshly‑flashed SD card) and preparing it so that **Phase 1** (Ansible foundation) can be executed.

## 1. Flash the SD Card (P0‑00)
- Follow the runbook in **`P0-00-flash-sd-card.md`**.
- Use **Raspberry Pi Imager** with *Advanced Settings* to pre‑configure:
  - Hostname `pi`
  - User `admin` with a temporary password
  - Enable SSH and inject **your public key** (`~/.ssh/id_rsa.pub`)
  - Locale/Timezone, keyboard layout, static IP will be set later.
- Write the image, eject the card, insert it into the Pi, power on.

## 2. Discover the DHCP address
- After boot, the Pi will request an address from your router.
- Run the command from **`P0-00-flash-sd-card.md`** to locate it (e.g. `arp -n | grep -i "b8:27:eb"`).
- Verify SSH works: `ssh admin@<dhcp‑ip> 'echo "SSH OK"'`.

## 3. Configure a static IP (P0‑01)
- SSH into the Pi using the DHCP address.
- Run the steps in **`P0-01-static-ip.md`**:
  1. Backup `/etc/dhcpcd.conf`.
  2. Append the static‑IP block for `eth0` (`192.168.1.5/24`).
  3. Reboot the Pi.
  4. Clean old host‑key entries (`ssh-keygen -R <dhcp‑ip>` and `ssh-keygen -R 192.168.1.5`).
  5. Verify connectivity at `192.168.1.5`.

## 4. Ensure Debian 12 (Bookworm) is running (P0‑02)
- SSH to the Pi at its new static address.
- Follow **`P0-02-debian12-upgrade.md`**:
  - If the Pi already reports `bookworm` (`lsb_release -cs`), just run a normal upgrade (`apt update && apt upgrade`).
  - If it is still on `bullseye`, perform the distro‑upgrade steps (update sources, full‑upgrade, reboot) **using the `--force-confold` flag** to preserve the static‑IP configuration.
- After the upgrade, confirm:
  - `lsb_release -cs` → `bookworm`
  - Kernel version ≥ `6.1`
  - No pending package upgrades.

## 5. Validation (Phase 0 checklist)
- Run the helper script we provide: `scripts/phase0_verify.sh`.
- It will:
  1. Confirm the hostname is `pi`.
  2. Verify the static IP is `192.168.1.5`.
  3. Ensure the OS codename is `bookworm`.
  4. Check that there are no pending apt upgrades.
  5. Confirm SSH works.
- All checks should print a **✅** tick. Any ❌ indicates a step needs to be revisited.

## 6. Resulting Artifacts & Where They Live
| Artifact | Location | Purpose |
|----------|----------|---------|
| Runbooks for each sub‑task | `roadmap/phase-0-pre-ansible/` (`P0-00‑…`, `P0-01‑…`, `P0-02‑…`) | Human‑readable, step‑by‑step instructions |
| Verification script | `scripts/phase0_verify.sh` | Automated sanity‑check after the three steps |
| Wrapper for safe command execution | `scripts/run_with_prompt.sh` *(already added)* | Guarantees a user confirmation before any mutating command |
| Summary workflow | **THIS** `WORKFLOW.md` | One‑page overview of the full fresh‑setup process |

## 7. Fresh‑Setup Workflow Summary
1. **Flash** → `P0-00‑flash‑sd‑card.md`
2. **Find DHCP IP** → `arp`/router UI
3. **SSH** → confirm connectivity
4. **Static IP** → `P0-01‑static‑ip.md`
5. **Debian upgrade** → `P0-02‑debian12‑upgrade.md`
6. **Run verification** → `scripts/phase0_verify.sh`
7. **Proceed to Phase 1** (Ansible foundation) once all ✅ checks pass.

---

*All steps are deliberately manual where hardware interaction is required (flashing the card). The remaining steps are fully scriptable and can be automated with the provided verification script and the `run_with_prompt.sh` wrapper for safety.*
