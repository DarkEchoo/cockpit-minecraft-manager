# CockpitLuckPermsBridge (read-only)

This optional Bukkit/Paper/Purpur plugin exports the installed server's **loaded** LuckPerms groups and users into its own data directory. It never edits LuckPerms' database and does not include anyone's permissions or player information in the Git repository.

## Build from source

Requires Maven and a compatible JDK (Java 17+ compiler; use the Java version required by your Minecraft server at runtime).

    cd addons/luckperms-bridge
    mvn -B --no-transfer-progress package

A successful build produces a JAR in target/. To install, stop **your own** Paper/Purpur server, copy the JAR into its plugins directory, and start the server. LuckPerms must already be installed. After startup, confirm that plugins/CockpitLuckPermsBridge/snapshot.json exists and is private to the server's Minecraft account.

The exported JSON has schema 1, group names, weights, prefixes, direct permissions and inheritance, and *loaded* user names/UUIDs. It is not an effective-permission evaluator, full offline player list, or moderation record. A snapshot is refreshed approximately every 30 seconds.

**Do not publish the snapshot file.** It contains user-specific information and is intended to be accessed by the local privileged Cockpit helper only.

This optional plugin is not bundled into the root installer because Minecraft server plugins must be installed per instance and should be reviewed before use. No plugin restart is performed by installing Cockpit itself.
