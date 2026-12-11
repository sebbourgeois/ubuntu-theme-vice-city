#!/usr/bin/env bash
# install-nerd-font.sh — install JetBrains Mono Nerd Font (pinned, checksum-verified) for the user.
# Only the "JetBrainsMonoNerdFont-*" static TTFs are installed (no Propo/Mono duplicates),
# into ~/.local/share/fonts/JetBrainsMonoNerdFont/. Remove that folder to uninstall.
set -Eeuo pipefail
source "$(dirname "$(readlink -f "$0")")/../scripts/lib.sh"
parse_common_flags "$@"
need curl tar sha256sum fc-cache

VERSION="v3.5.1"
SHA256="04d5e8f903693f9dd13e16f867e994834e681eb3c72c0d337a770dcda09010cf"   # from the GitHub release asset digest
URL="https://github.com/ryanoasis/nerd-fonts/releases/download/$VERSION/JetBrainsMono.tar.xz"
DEST="${XDG_DATA_HOME:-$HOME/.local/share}/fonts/JetBrainsMonoNerdFont"
STAMP="$DEST/.version"

if [[ -f "$STAMP" && "$(cat "$STAMP")" == "$VERSION" ]]; then ok "JetBrains Mono Nerd Font $VERSION already installed"; exit 0; fi
log "Installing JetBrains Mono Nerd Font $VERSION to $DEST"
[[ "$DRY_RUN" == 1 ]] && { info "dry-run: would download $URL, verify sha256, extract TTFs"; exit 0; }

TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
curl -fsSL --max-time 180 -o "$TMP/f.tar.xz" "$URL"
echo "$SHA256  $TMP/f.tar.xz" | sha256sum -c --quiet - || die "checksum mismatch — refusing to install"
mkdir -p "$TMP/x" && tar -xJf "$TMP/f.tar.xz" -C "$TMP/x"
mkdir -p "$DEST"
find "$DEST" -maxdepth 1 -name '*.ttf' -delete
find "$TMP/x" -maxdepth 1 -name 'JetBrainsMonoNerdFont-*.ttf' -exec cp {} "$DEST/" \;
cp "$TMP/x/LICENSE"* "$DEST/" 2>/dev/null || true
echo "$VERSION" > "$STAMP"
fc-cache -f "$DEST" >/dev/null
fc-list : family | grep -q 'JetBrainsMono Nerd Font' || die "font not visible to fontconfig"
ok "Installed $(find "$DEST" -name '*.ttf' | wc -l) font files"
