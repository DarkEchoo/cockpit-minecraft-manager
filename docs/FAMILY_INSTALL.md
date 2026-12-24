# Install on a family member's Linux computer (development preview)

> **Not yet a production-ready release.** This repository is a sanitized development snapshot. The bootstrap copies the available Cockpit frontend and Python helpers; several optional modules and server workflows still require host-specific services, runtime validation and testing. Do not expose Cockpit to the public internet to work around setup issues.

## Requirements

- A separate Ubuntu or Debian-like Linux machine with systemd and administrator access.
- Cockpit installed and reachable only through a trusted network (prefer a VPN such as Tailscale).
- Python 3, a compatible Java runtime, and sufficient disk/RAM for Minecraft.
- For some features, additional tools including Restic, curl, tar, and Java BuildTools dependencies may be required.
- Download the repository through Git to the target machine. Review the code before executing it with sudo.

For Ubuntu, install the basic OS packages (adjust Java version for the Minecraft server versions you intend to host):

```bash
sudo apt update
sudo apt install cockpit python3 git default-jre-headless
sudo systemctl enable --now cockpit.socket
git clone https://github.com/DarkEchoo/cockpit-minecraft-manager.git
cd cockpit-minecraft-manager
git fetch origin feature/portable-bootstrap-2026
git switch feature/portable-bootstrap-2026
bash install.sh --check
```

The checked-in `main` branch may be different from a proposed development branch; use the intended reviewed release commit or tag when available. **Do not run an installer from an untrusted fork.**

The check is read-only. On a **disposable fresh host** after reviewing the results:

```bash
sudo bash install.sh --apply
```

The installer will refuse any existing `minecraft-manager` Cockpit module, server registry, or helper that it might overwrite. It creates an empty registry and a local unprivileged `minecraft` service account. It **does not** create a Minecraft server, turn on RCON, configure port forwarding, start timers, or expose your host to the internet.

Open `https://YOUR-HOST:9090` on your trusted LAN/VPN and authenticate as an authorized Linux user. If you cannot access the Cockpit module, check Cockpit's system journal and your web browser console before attempting further installation.

## What family members get

Each installation has its own empty server registry. They can configure independent server folders, selected Minecraft distributions, and local backups if supported on that host. The repository must never include anyone else's worlds, `server.properties`, RCON credentials, LuckPerms databases, moderation files, Restic passwords, or backup archives.

The old interface includes legacy NeoForge controls and other host-specific integration points; some may appear even when the matching host service is absent. Do not use those features until the dependency checks and portable backend have been completed.

## Firewall and local RCON (required before creating servers)

Minecraft Manager enables local RCON for managed instances and **requires UFW to be active** before it will create a server. That safety rule prevents unintentionally exposing an administrative RCON port. The installer itself does not enable or modify UFW, since doing so without knowing your SSH port could lock you out of your machine.

First, identify how you connect to this machine. **If SSH uses a nonstandard port, permit that exact port instead of assuming 22.** On Ubuntu, after deciding which ports you actually need:

```bash
sudo apt install ufw
sudo ufw allow 22/tcp         # Only if your SSH service uses port 22
sudo ufw allow 9090/tcp       # Cockpit; restrict this to trusted LAN/VPN addresses in production
sudo ufw allow 25565/tcp      # Minecraft default port, if you intend to host on it
sudo ufw status verbose
# Review the rules and SSH port carefully before enabling UFW
sudo ufw enable
sudo ufw status verbose
```

Never publish Cockpit (9090) or RCON (normally allocated from 25576 to 25649) directly to the public internet. The server creation helper adds an explicit UFW deny rule for each RCON port, with loopback access allowed. A new server is left stopped and disabled by default.

After UFW is active, use **Create server** in Cockpit, accept the Minecraft EULA if you agree, choose a supported server release and unique name, then start the new service. The admin console uses a bundled local RCON client; you don't need to download a third-party `rconclt` binary for managed instances.

## Backups and networking

Backups are **not** automatically configured. Set up a separate Restic repository and its password file for each host; never commit passwords or backup data. Test restoring a disposable world before trusting recovery.

A domain name is **not required**. The first managed Minecraft server can use Java's default TCP port **25565** when no other service or proxy has reserved it. If it is in use, choose a different available port in the creation screen. Minecraft Java normally uses TCP 25565; Cockpit HTTPS commonly uses TCP 9090. Keep the **Cockpit port private**. Friends can connect to the Minecraft port if routing and firewalls are configured appropriately, but they do not need administrative access to Cockpit to play.

## For the owner of an existing Cockpit Manager

**Do not use this fresh-host bootstrap to upgrade an existing installation.** It deliberately refuses to overwrite the live module, custom scripts, systemd units, worlds, registry or local configuration. A separate migration will be required to bring the newer AIO moderation, ranks, NovaAC, update manager and themed frontend into the public repository.

## Before an official public release

See [RELEASE_V1_2_PLAN.md](RELEASE_V1_2_PLAN.md). Remaining gates include functional tests on clean hosts, optional dependency discovery, secure privileged-helper review, proper rollback, sanitizing all sources/assets/history, missing host-specific integrations, and choosing an explicit license. Until those are done, installation should be treated as a developer preview.
