#!/usr/bin/env bash
# restore.sh — roll back Vice City After Dark to a timestamped backup.
#
# Usage: restore.sh [--dry-run] [--backup NAME|original|latest] [--purge] [--list]
#
#   --backup  which snapshot to restore (default: the newest "*-pre-install" backup,
#             i.e. the state right before install.sh last ran). "original" = very first backup.
#   --purge   also delete the theme, icon theme, Nerd Font, extensions and prepared wallpapers
#             this project installed under ~/.local/share (default: keep them, just unused).
#   --list    list available backups and exit.
#
# What is restored: only the settings and files this project manages (listed below), so
# unrelated changes you made after installing are kept. Packages are NEVER removed;
# the script prints the apt command if you want to remove the ones install.sh added.
set -Eeuo pipefail
source "$(dirname "$(readlink -f "$0")")/lib.sh"
parse_common_flags "$@"
BACKUP=""; PURGE=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --backup) BACKUP="$2"; shift 2 ;; --purge) PURGE=1; shift ;;
    --list) ls -1 "$VCD_ROOT/backups" | grep -vE '^(latest|original)$'; echo "original -> $(readlink "$VCD_ROOT/backups/original" 2>/dev/null)"; exit 0 ;;
    -h|--help) sed -n '2,16p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;; *) shift ;;
  esac
done
need dconf python3

if [[ -z "$BACKUP" ]]; then
  BACKUP="$(ls -1d "$VCD_ROOT"/backups/*-pre-install 2>/dev/null | sort | tail -1 | xargs -r basename)"
  [[ -n "$BACKUP" ]] || BACKUP=original
fi
SRC="$VCD_ROOT/backups/$BACKUP"; [[ -L "$SRC" ]] && SRC="$VCD_ROOT/backups/$(readlink "$SRC")"
[[ -f "$SRC/dconf-full.ini" ]] || die "backup not found: $SRC"
log "Restoring from $SRC"

# Safety net: snapshot the current state first (so a restore can itself be undone).
if [[ "$DRY_RUN" != 1 ]]; then "$VCD_ROOT/scripts/backup.sh" --label pre-restore >/dev/null; info "current state saved (pre-restore backup)"; fi

# ---- 1. dconf keys managed by this project ---------------------------------------------
MANAGED=(
  /org/gnome/desktop/interface/{color-scheme,accent-color,gtk-theme,icon-theme,cursor-theme,cursor-size,font-name,document-font-name,monospace-font-name,font-antialiasing,font-hinting}
  /org/gnome/desktop/wm/preferences/titlebar-font
  /org/gnome/desktop/background/{picture-uri,picture-uri-dark,picture-options,primary-color}
  /org/gnome/desktop/screensaver/{picture-uri,picture-options}
  /org/gnome/shell/enabled-extensions
  /org/gnome/shell/extensions/user-theme/name
  /org/gnome/shell/extensions/dash-to-dock/{dock-position,extend-height,dash-max-icon-size,autohide,intellihide,intellihide-mode,transparency-mode,custom-background-color,background-color,background-opacity,apply-glossy-effect,running-indicator-style,custom-theme-customize-running-dots,custom-theme-running-dots-color,custom-theme-running-dots-border-color,custom-theme-running-dots-border-width,animation-time}
  /org/gnome/shell/extensions/tiling-assistant/{window-gap,single-screen-gap,maximize-with-gap}
  /org/gnome/Ptyxis/{profile-uuids,default-profile-uuid,use-system-font,font-name,cursor-shape}
)
# backup_value KEY -> prints the value from the backup dump, or nothing if unset there
backup_value() {
  python3 -I - "$SRC/dconf-full.ini" "$1" <<'PY'
import sys
ini, key = sys.argv[1], sys.argv[2]
path, name = key.rsplit("/", 1)
section = path.strip("/")
cur = None
for line in open(ini, encoding="utf-8"):
    line = line.rstrip("\n")
    if line.startswith("[") and line.endswith("]"):
        cur = line[1:-1].strip("/")
        continue
    if cur == section and line.startswith(name + "="):
        print(line[len(name) + 1:]); break
PY
}
for k in "${MANAGED[@]}"; do
  v="$(backup_value "$k")"
  if [[ -n "$v" ]]; then dset "$k" "$v"
  elif [[ -n "$(dconf read "$k")" ]]; then info "dconf reset $k (was unset in backup)"; run dconf reset "$k"; fi
done
# Palettes of pre-existing Ptyxis profiles (install.sh points them at the Vice City palette)
while IFS= read -r sec; do
  u="${sec#\[org/gnome/Ptyxis/Profiles/}"; u="${u%]}"
  [[ "$u" == 7a1ce0c17ade4f7e9f00d7a2c1717a6e ]] && continue
  k="/org/gnome/Ptyxis/Profiles/$u/palette"; v="$(backup_value "$k")"
  if [[ -n "$v" ]]; then dset "$k" "$v"; else dconf reset "$k"; fi
