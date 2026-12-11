#!/usr/bin/env bash
# backup.sh — snapshot the current desktop state into backups/<timestamp>/.
# Never overwrites an existing backup. Contains no secrets: only GNOME settings,
# Bash rc files, terminal profiles and theme/app config files.
#
# Usage: backup.sh [--dry-run] [--label NAME]
set -Eeuo pipefail
source "$(dirname "$(readlink -f "$0")")/lib.sh"
parse_common_flags "$@"
LABEL=""
while [[ $# -gt 0 ]]; do case "$1" in --label) LABEL="-${2//[^a-zA-Z0-9_-]/}"; shift 2 ;; *) shift ;; esac; done

need dconf gsettings gnome-extensions dpkg-query
TS="$(date +%Y%m%d-%H%M%S)$LABEL"
DEST="$VCD_ROOT/backups/$TS"
[[ -e "$DEST" ]] && die "backup $DEST already exists"
log "Backing up desktop state to $DEST"
if [[ "$DRY_RUN" == 1 ]]; then info "dry-run: would write dconf dump, extension list, rc files, configs, package list"; exit 0; fi

mkdir -p "$DEST"/{files,info}
umask 077

# 1. Full dconf dump (GNOME + app settings). dconf holds no keyring secrets.
dconf dump / > "$DEST/dconf-full.ini"
for p in /org/gnome/desktop/interface/ /org/gnome/desktop/background/ /org/gnome/desktop/screensaver/ \
         /org/gnome/desktop/wm/ /org/gnome/shell/ /org/gnome/Ptyxis/ /org/gnome/settings-daemon/plugins/media-keys/ \
         /org/gnome/mutter/; do
  f="$DEST/info/dconf-$(echo "$p" | tr '/' '_' | sed 's/^_//;s/_$//').ini"
  dconf dump "$p" > "$f"
done

# 2. Extensions
gnome-extensions list --details > "$DEST/info/extensions-details.txt" 2>&1 || true
gsettings get org.gnome.shell enabled-extensions  > "$DEST/info/enabled-extensions.txt"
gsettings get org.gnome.shell disabled-extensions > "$DEST/info/disabled-extensions.txt"
ls -1 "$HOME/.local/share/gnome-shell/extensions" > "$DEST/info/user-extension-dirs.txt" 2>/dev/null || true

# 3. Files (copied with parents, only if they exist)
FILES=(
  .bashrc .profile .bash_profile .bash_aliases .bash_logout .inputrc
  .config/gtk-3.0/gtk.css .config/gtk-3.0/settings.ini .config/gtk-4.0/gtk.css .config/gtk-4.0/settings.ini
  .config/starship.toml .config/bat/config .config/btop/btop.conf .config/fastfetch/config.jsonc
  .config/monitors.xml .config/Code/User/settings.json .config/fontconfig/fonts.conf
)
for f in "${FILES[@]}"; do
  [[ -e "$HOME/$f" ]] && cp -a --parents "$HOME/$f" "$DEST/files/" 2>/dev/null && echo "$f" >> "$DEST/info/files-saved.txt"
done
[[ -d "$HOME/.local/share/org.gnome.Ptyxis" ]] && cp -a --parents "$HOME/.local/share/org.gnome.Ptyxis" "$DEST/files/"
[[ -d "$HOME/.local/share/backgrounds" ]] && ls -la "$HOME/.local/share/backgrounds" > "$DEST/info/backgrounds-listing.txt"
for d in .themes .icons .local/share/themes .local/share/icons; do
  [[ -d "$HOME/$d" ]] && ls -1 "$HOME/$d" > "$DEST/info/$(echo "$d" | tr '/.' '__').txt"
done

# 4. Packages and environment facts (no env var VALUES are stored)
dpkg-query -W -f='${binary:Package}\t${Version}\n' > "$DEST/info/dpkg-packages.tsv"
snap list > "$DEST/info/snaps.txt" 2>/dev/null || true
command -v flatpak >/dev/null && flatpak list --app > "$DEST/info/flatpaks.txt" 2>/dev/null || true
{
  echo "date: $(date -Is)"; echo "host-os: $(. /etc/os-release; echo "$PRETTY_NAME")"
  echo "gnome-shell: $(gnome-shell --version 2>/dev/null)"; echo "login-shell: $(getent passwd "$USER" | cut -d: -f7)"
  echo "aliases:"; bash -ic 'alias' 2>/dev/null | sed 's/^/  /'
  echo "env-var-names:"; bash -ic 'compgen -e' 2>/dev/null | sort | sed 's/^/  /'
} > "$DEST/info/environment.txt"

# 4b. Background services and autostart entries (for "no new services" verification)
systemctl --user list-unit-files --state=enabled --no-legend 2>/dev/null | awk '{print $1}' | sort > "$DEST/info/user-units-enabled.txt" || true
systemctl --user list-units --type=service --state=running --no-legend 2>/dev/null | awk '{print $1}' | sort > "$DEST/info/user-services-running.txt" || true
ls -1 "$HOME/.config/autostart" 2>/dev/null | sort > "$DEST/info/autostart.txt" || true

# 5. Fonts / scaling / wallpaper summary (human readable)
{
  for k in gtk-theme icon-theme cursor-theme cursor-size color-scheme accent-color font-name document-font-name \
           monospace-font-name font-antialiasing font-hinting font-rgba-order text-scaling-factor enable-animations; do
    printf 'interface.%s = %s\n' "$k" "$(gsettings get org.gnome.desktop.interface "$k")"
  done
  printf 'background.picture-uri = %s\n' "$(gsettings get org.gnome.desktop.background picture-uri)"
  printf 'background.picture-uri-dark = %s\n' "$(gsettings get org.gnome.desktop.background picture-uri-dark)"
  printf 'screensaver.picture-uri = %s\n' "$(gsettings get org.gnome.desktop.screensaver picture-uri)"
  printf 'favorite-apps = %s\n' "$(gsettings get org.gnome.shell favorite-apps)"
} > "$DEST/info/summary.txt"

ln -sfn "$TS" "$VCD_ROOT/backups/latest"
[[ -e "$VCD_ROOT/backups/original" ]] || ln -s "$TS" "$VCD_ROOT/backups/original"
ok "Backup complete: $DEST"
ok "'backups/original' -> $(readlink "$VCD_ROOT/backups/original") (first-ever backup, used by restore.sh by default)"
