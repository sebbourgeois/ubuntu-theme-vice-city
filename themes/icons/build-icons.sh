#!/usr/bin/env bash
# build-icons.sh — create the user-level "Papirus-ViceCity" icon theme.
#
# Inherits Papirus-Dark (apt: papirus-icon-theme) and only redirects folder icons to
# Papirus' own colour variant (default: violet), using symlinks into /usr/share/icons/Papirus.
# Equivalent to papirus-folders, but without sudo and without touching system files.
#
# Usage: build-icons.sh [--dry-run] [--color violet|magenta|pink|indigo|...]
set -Eeuo pipefail
source "$(dirname "$(readlink -f "$0")")/../../scripts/lib.sh"
parse_common_flags "$@"
COLOR=violet
while [[ $# -gt 0 ]]; do case "$1" in --color) COLOR="$2"; shift 2 ;; *) shift ;; esac; done

SRC=/usr/share/icons/Papirus
DEST="${XDG_DATA_HOME:-$HOME/.local/share}/icons/Papirus-ViceCity"
[[ -d "$SRC" && -d /usr/share/icons/Papirus-Dark ]] || die "papirus-icon-theme is not installed"
[[ -e "$SRC/48x48/places/folder-$COLOR.svg" ]] || die "Papirus has no '$COLOR' folder variant"

log "Building $DEST (folders: $COLOR)"
if [[ "$DRY_RUN" == 1 ]]; then info "dry-run: would (re)create $DEST with folder symlinks"; exit 0; fi

rm -rf "$DEST.tmp"; mkdir -p "$DEST.tmp"
count=0
for dir in "$SRC"/*/places; do
  size="$(basename "$(dirname "$dir")")"
  mkdir -p "$DEST.tmp/$size/places"
  while IFS= read -r -d '' link; do
    name="$(basename "$link")"; target="$(readlink "$link")"
    case "$target" in
      folder-blue*|user-blue*) ;;
      *) continue ;;
    esac
    new="${target/-blue/-$COLOR}"
    [[ -e "$dir/$new" ]] || continue
    ln -s "$dir/$new" "$DEST.tmp/$size/places/$name"
    count=$((count+1))
  done < <(find "$dir" -maxdepth 1 -type l -print0)
done

# index.theme: same directory layout as Papirus-Dark, inherit from it.
sed -e 's/^Name=.*/Name=Papirus-ViceCity/' \
    -e 's/^Comment=.*/Comment=Papirus-Dark with Vice City After Dark folder colours/' \
    -e 's/^Inherits=.*/Inherits=Papirus-Dark,breeze-dark,hicolor/' \
    /usr/share/icons/Papirus-Dark/index.theme > "$DEST.tmp/index.theme"
grep -q '^Inherits=' "$DEST.tmp/index.theme" || sed -i '/^\[Icon Theme\]/a Inherits=Papirus-Dark,breeze-dark,hicolor' "$DEST.tmp/index.theme"

rm -rf "$DEST"; mv "$DEST.tmp" "$DEST"
gtk-update-icon-cache -q -f -t "$DEST" 2>/dev/null || true
ok "Papirus-ViceCity built ($count folder icons redirected to $COLOR)"
