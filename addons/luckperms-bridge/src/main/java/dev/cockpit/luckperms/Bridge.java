package dev.cockpit.luckperms;

import net.luckperms.api.LuckPerms;
import net.luckperms.api.LuckPermsProvider;
import net.luckperms.api.model.group.Group;
import net.luckperms.api.model.user.User;
import net.luckperms.api.node.Node;
import net.luckperms.api.node.types.InheritanceNode;
import net.luckperms.api.node.types.PermissionNode;
import net.luckperms.api.node.types.PrefixNode;
import org.bukkit.plugin.java.JavaPlugin;

import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Collection;
import java.util.concurrent.Executors;
import java.util.concurrent.ScheduledExecutorService;
import java.util.concurrent.TimeUnit;

/** Read-only LuckPerms snapshot bridge, installed independently on each server. */
public final class Bridge extends JavaPlugin {
    private ScheduledExecutorService worker;
    private LuckPerms luckPerms;

    @Override public void onEnable() {
        try {
            luckPerms = LuckPermsProvider.get();
            if (!getDataFolder().isDirectory() && !getDataFolder().mkdirs()) {
                throw new IllegalStateException("Cannot create snapshot directory");
            }
            worker = Executors.newSingleThreadScheduledExecutor(r -> {
                Thread t = new Thread(r, "cockpit-luckperms-snapshot");
                t.setDaemon(true);
                return t;
            });
            worker.scheduleWithFixedDelay(this::safeExport, 3, 30, TimeUnit.SECONDS);
            getLogger().info("Read-only LuckPerms snapshot export enabled");
        } catch (Exception ex) {
            getLogger().severe("Could not start snapshot bridge: " + ex);
        }
    }

    @Override public void onDisable() {
        if (worker != null) worker.shutdownNow();
    }

    private void safeExport() {
        try { export(); }
        catch (Exception ex) { getLogger().warning("Snapshot failed: " + ex); }
    }

    private void export() throws Exception {
        List<Group> groups = new ArrayList<>(luckPerms.getGroupManager().getLoadedGroups());
        groups.sort(Comparator.comparing(Group::getName));
        Collection<User> loadedUsers = luckPerms.getUserManager().getLoadedUsers();
        List<User> users = new ArrayList<>(loadedUsers);
        users.sort(Comparator.comparing(u -> u.getUniqueId().toString()));
        StringBuilder json = new StringBuilder(16384);
        json.append("{\"schema\":1,\"generated_at\":");
        quote(json, Instant.now().toString());
        json.append(",\"groups\":[");
        boolean first = true;
        for (Group g : groups) {
            if (!first) json.append(',');
            first = false;
            json.append("{\"name\":");
            quote(json, g.getName());
            json.append(",\"weight\":").append(g.getWeight().isPresent() ? g.getWeight().getAsInt() : "null");
            String prefix = null;
            int highestPriority = Integer.MIN_VALUE;
            List<String> parents = new ArrayList<>();
            List<String> permissions = new ArrayList<>();
            for (Node n : g.getNodes()) {
                if (n instanceof PrefixNode p && p.getPriority() > highestPriority) {
                    prefix = p.getMetaValue();
                    highestPriority = p.getPriority();
                }
                if (n instanceof InheritanceNode p && n.getValue()) parents.add(p.getGroupName());
                if (n instanceof PermissionNode p && n.getValue()) permissions.add(p.getPermission());
            }
            json.append(",\"prefix\":"); nullableQuote(json, prefix);
            json.append(",\"parents\":"); strings(json, parents);
            json.append(",\"permissions\":"); strings(json, permissions);
            json.append('}');
        }
        json.append("],\"loaded_users\":[");
        first = true;
        for (User u : users) {
            if (!first) json.append(',');
            first = false;
            json.append("{\"uuid\":"); quote(json, u.getUniqueId().toString());
            json.append(",\"name\":"); nullableQuote(json, u.getUsername());
            json.append(",\"primary_group\":"); quote(json, u.getPrimaryGroup());
            List<String> parents = new ArrayList<>();
            for (Node n : u.getNodes()) {
                if (n instanceof InheritanceNode p && n.getValue()) parents.add(p.getGroupName());
            }
            json.append(",\"parents\":"); strings(json, parents);
            json.append('}');
        }
        json.append("],\"user_scope\":\"loaded_users_only\"}");
        Path directory = getDataFolder().toPath();
        Path target = directory.resolve("snapshot.json");
        Path temp = Files.createTempFile(directory, ".snapshot-", ".tmp");
        try {
            Files.writeString(temp, json.toString(), StandardCharsets.UTF_8);
            try {
                Files.move(temp, target, StandardCopyOption.REPLACE_EXISTING, StandardCopyOption.ATOMIC_MOVE);
            } catch (java.nio.file.AtomicMoveNotSupportedException ex) {
                Files.move(temp, target, StandardCopyOption.REPLACE_EXISTING);
            }
        } finally {
            Files.deleteIfExists(temp);
        }
    }

    private static void strings(StringBuilder b, List<String> values) {
        values.sort(String::compareTo);
        b.append('[');
        boolean first=true;
        for (String s : values) {
            if (!first) b.append(',');
            first=false; quote(b,s);
        }
        b.append(']');
    }
    private static void nullableQuote(StringBuilder b, String s) {
        if(s==null) b.append("null"); else quote(b,s);
    }
    private static void quote(StringBuilder b, String s) {
        b.append('"');
        for (int i=0;i<s.length();i++) {
            char c=s.charAt(i);
            switch(c) {
                case '"' -> b.append("\\\"");
                case '\\' -> b.append("\\\\");
                case '\n' -> b.append("\\n");
                case '\r' -> b.append("\\r");
                case '\t' -> b.append("\\t");
                default -> {
                    if(c<32) b.append(String.format("\\u%04x",(int)c));
                    else b.append(c);
                }
            }
        }
        b.append('"');
    }
}
