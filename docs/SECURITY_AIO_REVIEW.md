# Portable Admin AIO security and release review

Status: source-level review and CI only. This is **not** an independent security audit or a certification.

## Threat model

- The Cockpit AIO runs privileged operations on a Linux host. A compromised Cockpit administrator can already control that host.
- Minecraft plugin files, usernames, log messages, and player cache entries are untrusted input even though the local server writes them.
- External vendor downloads, mutable symlinks, systemd state changes, and Restic backup configuration are sensitive boundaries.
- The public repository must not ship any existing world, player IP, LuckPerms database, API key, RCON password, Restic password, or host-specific backup.

## Source-level safeguards reviewed

- AIO only accepts registered, managed server IDs; legacy standalone NeoForge is not administered through it.
- Rank and TAB operations are scoped to the selected server and never invent a standard rank hierarchy.
- The rank bridge snapshot is per-server and validated by schema; group/player/weight fields used in commands are validated.
- Plugin path reads reject symlinks at each component and limit log and manifest reads.
- Moderation actions require validated Java usernames, finite durations, printable reasons, and send only specific supported commands.
- The local audit is kept under a root-protected directory, and historical username-only punishments are not treated as verified UUID records.
- AIO JAR maintenance requires the server stopped, a valid Restic repository, a fresh verified snapshot, staged official vendor download, a pinned current JAR SHA-256, and backup of the previous JAR. No automatic server start.
- Existing backup and world restore mechanisms are separate; JAR-only rollback does not restore world/plugin state.
- Public IP lookup is opt-in and does not indicate router reachability.
- No GIF artwork or third-party JAR binaries are included in the public repository.

## Remaining blockers before a production-marketed release

1. Completed: the owner selected MIT for original project code. See the root LICENSE. Third-party components and artwork retain their own terms.
2. Independent review of the privileged helper, including TOCTOU and filesystem race conditions, systemd and Restic permissions, RCON audit integrity, and downloaded artifacts.
3. Test TAB, EssentialsX, LuckPerms bridge, and NovaAC against supported Paper/Purpur versions using disposable worlds.
4. Run a **full Restic restore drill** and test a JAR rollback with deliberately interrupted downloads, incomplete backups, and disk errors.
5. Validate a desktop/mobile Cockpit browser UI with the optional theme; verify text contrast and reduced-motion settings.
6. Test migration from older custom/private AIO installs separately. The generic public upgrade intentionally refuses unknown customized baselines.
7. Confirm all Git history and release artifacts contain no secrets or identifiable host-specific configuration. Deleting text in a later commit cannot erase secrets from previously published history.
8. Document Maven/Java and plugin compatibility boundaries; versions change over time.

## Safe release behavior

Do not merge source as a production-certified release or publish a one-line unattended root installer until the above gates are addressed. Keep review changes on a pull request. Core source validation, clean-host installation, and mock unit tests are useful but cannot substitute for an independent security assessment.

## Verified CI evidence (2026-12-24)

[Run 51630965363](https://github.com/DarkEchoo/cockpit-minecraft-manager/actions/runs/51630965363) passed source validation, portable AIO tests, optional bridge compilation, clean Ubuntu installation, real Vanilla create/start/RCON/stop, and exact-baseline upgrade/rollback. This evidence applies to commit `ac1832095568cccde187412cf386e58506f4dd65`, before documentation and license changes. It does not establish live optional-plugin compatibility or full Restic restore safety.