done < <(grep -E '^\[org/gnome/Ptyxis/Profiles/[0-9a-f]+\]$' "$SRC/dconf-full.ini")

# Settings written for our own extensions / profile: remove entirely
for d in /org/gnome/shell/extensions/blur-my-shell/ /org/gnome/shell/extensions/vitals/ /org/gnome/Ptyxis/Profiles/7a1ce0c17ade4f7e9f00d7a2c1717a6e/; do
  sec="${d#/}"; sec="${sec%/}"
  if [[ -n "$(dconf list "$d" 2>/dev/null)" ]] && ! grep -qxF "[$sec]" "$SRC/dconf-full.ini"; then
    info "dconf reset -f $d"; run dconf reset -f "$d"
  fi
done

# ---- 2. ~/.bashrc: remove our line and its comment ------------------------------------------
if grep -q '# vice-city-desktop$' "$HOME/.bashrc" 2>/dev/null; then
  info "removing Vice City line from ~/.bashrc (copy saved as ~/.bashrc.vcd-restore-bak)"
  run cp -a "$HOME/.bashrc" "$HOME/.bashrc.vcd-restore-bak"
  run sed -i -e '/^# Vice City After Dark (prompt, fzf, zoxide, optional aliases)/d' -e '/# vice-city-desktop$/d' "$HOME/.bashrc"
fi

# ---- 3. files installed by this project -----------------------------------------------------
restore_file() {  # restore *.vcd-orig if present, else remove our file
  local f="$1"
  if [[ -f "$f.vcd-orig" ]]; then info "restoring $f from .vcd-orig"; run mv -f "$f.vcd-orig" "$f"
  elif [[ -f "$f" ]] && grep -q 'Vice City After Dark' "$f"; then info "removing $f"; run rm -f "$f"; fi
}
restore_file "$HOME/.config/gtk-4.0/gtk.css"
restore_file "$HOME/.config/fontconfig/conf.d/60-vice-city-terminal.conf"
restore_file "$HOME/.config/fastfetch/config.jsonc"
restore_file "$HOME/.config/btop/themes/vice-city.theme"
restore_file "$HOME/.local/share/org.gnome.Ptyxis/palettes/ViceCityAfterDark.palette"
if [[ -f "$HOME/.config/btop/btop.conf.vcd-orig" ]]; then info "restoring btop.conf"; run mv -f "$HOME/.config/btop/btop.conf.vcd-orig" "$HOME/.config/btop/btop.conf"
elif [[ -f "$HOME/.config/btop/btop.conf" && ! -f "$VCD_ROOT/backups/original/files$HOME/.config/btop/btop.conf" ]]; then
  info "removing btop.conf created by install.sh (btop recreates defaults)"; run rm -f "$HOME/.config/btop/btop.conf"
fi

# ---- 4. optional purge of installed assets ---------------------------------------------------
if [[ "$PURGE" == 1 ]]; then
  D="${XDG_DATA_HOME:-$HOME/.local/share}"
  for p in "$D/themes/ViceCity-Pink-Dark" "$D/themes/ViceCity-Pink-Dark-hdpi" "$D/themes/ViceCity-Pink-Dark-xhdpi" \
           "$D/icons/Papirus-ViceCity" "$D/fonts/JetBrainsMonoNerdFont" "$D/backgrounds/vice-city" \
           "$D/gnome-shell/extensions/blur-my-shell@aunetx" "$D/gnome-shell/extensions/Vitals@CoreCoding.com" \
           "${XDG_CACHE_HOME:-$HOME/.cache}/vice-city"; do
    [[ -e "$p" ]] && { info "removing $p"; run rm -rf "$p"; }
  done
  run fc-cache -f >/dev/null 2>&1 || true
fi

# ---- 5. packages: report only ---------------------------------------------------------------
if [[ -f "$SRC/info/dpkg-packages.tsv" ]]; then
  added=$(LC_ALL=C comm -13 <(cut -f1 "$VCD_ROOT/backups/original/info/dpkg-packages.tsv" | LC_ALL=C sort) \
                   <(dpkg-query -W -f='${binary:Package}\n' | LC_ALL=C sort) | grep -E '^(gnome-tweaks|gnome-shell-extension-manager|fonts-inter-variable|fonts-jetbrains-mono|papirus-icon-theme|bibata-cursor-theme|starship|eza|bat|fd-find|fzf|zoxide|ripgrep|fastfetch|tealdeer|sassc|libvips-tools|gir1.2-gtop-2.0)$' || true)
  if [[ -n "$added" ]]; then
    warn "packages installed by this project were kept. To remove them manually:"
    echo "    sudo apt remove $(echo $added)"
  fi
fi
ok "Restore complete. Log out and back in to fully unload GNOME Shell extensions and the Shell theme."
