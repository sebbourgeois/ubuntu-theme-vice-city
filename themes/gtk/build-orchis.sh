#!/usr/bin/env bash
# build-orchis.sh — build the "ViceCity" GTK3 + GNOME Shell theme from the vendored
# Orchis release, recoloured from themes/palette.json.
#
# Foundation : Orchis-theme by vinceliuice (GPL-3.0), tag 2026-07-07 ("Fixed gnome 50 issues")
#              https://github.com/vinceliuice/Orchis-theme
# Output     : ~/.local/share/themes/ViceCity-Pink-Dark (+ -Compact variant not built)
# Never used : --libadwaita/-l (would delete & replace ~/.config/gtk-4.0)
#              --tweaks dock   (would sudo-edit Ubuntu Dock's system stylesheet)
#
# Usage: build-orchis.sh [--dry-run]
set -Eeuo pipefail
source "$(dirname "$(readlink -f "$0")")/../../scripts/lib.sh"
parse_common_flags "$@"
need sassc tar sha256sum python3

TAG="2026-07-07"
VENDOR="$VCD_ROOT/themes/gtk/vendor"
TARBALL="$VENDOR/Orchis-theme-$TAG.tar.gz"
URL="https://api.github.com/repos/vinceliuice/Orchis-theme/tarball/$TAG"
DEST="${XDG_DATA_HOME:-$HOME/.local/share}/themes"
NAME="ViceCity"

if [[ ! -f "$TARBALL" ]]; then
  log "Downloading Orchis $TAG"
  run mkdir -p "$VENDOR"
  run curl -fsSL --max-time 120 -o "$TARBALL" "$URL"
fi
log "Verifying Orchis tarball checksum"
(cd "$VENDOR" && sha256sum -c SHA256SUMS) || die "checksum mismatch for $TARBALL"

BUILD="$(mktemp -d "${TMPDIR:-/tmp}/vcd-orchis.XXXXXX")"
trap 'rm -rf "$BUILD"' EXIT
tar -xzf "$TARBALL" -C "$BUILD" --strip-components=1
SASS="$BUILD/src/_sass"

P() { palette "$1"; }
BG=$(P bg); BG_ALT=$(P bg_alt); SURF=$(P surface); BORDER=$(P border)
PINK=$(P pink); LAV=$(P lavender); CYAN=$(P cyan); PEACH=$(P peach); MINT=$(P mint); RED=$(P red); FG=$(P fg)

log "Recolouring Orchis sources from palette.json"
# Accent / status colours (dark variants use *-light, light variants *-dark; we set both)
sed -i -E \
  -e "s/^\\\$pink-(light|dark):.*/\$pink-\1: $PINK;/" \
  -e "s/^\\\$purple-(light|dark):.*/\$purple-\1: $LAV;/" \
  -e "s/^\\\$red-(light|dark):.*/\$red-\1: $RED;/" \
  -e "s/^\\\$blue-(light|dark):.*/\$blue-\1: $CYAN;/" \
  -e "s/^\\\$teal-(light|dark):.*/\$teal-\1: $MINT;/" \
  -e "s/^\\\$sea-(light|dark):.*/\$sea-\1: $MINT;/" \
  -e "s/^\\\$green-(light|dark):.*/\$green-\1: $MINT;/" \
  -e "s/^\\\$yellow-(light|dark):.*/\$yellow-\1: $PEACH;/" \
  -e "s/^\\\$orange-(light|dark):.*/\$orange-\1: $PEACH;/" \
  -e "s/^\\\$button-close:.*/\$button-close: $RED;/" \
  -e "s/^\\\$button-max:.*/\$button-max: $MINT;/" \
  -e "s/^\\\$button-min:.*/\$button-min: $PEACH;/" \
  "$SASS/_color-palette-default.scss"
# Dark neutrals -> midnight/plum/purple ramp (e=window bg, f=alt, g=views/headerbar, h=cards)
sed -i -E \
  -e "s/^\\\$grey-950:.*/\$grey-950: #08060C;/" \
  -e "s/^\\\$grey-900:.*/\$grey-900: #0C0A12;/" \
  -e "s/^\\\$grey-850:.*/\$grey-850: $BG;/" \
  -e "s/^\\\$grey-800:.*/\$grey-800: $BG_ALT;/" \
  -e "s/^\\\$grey-750:.*/\$grey-750: #211B2D;/" \
  -e "s/^\\\$grey-700:.*/\$grey-700: $SURF;/" \
  -e "s/^\\\$grey-650:.*/\$grey-650: $BORDER;/" \
  -e "s/^\\\$grey-600:.*/\$grey-600: #4A3F5C;/" \
  "$SASS/_color-palette-default.scss"
# Text on dark surfaces: soft white instead of pure white
sed -i -E \
  -e "s/@return white;/@return $FG;/" \
  -e "s/rgba\(white, (0\.[0-9]+)\); \}/rgba($FG, \1); }/" \
  "$SASS/_colors.scss"
# GNOME Shell panel/overview tint: midnight instead of black
sed -i -E "s/^\\\$shell: (.*)rgba\(black, 0\.65\)/\$shell: \1rgba($BG, 0.82)/" "$SASS/_colors.scss"

grep -q "$PINK" "$SASS/_color-palette-default.scss" || die "palette patch did not apply (Orchis sources changed?)"
grep -q "rgba($BG, 0.82)" "$SASS/_colors.scss" || warn "shell tint patch did not apply; panel keeps Orchis default"

log "Building ViceCity-Pink-Dark into $DEST"
run mkdir -p "$DEST"
if [[ "$DRY_RUN" == 1 ]]; then
  info "dry-run: would run Orchis install.sh -d $DEST -n $NAME -t pink -c dark -s standard --tweaks primary submenu compact --round 12px"
  exit 0
fi
# Run the vendored installer via an absolute path, from a neutral working directory.
(cd "$BUILD" && bash "$BUILD/install.sh" -d "$DEST" -n "$NAME" -t pink -c dark -s standard \
   --tweaks primary submenu compact --round 12px) | sed 's/^/    /'

[[ -f "$DEST/$NAME-Pink-Dark/gnome-shell/gnome-shell.css" ]] || die "build did not produce a GNOME Shell theme"

# Ubuntu keeps Yaru's Shell stylesheet underneath user themes, and Yaru forces the top bar to
# #131313 with !important. Append palette-driven overrides that win (also !important).
log "Appending Ubuntu/Yaru override block"
cat >> "$DEST/$NAME-Pink-Dark/gnome-shell/gnome-shell.css" <<CSS

/* ---- Vice City After Dark: overrides for Ubuntu's Yaru !important rules ---- */
#panel { background-color: rgba($(python3 -I -c "h='$BG'.lstrip('#'); print(', '.join(str(int(h[i:i+2],16)) for i in (0,2,4)))"), 0.82) !important; }
#panel:overview { background-color: transparent !important; }
#panel .panel-button#panelActivities .workspace-dot { background-color: $FG !important; }
#panel .panel-button#panelActivities .workspace-dot:active { background-color: $PINK !important; }
#panel .system-status-icon { color: $FG !important; }
CSS
[[ -f "$DEST/$NAME-Pink-Dark/gtk-3.0/gtk.css" ]] || die "build did not produce a GTK3 theme"
grep -qi "${PINK#\#}" "$DEST/$NAME-Pink-Dark/gtk-3.0/gtk.css" || warn "accent colour not found in compiled GTK3 css"
ok "Built $DEST/$NAME-Pink-Dark"
