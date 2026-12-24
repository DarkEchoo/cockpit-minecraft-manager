# Cockpit Minecraft Manager

A self-hosted Minecraft server-management interface for [Cockpit](https://cockpit-project.org/) on Linux, under active development.

> **Developer preview — core tested on a fresh Ubuntu runner, not a production-certified release.** The bootstrap installs the sanitized manager, and CI has verified Vanilla server creation, start, local RCON console, and stop. Advanced/optional features still require extra helpers or host-specific setup. Do not expose Cockpit to the public internet or run the preview on a production server without reviewing its security and dependencies.


> **Fresh-host bootstrap preview:** A guarded `install.sh --check|--apply` workflow is available on the development branch. It installs only onto a new host and is **not a complete tested release**. See [family installation instructions](docs/FAMILY_INSTALL.md) and the [public-release checklist](docs/SHAREABLE_RELEASE_GATES.md). Existing installations must not use the bootstrap.

## Admin AIO (portable preview)

The current development branch adds a server-scoped Admin AIO for moderation, per-server LuckPerms and TAB ordering, NovaAC inspection, plugin checks, player history, and protected same-version Paper/Purpur JAR maintenance. The optional animated theme supports a host-supplied image. See [Public Admin AIO](docs/PUBLIC_AIO.md) for plugin prerequisites, backup safeguards, and known limitations. This is not yet a fully security-audited public release.

## Current functionality in the uploaded snapshot

- Browse and control independent managed Minecraft servers.
- Create Vanilla, Spigot, Paper, and Purpur instances (subject to upstream availability).
- View console logs and manage select configuration and backup tasks.
- Support additional server operations through optional locally installed helper programs.

## Modpack Center roadmap

- CurseForge catalog browsing and release metadata (subject to API approval).
- Import a supported Minecraft server-pack ZIP and inspect its contents.
- Forge, NeoForge, Fabric, and Quilt server provisioning after loader verification.
- Mod dependency checks, custom modpack manifests and RAM guidance.
- Pre-update backups, snapshots, rollback, mod management, and log inspection.

**Modpack automation is experimental and incomplete; it is not represented as ready for general installation.** CurseForge API access does not guarantee permission to download/rehost any particular file. Respect authors' permissions, license terms, and API restrictions.

## Repository layout

- `cockpit/minecraft-manager/`: Cockpit frontend source.
- `backend/cockpit-minecraft-helper`: existing privileged Python helper snapshot.
- `docs/`: application, security, and development notes.

## Installation

A guarded **fresh-host bootstrap** is available as a developer preview. On Ubuntu, install Cockpit, Python 3, Git, a suitable Java runtime, and UFW; permit your actual SSH/Cockpit access before enabling the firewall. Then run `bash install.sh --check` to verify prerequisites and collisions without changing anything. `sudo bash install.sh --apply` provisions only on a new machine after an explicit review. It does not configure or start a Minecraft server, and it is not an in-place upgrade. Optional features still depend on external helpers, systemd units and host configuration. See [docs/FAMILY_INSTALL.md](docs/FAMILY_INSTALL.md). Test on a disposable Linux VM first.

## Security and privacy

Do not commit API keys, RCON credentials, Restic password files, `server.properties`, worlds, server logs, hostnames/IPs, or real server archives. Store any future CurseForge API key in root-readable host configuration rather than frontend JavaScript. Review [SECURITY.md](SECURITY.md).

## Status

Personal, non-commercial educational project. Public GitHub repository is intended for development transparency and CurseForge API application review, not as a mod-file distribution service.

## License

No open-source license has been selected yet. Until one is added, the repository should not be assumed to permit reuse or redistribution.


> **Development-source warning:** This review snapshot includes all 11 examined Python helpers but is not a complete tested installer. Before any public release, verify runtime dependencies, credential handling, systemd units, platform portability, and all Git history. See `docs/AUDIT_REVIEW.md`.
