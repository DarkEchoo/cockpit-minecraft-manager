# Public Admin AIO — deployment and limitations

This optional Admin AIO is additive to Cockpit Minecraft Manager. No world, plugin database, credential, or existing server is bundled.

## Supported capabilities

| Feature | Behavior | Important caveat |
| --- | --- | --- |
| Quick moderation | Ban, unban, kick, chat warning, EssentialsX tempban/mute/unmute | Logs command attempts, not independently verified sanctions |
| Searchable history | Per-server root-protected audit and CSV export | Does not import full external punishments |
| Player profiles | Names and UUIDs from each server's own usercache | Historical username-only punishments are NOT verified UUID associations |
| LuckPerms | Schema-v1 CockpitLuckPermsBridge snapshot, each server separately | Bridge and LuckPerms must be installed individually |
| TAB | Read/reorder existing simple GROUPS: sorting rule | Keeps timestamped config backup; no preset rank order |
| NovaAC | Bounded local text-log inspection | Raw signals are not conclusive cheating evidence |
| Plugin inventory | SHA256, plugin manifests and duplicate IDs | No automated plugin installation or full compatibility guarantee |
| Vendor versions | Official Paper/Purpur build metadata | No automatic Minecraft version upgrades |
| Protected JAR maintenance | Stopped-server preflight, verified Restic, vendor JAR, full snapshot, checksum-checked rollback | JAR rollback does not revert worlds/plugins; no automatic restart |
| Background theme | Darkened scenic backdrop, reduced motion | Host supplies own licensed landscape GIF |

## Requirements and use

Install the base Manager on a fresh Ubuntu host using the documented root installer. Cockpit's authenticated root bridge runs the admin helper; never expose the Cockpit HTTPS port 9090 to the public internet.

Select a managed server in Overview, open Admin AIO, and choose Load selected server. Changing the server invalidates previously loaded rank and update state. A newly created server has no imported ranks or TAB ordering.

LuckPerms operations require that THIS server has its own LuckPerms plugin plus CockpitLuckPermsBridge producing a schema 1 JSON snapshot at:
  plugins/CockpitLuckPermsBridge/snapshot.json
The bridge JAR is not redistributed in this release.

TAB sorting requires TAB configured on the selected server. EssentialsX handles timed punishments and their expiration; NovaAC needs compatible violation text logs.

Protected Paper/Purpur JAR maintenance requires: a stopped server; a separately mounted and initialized Restic repository; its password file; enough disk space; matching vendor build metadata for the SAME Minecraft version; and an immediately verified backup before changing any JAR. Restore a world from a separate Restic snapshot, not a JAR-only rollback. Test the recovery procedure first on a disposable server.

## Optional landscape

The public source ships a dark, high-contrast theme stylesheet, but no third-party Minecraft artwork. The administrator can supply a properly licensed image at:
  /usr/local/share/cockpit/minecraft-manager/minecraft-valley.gif
The image is optional; a gradient remains in its absence. Animation respects reduced-motion settings.

## Security and release status

Only trusted Linux administrators should use the AIO. The helper validates registered server IDs, only reads bounded paths, and requires explicit confirmation for risky operations. Nevertheless, a full independent security review and a clean virtual-machine test of each plugin integration and Restic restore are still required before a production-grade release.

The repository has no open-source LICENSE yet. The owner must select redistribution terms before advertising reusable open-source rights. Never commit world files, player connection IPs, API credentials, Restic secrets, or plugin jars.

## Upgrade from the earlier portable public preview

Only for an **unchanged** installation originally deployed from public commit 4c09d0c: clone the full repository history, check out this reviewed branch, and run:

    bash upgrade-aio.sh --check
    sudo bash upgrade-aio.sh --apply

This refuses customized installations (including the original maintainer's live Cockpit). It backs up the earlier HTML and prints a guarded rollback command. Never bypass a safety stop.

## Optional LuckPerms bridge source

The source is in addons/luckperms-bridge. Build with Maven, review the plugin before installing its JAR on each selected Paper/Purpur server. This plugin intentionally exports only loaded LuckPerms accounts; it does not copy permission databases.

## Public IP lookup

The Admin AIO public-IP button calls api.ipify.org only when clicked. The value is the server host's outbound Internet address; it does not verify that TCP port 25565 is reachable, nor disclose any player's real geographical location.
