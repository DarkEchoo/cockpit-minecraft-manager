#!/usr/bin/env bash
# Fresh-host bootstrap for the SANITIZED development snapshot.
# No Minecraft servers are started, changed, or migrated by this script.
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FRONT=/usr/local/share/cockpit/minecraft-manager
HELPERS=/usr/local/libexec
REG=/etc/cockpit-minecraft/servers.json
MODE="${1:---check}"

usage() {
  echo "Usage: bash install.sh --check | sudo bash install.sh --apply"
  echo "Fresh Linux host only. Does not upgrade an existing Minecraft Manager."
}
[[ "$MODE" == --check || "$MODE" == --apply ]] || { usage; exit 2; }
if [[ "$MODE" == --apply && "$EUID" -ne 0 ]]; then
  echo "ERROR: --apply requires sudo/root." >&2; exit 1
fi
die() { echo "ERROR: $*" >&2; exit 1; }
echo "Cockpit Minecraft Manager — fresh-host bootstrap ($MODE)"
[[ -f "$ROOT/cockpit/minecraft-manager/manifest.json" ]] || die "Cockpit manifest missing."
[[ -f "$ROOT/cockpit/minecraft-manager/index.html" ]] || die "Cockpit HTML missing."
[[ -f "$ROOT/backend/cockpit-minecraft-helper" ]] || die "Backend helper missing."
[[ -d "$ROOT/backend" ]] || die "Backend folder missing."
for bin in python3 systemctl install stat getent useradd groupadd; do
  command -v "$bin" >/dev/null || die "Missing prerequisite: $bin"
done
command -v cockpit-bridge >/dev/null || [[ -d /usr/share/cockpit ]] || die "Cockpit not installed. Install cockpit first."
command -v java >/dev/null || die "Java not installed; a supported server JRE is required."
python3 - "$ROOT" <<'PY'
import ast, json, pathlib, sys
root=pathlib.Path(sys.argv[1])
m=json.loads((root/'cockpit/minecraft-manager/manifest.json').read_text())
assert isinstance(m.get('tools'), dict) and 'minecraft' in m['tools'], 'Invalid Cockpit manifest'
for p in (root/'backend').iterdir():
    if p.is_file():
        ast.parse(p.read_text(encoding='utf-8'), filename=str(p))
print('PASS: manifest and Python helper syntax')
PY
if command -v node >/dev/null; then
  while IFS= read -r -d '' js; do node --check "$js" >/dev/null || die "Invalid JavaScript: $js"; done < <(find "$ROOT/cockpit/minecraft-manager" -maxdepth 1 -type f -name '*.js' -print0)
  echo "PASS: JavaScript syntax"
else
  echo "WARN: node not installed; JavaScript parse check skipped."
fi

# Fail closed: this tool is for a new host, not a replacement for local customizations.
for p in "$FRONT" "$REG" "$HELPERS/cockpit-minecraft-helper"; do
  [[ ! -e "$p" && ! -L "$p" ]] || die "Existing installation/configuration detected: $p. Do not overwrite; use a reviewed migration."
done
[[ ! -e /usr/share/cockpit/minecraft-manager && ! -L /usr/share/cockpit/minecraft-manager ]] || die "Another Cockpit Minecraft package exists in /usr/share/cockpit."
[[ ! -e /etc/cockpit/minecraft-manager && ! -L /etc/cockpit/minecraft-manager ]] || die "An /etc/cockpit override exists; resolve manually."
if [[ -d /etc/cockpit-minecraft ]]; then
  [[ -z "$(find /etc/cockpit-minecraft -mindepth 1 -maxdepth 1 -print -quit)" ]] || die "Existing /etc/cockpit-minecraft configuration detected."
fi
for p in "$ROOT"/backend/*; do
  [[ "${p##*/}" == __pycache__ && -d "$p" && ! -L "$p" ]] && continue
  [[ -f "$p" && ! -L "$p" ]] || die "Unexpected helper entry: $p"
  [[ ! -e "$HELPERS/${p##*/}" && ! -L "$HELPERS/${p##*/}" ]] || die "Helper name already in use: ${p##*/}"
done
echo "PASS: fresh-install targets unoccupied"
echo "INFO: no backups, Restic secrets, server files, or Minecraft worlds are bundled."
echo "INFO: Optional integrations require separate setup and may not work on a clean host."
if [[ "$MODE" == --check ]]; then echo "READY for a fresh-host bootstrap; no changes made."; exit 0; fi

# No external downloads or shelling into untrusted mods/plugins.
if ! getent group minecraft >/dev/null; then groupadd --system minecraft; fi
if ! id minecraft >/dev/null 2>&1; then
  useradd --system --no-create-home --gid minecraft --home-dir /var/lib/minecraft --shell /usr/sbin/nologin minecraft
fi
[[ "$(id -u minecraft)" != "0" ]] || die "Refusing root 'minecraft' account."
install -d -o root -g root -m 0755 /usr/local/share/cockpit "$HELPERS" /opt/minecraft
install -d -o minecraft -g minecraft -m 0750 /opt/minecraft/managed
install -d -o root -g minecraft -m 0750 /etc/cockpit-minecraft /etc/cockpit-minecraft/rcon
install -d -o root -g root -m 0755 "$FRONT"
while IFS= read -r -d '' p; do
  install -o root -g root -m 0644 "$p" "$FRONT/${p##*/}"
done < <(find "$ROOT/cockpit/minecraft-manager" -maxdepth 1 -type f -print0)
for p in "$ROOT"/backend/*; do
  [[ "${p##*/}" == __pycache__ && -d "$p" && ! -L "$p" ]] && continue
  install -o root -g root -m 0755 "$p" "$HELPERS/${p##*/}"
done
umask 027
printf '{}\n' > "$REG"
chown root:minecraft "$REG"
chmod 0640 "$REG"
echo "INSTALLED: development snapshot on this fresh host."
echo "No Minecraft instance was created or started. No firewall, Cockpit service or systemd unit was changed."
echo "Review README.md and docs/LOCAL_CONFIGURATION.md before use."
