#!/usr/bin/env bash
# Guarded migration of the public portable preview; NOT for locally customized AIO.
set -Eeuo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
FRONT=/usr/local/share/cockpit/minecraft-manager
HELPERS=/usr/local/libexec
BASE=4c09d0cc67249aaf1478d76658c551bd95443771
MODE=--check
if [ "$#" -gt 0 ];then MODE="$1";fi
stop(){ echo "SAFETY STOP: $*" >&2;exit 1; }
usage(){ echo "Usage: bash upgrade-aio.sh --check | sudo bash upgrade-aio.sh --apply";echo "       sudo bash upgrade-aio.sh --rollback /var/backups/cockpit-admin-aio-XXXX"; }
if [[ "$MODE" == --rollback ]];then
  [[ "$EUID" == 0 && "$#" == 2 ]] || { usage;exit 2; }
  BACKUP="$2"
  [[ "$BACKUP" == /var/backups/cockpit-admin-aio-* && "$BACKUP" != *..* && -d "$BACKUP" && ! -L "$BACKUP" ]] || stop "Unsafe backup path"
  [[ -f "$BACKUP/index.html" && -f "$BACKUP/install-marker" && ! -L "$BACKUP/index.html" ]] || stop "Backup incomplete"
  [[ "$(stat -c %U "$BACKUP")" == root ]] || stop "Backup not root-owned"
  for item in admin-aio-public.js minecraft-ambient-theme.css;do
    cmp -s "$FRONT/$item" "$ROOT/cockpit/minecraft-manager/$item" || stop "Local AIO edits detected: $item"
  done
  cmp -s "$HELPERS/cockpit-minecraft-admin-aio" "$ROOT/backend/cockpit-minecraft-admin-aio" || stop "Backend AIO changed"
  cmp -s "$FRONT/index.html" "$ROOT/cockpit/minecraft-manager/index.html" || stop "Installed HTML changed; cannot safely rollback"
  cp -a "$BACKUP/index.html" "$FRONT/index.html"
  rm -f "$FRONT/admin-aio-public.js" "$FRONT/minecraft-ambient-theme.css" "$HELPERS/cockpit-minecraft-admin-aio"
  echo "ROLLED BACK: previous Cockpit HTML restored; AIO-only files removed."
  exit 0
fi
[[ "$MODE" == --check || "$MODE" == --apply ]] || { usage;exit 2; }
[[ "$MODE" != --apply || "$EUID" == 0 ]] || stop "Apply requires sudo"
command -v git >/dev/null || stop "Git is required"
git -C "$ROOT" cat-file -e "$BASE^{commit}" 2>/dev/null || stop "Original baseline commit not found; use a full clone"
[[ -f "$FRONT/index.html" && ! -L "$FRONT/index.html" ]] || stop "Original installed HTML unavailable"
[[ -f "$HELPERS/cockpit-minecraft-helper" && ! -L "$HELPERS/cockpit-minecraft-helper" ]] || stop "Original backend missing"
TMP="$(mktemp)"
trap 'rm -f "$TMP"' EXIT
git -C "$ROOT" show "$BASE:cockpit/minecraft-manager/index.html" > "$TMP"
cmp -s "$TMP" "$FRONT/index.html" || stop "Installed HTML differs from exact portable preview; preserve custom changes"
git -C "$ROOT" show "$BASE:backend/cockpit-minecraft-helper" > "$TMP"
cmp -s "$TMP" "$HELPERS/cockpit-minecraft-helper" || stop "Installed backend differs from portable baseline"
for p in "$FRONT/admin-aio-public.js" "$FRONT/minecraft-ambient-theme.css" "$HELPERS/cockpit-minecraft-admin-aio";do
  [[ ! -e "$p" && ! -L "$p" ]] || stop "New AIO file already exists: $p"
done
python3 - "$ROOT" <<'PY'
import ast,pathlib,sys
p=pathlib.Path(sys.argv[1])/'backend'/'cockpit-minecraft-admin-aio'
ast.parse(p.read_text(encoding='utf-8'),filename=str(p))
print('PASS: Admin AIO Python syntax')
PY
if command -v node >/dev/null;then node --check "$ROOT/cockpit/minecraft-manager/admin-aio-public.js";fi
if [[ "$MODE" == --check ]];then echo "READY: no changes made. Exact public preview baseline verified.";exit 0;fi
mkdir -p /var/backups
BACKUP="$(mktemp -d /var/backups/cockpit-admin-aio-XXXXXXXXXX)"
chmod 0700 "$BACKUP"
cp -a "$FRONT/index.html" "$BACKUP/index.html"
printf 'public-aio-upgrade\n' > "$BACKUP/install-marker"
chmod 0600 "$BACKUP/install-marker"
ok=0
recover(){
  if [[ "$ok" != 1 ]];then
    cp -a "$BACKUP/index.html" "$FRONT/index.html"
    rm -f "$FRONT/admin-aio-public.js" "$FRONT/minecraft-ambient-theme.css" "$HELPERS/cockpit-minecraft-admin-aio"
    echo "Upgrade failed; previous HTML restored from $BACKUP" >&2
  fi
}
trap recover EXIT
install -o root -g root -m 0644 "$ROOT/cockpit/minecraft-manager/admin-aio-public.js" "$FRONT/admin-aio-public.js"
install -o root -g root -m 0644 "$ROOT/cockpit/minecraft-manager/minecraft-ambient-theme.css" "$FRONT/minecraft-ambient-theme.css"
install -o root -g root -m 0755 "$ROOT/backend/cockpit-minecraft-admin-aio" "$HELPERS/cockpit-minecraft-admin-aio"
install -o root -g root -m 0644 "$ROOT/cockpit/minecraft-manager/index.html" "$FRONT/index.html"
cmp -s "$FRONT/index.html" "$ROOT/cockpit/minecraft-manager/index.html" || stop "Installed HTML verification failed"
cmp -s "$HELPERS/cockpit-minecraft-admin-aio" "$ROOT/backend/cockpit-minecraft-admin-aio" || stop "Installed backend verification failed"
ok=1
trap - EXIT
echo "INSTALLED: Public Admin AIO. Backup: $BACKUP"
echo "No Minecraft server, world, plugin database, systemd unit, or firewall was modified."
echo "Rollback: sudo bash upgrade-aio.sh --rollback $BACKUP"
