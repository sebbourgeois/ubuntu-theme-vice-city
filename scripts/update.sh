#!/usr/bin/env bash
# update.sh — check upstream components for updates and (optionally) apply them safely.
#
# Usage: update.sh [--apply] [--dry-run]
#   (default)  report only: what is pinned, what is available, GNOME compatibility
#   --apply    download newer extension releases that list the running GNOME version,
#              verify & record their SHA-256, install them, and rebuild generated configs/theme.
#
# Never bumps Orchis or the Nerd Font automatically: those pins live in
# themes/gtk/build-orchis.sh (TAG + vendor/SHA256SUMS) and fonts/install-nerd-font.sh (VERSION + SHA256).
# apt packages (starship, eza, papirus, ...) are updated by normal system updates.
set -Eeuo pipefail
source "$(dirname "$(readlink -f "$0")")/lib.sh"
parse_common_flags "$@"
APPLY=0; for a in "$@"; do [[ "$a" == --apply ]] && APPLY=1; done
need curl python3 gnome-extensions

MAJOR="$(gnome-shell --version | awk '{print $3}' | cut -d. -f1)"
CACHE="$VCD_ROOT/configs/extensions/cache"
EXTS=("blur-my-shell@aunetx" "Vitals@CoreCoding.com")
ego() { curl -fsS --max-time 20 "https://extensions.gnome.org/extension-info/?uuid=$1&shell_version=$MAJOR"; }

log "GNOME Shell $MAJOR — extension compatibility"
for uuid in "${EXTS[@]}"; do
  meta="$HOME/.local/share/gnome-shell/extensions/$uuid/metadata.json"
  inst=$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["version"])' "$meta" 2>/dev/null || echo none)
  if ! j="$(ego "$uuid")"; then warn "$uuid: no release for GNOME $MAJOR on extensions.gnome.org — keep current, or disable before upgrading GNOME"; continue; fi
  read -r avail dl < <(python3 -I -c 'import json,sys; d=json.loads(sys.argv[1]); print(d["version"], d["download_url"])' "$j")
  if [[ "$inst" == "$avail" ]]; then ok "$uuid v$inst (latest for GNOME $MAJOR)"; continue; fi
  info "$uuid: installed v$inst, available v$avail"
  if [[ "$APPLY" == 1 ]]; then
    zip="$CACHE/$uuid.v$avail.zip"
    run curl -fsSL --max-time 60 -o "$zip" "https://extensions.gnome.org$dl"
    if [[ "$DRY_RUN" != 1 ]]; then
      unzip -p "$zip" metadata.json | python3 -I -c 'import json,sys; m=json.load(sys.stdin); sys.exit(0 if sys.argv[1] in m["shell-version"] else 1)' "$MAJOR" \
        || die "$uuid v$avail metadata does not list GNOME $MAJOR"
      (cd "$CACHE" && sha256sum "$(basename "$zip")" >> SHA256SUMS)
      sed -i "s/\"$uuid|[0-9]*\"/\"$uuid|$avail\"/" "$VCD_ROOT/scripts/install.sh"
    fi
    run gnome-extensions install --force "$zip"
    ok "$uuid updated to v$avail (active after next log-in)"
  fi
done

log "Pinned upstream sources"
tag=$(grep -oP '^TAG="\K[^"]+' "$VCD_ROOT/themes/gtk/build-orchis.sh")
latest=$(curl -fsS --max-time 20 https://api.github.com/repos/vinceliuice/Orchis-theme/releases/latest | python3 -I -c 'import json,sys; print(json.load(sys.stdin)["tag_name"])' 2>/dev/null || echo "?")
[[ "$tag" == "$latest" ]] && ok "Orchis $tag (latest)" || info "Orchis pinned $tag, latest $latest — to bump: edit TAG, delete the vendored tarball, update vendor/SHA256SUMS after reviewing, rerun install.sh --only theme"
nf=$(grep -oP '^VERSION="\K[^"]+' "$VCD_ROOT/fonts/install-nerd-font.sh")
nfl=$(curl -fsS --max-time 20 https://api.github.com/repos/ryanoasis/nerd-fonts/releases/latest | python3 -I -c 'import json,sys; print(json.load(sys.stdin)["tag_name"])' 2>/dev/null || echo "?")
[[ "$nf" == "$nfl" ]] && ok "Nerd Fonts $nf (latest)" || info "Nerd Fonts pinned $nf, latest $nfl — bump VERSION and SHA256 in fonts/install-nerd-font.sh"

log "apt packages"
apt list --upgradable 2>/dev/null | grep -E '^(starship|eza|bat|fd-find|fzf|zoxide|ripgrep|fastfetch|tealdeer|papirus-icon-theme|bibata-cursor-theme|fonts-inter-variable|fonts-jetbrains-mono|gnome-shell)/' \
  | sed 's/^/    /' || ok "no pending upgrades for managed packages (per local apt cache)"

if [[ "$APPLY" == 1 ]]; then
  log "Regenerating configs and rebuilding the theme"
  run python3 -I "$VCD_ROOT/scripts/generate.py"
  run "$VCD_ROOT/scripts/install.sh" --only generate,theme,icons,appearance,apps --no-backup
  run rm -f "${XDG_CACHE_HOME:-$HOME/.cache}/vice-city/"*.bash   # refresh cached starship/fzf/zoxide init
fi
ok "Update check complete. Run scripts/verify.sh afterwards."
