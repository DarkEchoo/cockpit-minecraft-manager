# Remaining work to make Minecraft Manager shareable

This checklist describes release blockers, not features promised by the current installer.

- [x] Preserve the existing GitHub repository; prepare changes on a review branch.
- [x] Provide a fresh-host bootstrap that defaults to read-only checks and refuses overwrite collisions.
- [x] Create isolated machine-local registry and unprivileged Minecraft account without copying personal configuration.
- [ ] Remove the legacy hard-coded NeoForge server from generic server listings when its service is absent.
- [ ] Implement per-host configuration discovery for **all** optional helper and systemd dependencies.
- [ ] Compare the latest installed AIO frontend/backend with the sanitized GitHub snapshot and port only reviewed, host-independent changes.
- [ ] Add structured, tested **in-place upgrade** and rollback; never merge runtime files on a live host automatically.
- [ ] Add automated clean VM tests, idempotence, failure injection, user privilege checks and server create/start/stop smoke tests.
- [ ] Audit privileged subprocess execution, URLs, archive handling, symlinks and access control. Confirm no secrets in any Git commit.
- [ ] Add a verified dependency matrix for Cockpit, Java, Python, Restic, and optional plugins.
- [ ] Confirm the user's intended license and add LICENSE before advertising third-party redistribution rights.
- [ ] Publish a versioned GitHub Release only after installation and rollback have been tested on disposable machines.
