#!/usr/bin/env bash
# install.sh — install and apply Vice City After Dark.
#
# Usage: install.sh [--dry-run] [--only STEP[,STEP...]] [--skip STEP[,...]] [--no-backup]
#
# Steps (run in this order):
#   preflight  check Ubuntu/GNOME versions and required commands
#   packages   apt-install missing packages (sudo; only if something is missing)
#   backup     timestamped snapshot via backup.sh (skipped with --no-backup)
#   generate   render configs from themes/palette.json
#   fonts      JetBrains Mono Nerd Font (pinned, checksum-verified, user-level)
#   theme      build ViceCity-Pink-Dark (Orchis foundation) into ~/.local/share/themes
#   icons      build Papirus-ViceCity into ~/.local/share/icons
#   extensions install pinned Blur my Shell + Vitals, enable with User Themes
#   appearance gsettings: themes, fonts, cursor, accent, GTK4 overrides
#   shell      dock, blur, vitals, tiling gaps
#   terminal   Ptyxis profile + palette, Bash integration line in ~/.bashrc
#   apps       fastfetch, btop, tealdeer cache
#   wallpaper  prepare wallpapers and apply the day/night schedule
#
# Idempotent: every step checks current state and only changes what differs.
# Nothing here removes packages, modifies system files, or restarts the session.
set -Eeuo pipefail
source "$(dirname "$(readlink -f "$0")")/lib.sh"
parse_common_flags "$@"
ONLY=""; SKIP=""; NO_BACKUP=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --only) ONLY="$2"; shift 2 ;; --skip) SKIP="$2"; shift 2 ;; --no-backup) NO_BACKUP=1; shift ;;
    -h|--help) sed -n '2,22p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;; *) shift ;;
  esac
done
want() { [[ ",$SKIP," != *",$1,"* ]] && { [[ -z "$ONLY" ]] || [[ ",$ONLY," == *",$1,"* ]]; }; }
trap 'warn "install.sh failed at line $LINENO (step: ${STEP:-?}). Nothing after this point was applied."' ERR

PACKAGES=(gnome-tweaks gnome-shell-extension-manager gnome-shell-extension-user-theme fonts-inter-variable
          fonts-jetbrains-mono papirus-icon-theme bibata-cursor-theme starship eza bat fd-find fzf zoxide
          ripgrep fastfetch tealdeer sassc libvips-tools gir1.2-gtop-2.0)
EXT_DIR="$HOME/.local/share/gnome-shell/extensions"
THEME="ViceCity-Pink-Dark"
UUID_USER_THEME="user-theme@gnome-shell-extensions.gcampax.github.com"
EXTS=("blur-my-shell@aunetx|78" "Vitals@CoreCoding.com|86")
PTYXIS_UUID="7a1ce0c17ade4f7e9f00d7a2c1717a6e"   # fixed id for the Vice City profile

step_preflight() {
  . /etc/os-release
  local gs; gs="$(gnome-shell --version 2>/dev/null | awk '{print $3}')"
  info "Ubuntu $VERSION_ID, GNOME Shell ${gs:-not found}, session ${XDG_SESSION_TYPE:-unknown}"
  [[ "$ID" == ubuntu ]] || warn "not Ubuntu — package names may differ"
  [[ "${gs%%.*}" -ge 48 ]] 2>/dev/null || warn "tested on GNOME 50; GNOME ${gs:-?} may need different extension versions"
  [[ "$(gsettings get org.gnome.shell disable-extension-version-validation)" == false ]] || warn "extension version validation is disabled on this system (we never disable it)"
  need gsettings dconf python3 gnome-extensions
}

step_packages() {
  local missing=() p
  for p in "${PACKAGES[@]}"; do dpkg-query -W -f='${Status}' "$p" 2>/dev/null | grep -q 'install ok installed' || missing+=("$p"); done
  if [[ ${#missing[@]} -eq 0 ]]; then ok "all packages present"; return; fi
  log "Installing missing packages (sudo): ${missing[*]}"
  run sudo apt-get install -y --no-install-recommends "${missing[@]}"
}

step_backup() { [[ "$NO_BACKUP" == 1 ]] && { info "backup skipped (--no-backup)"; return; }; run "$VCD_ROOT/scripts/backup.sh" --label pre-install; }
step_generate() { run python3 -I "$VCD_ROOT/scripts/generate.py"; }
step_fonts() {
  run "$VCD_ROOT/fonts/install-nerd-font.sh"
  install_file "$VCD_ROOT/fonts/fontconfig/60-vice-city-terminal.conf" "$HOME/.config/fontconfig/conf.d/60-vice-city-terminal.conf"
  [[ "$DRY_RUN" == 1 ]] || fc-cache -f >/dev/null
}

step_theme() {
  local t="${XDG_DATA_HOME:-$HOME/.local/share}/themes/$THEME/gnome-shell/gnome-shell.css"
  if [[ -f "$t" && "$t" -nt "$VCD_PALETTE" && "$t" -nt "$VCD_ROOT/themes/gtk/build-orchis.sh" ]]; then ok "$THEME up to date"; return; fi
  run "$VCD_ROOT/themes/gtk/build-orchis.sh"
}
step_icons() {
  [[ -f "${XDG_DATA_HOME:-$HOME/.local/share}/icons/Papirus-ViceCity/index.theme" ]] && { ok "Papirus-ViceCity present"; return; }
  run "$VCD_ROOT/themes/icons/build-icons.sh"
}

step_extensions() {
  local e uuid ver zip
  for e in "${EXTS[@]}"; do
    uuid="${e%|*}"; ver="${e#*|}"; zip="$VCD_ROOT/configs/extensions/cache/$uuid.v$ver.zip"
    if [[ -f "$EXT_DIR/$uuid/metadata.json" ]] && grep -q "\"version\": $ver" "$EXT_DIR/$uuid/metadata.json"; then ok "$uuid v$ver installed"; continue; fi
    if [[ ! -f "$zip" ]]; then
      local tag; tag=$(curl -fsS --max-time 20 "https://extensions.gnome.org/extension-info/?uuid=$uuid&shell_version=$(gnome-shell --version | awk '{print $3}' | cut -d. -f1)" \
        | python3 -I -c 'import json,sys; print(json.load(sys.stdin)["download_url"])') || die "$uuid has no release for this GNOME version"
      run mkdir -p "$(dirname "$zip")"; run curl -fsSL --max-time 60 -o "$zip" "https://extensions.gnome.org$tag"
      warn "$uuid downloaded fresh (pinned v$ver not cached) — review before trusting"
    fi
    (cd "$VCD_ROOT/configs/extensions/cache" && grep " $(basename "$zip")\$" SHA256SUMS | sha256sum -c --quiet -) || die "checksum mismatch for $zip"
    info "installing $uuid v$ver"
    run gnome-extensions install --force "$zip"
  done
  # Enable (takes effect at next login on Wayland if the shell has not loaded them yet)
  local cur new
  cur="$(gsettings get org.gnome.shell enabled-extensions)"
  new="$(python3 -I -c 'import ast,sys
cur=ast.literal_eval(sys.argv[1].replace("@as ",""))
for u in sys.argv[2:]:
    if u not in cur: cur.append(u)
print(str(cur))' "$cur" "$UUID_USER_THEME" blur-my-shell@aunetx Vitals@CoreCoding.com)"
  gset org.gnome.shell enabled-extensions "$new"
}

step_appearance() {
  local I=org.gnome.desktop.interface
  gset $I color-scheme "'prefer-dark'"
  gset $I accent-color "'pink'"
  gset $I gtk-theme "'$THEME'"
  gset $I icon-theme "'Papirus-ViceCity'"
  gset $I cursor-theme "'Bibata-Modern-Classic'"
  gset $I cursor-size 24
  gset $I font-name "'Inter Variable 11'"
  gset $I document-font-name "'Inter Variable 11'"
  gset $I monospace-font-name "'JetBrains Mono 10.5'"
  gset $I font-antialiasing "'grayscale'"   # correct for fractional scaling on Wayland
  gset $I font-hinting "'slight'"
  gset org.gnome.desktop.wm.preferences titlebar-font "'Inter Variable Semi-Bold 11'"
  if gsettings list-keys org.gnome.shell.extensions.user-theme >/dev/null 2>&1; then
    gset org.gnome.shell.extensions.user-theme name "'$THEME'"
  else
    run dconf write /org/gnome/shell/extensions/user-theme/name "'$THEME'"
  fi
  install_file "$VCD_ROOT/themes/gtk/gtk4/gtk.css" "$HOME/.config/gtk-4.0/gtk.css"
}

step_shell() {
  local D=org.gnome.shell.extensions.dash-to-dock
  gset $D dock-position "'BOTTOM'"
  gset $D extend-height false
  gset $D dash-max-icon-size 40
  gset $D autohide true
  gset $D intellihide true
  gset $D intellihide-mode "'FOCUS_APPLICATION_WINDOWS'"
  gset $D transparency-mode "'FIXED'"
  gset $D custom-background-color true
  gset $D background-color "'$(palette bg_alt)'"
  gset $D background-opacity 0.78
  gset $D apply-glossy-effect false
  gset $D running-indicator-style "'DOTS'"
  gset $D custom-theme-customize-running-dots true
  gset $D custom-theme-running-dots-color "'$(palette pink)'"
  gset $D custom-theme-running-dots-border-color "'$(palette pink)'"
  gset $D custom-theme-running-dots-border-width 0
  gset $D animation-time 0.2

  local B="$EXT_DIR/blur-my-shell@aunetx/schemas" S=org.gnome.shell.extensions.blur-my-shell
  if [[ -d "$B" ]]; then
    gset_ext "$B" $S.panel blur true
    gset_ext "$B" $S.panel static-blur true          # static blur = blurred wallpaper, cheap
    gset_ext "$B" $S.panel override-background false # keep the theme's midnight tint over the blur
    gset_ext "$B" $S.panel unblur-in-overview true
    gset_ext "$B" $S.dash-to-dock blur true
    gset_ext "$B" $S.dash-to-dock static-blur true
    gset_ext "$B" $S.dash-to-dock override-background false  # keep the dock's plum tint
    gset_ext "$B" $S.overview blur true
    gset_ext "$B" $S.appfolder blur true
    gset_ext "$B" $S.applications blur false          # per-window blur is the expensive one: off
    gset_ext "$B" $S.lockscreen blur true
    gset_ext "$B" $S.screenshot blur true
  fi

  local V="$EXT_DIR/Vitals@CoreCoding.com/schemas" VS=org.gnome.shell.extensions.vitals
  if [[ -d "$V" ]]; then
    gset_ext "$V" $VS hot-sensors "['_processor_usage_', '_memory_usage_', '__network-rx_max__', '__network-tx_max__']"
    gset_ext "$V" $VS include-public-ip false        # default polls a public-IP web service: off
    gset_ext "$V" $VS update-time 5
    gset_ext "$V" $VS fixed-widths true
    gset_ext "$V" $VS hide-icons false
    gset_ext "$V" $VS show-voltage false
    gset_ext "$V" $VS show-fan false
    gset_ext "$V" $VS monitor-cmd "'gnome-system-monitor'"
    gset_ext "$V" $VS position-in-panel 2
  fi

  local T=org.gnome.shell.extensions.tiling-assistant
  if gsettings list-keys $T >/dev/null 2>&1; then
    gset $T window-gap 8
    gset $T single-screen-gap 8
    gset $T maximize-with-gap false
  fi
}

step_terminal() {
  # Ptyxis palette + a NEW profile (the existing profile is left untouched)
  local pdir="$HOME/.local/share/org.gnome.Ptyxis/palettes"
  install_file "$VCD_ROOT/terminal/profiles/ViceCityAfterDark.palette" "$pdir/ViceCityAfterDark.palette"
  local P=/org/gnome/Ptyxis/Profiles/$PTYXIS_UUID/
  if command -v ptyxis >/dev/null 2>&1; then
    dset "${P}label" "'Vice City After Dark'"
    dset "${P}palette" "'ViceCityAfterDark'"
    dset "${P}opacity" 0.94
    dset "${P}bold-is-bright" false
    local uuids; uuids="$(gsettings get org.gnome.Ptyxis profile-uuids)"
    if [[ "$uuids" != *"$PTYXIS_UUID"* ]]; then
      gset org.gnome.Ptyxis profile-uuids "$(python3 -I -c 'import ast,sys; l=ast.literal_eval(sys.argv[1].replace("@as ","")); l.append(sys.argv[2]); print(str(l))' "$uuids" "$PTYXIS_UUID")"
    fi
    gset org.gnome.Ptyxis default-profile-uuid "'$PTYXIS_UUID'"
    # Pre-existing profiles (e.g. tabs restored from a previous session) also use the Vice City palette,
    # so the window frame always matches. Approved by user 2026-12-10; restore.sh puts the old palette back.
    local u
    for u in $(gsettings get org.gnome.Ptyxis profile-uuids | tr -d "[]',"); do
      [[ "$u" == "$PTYXIS_UUID" ]] || dset "/org/gnome/Ptyxis/Profiles/$u/palette" "'ViceCityAfterDark'"
    done
    gset org.gnome.Ptyxis use-system-font false
    # Ubuntu Sans Mono: compact letter spacing (JetBrains Mono felt too wide in the terminal, 2026-12-10).
    # Prompt icons fall back to JetBrainsMono Nerd Font via fonts/fontconfig/60-vice-city-terminal.conf.
    gset org.gnome.Ptyxis font-name "'Ubuntu Sans Mono 11'"
    gset org.gnome.Ptyxis cursor-shape "'ibeam'"
  else
    warn "Ptyxis not found; palette installed but no profile created"
  fi

  # User-level config files (copied once; never overwritten later)
  run mkdir -p "$HOME/.config/vice-city"
  [[ -f "$HOME/.config/vice-city/environments.conf" ]] || run cp "$VCD_ROOT/terminal/environments.conf.example" "$HOME/.config/vice-city/environments.conf"
  [[ -f "$HOME/.config/vice-city/bash.conf" ]] || run cp "$VCD_ROOT/terminal/bash/bash.conf.example" "$HOME/.config/vice-city/bash.conf"

  # One guarded line in ~/.bashrc
  # Path of this checkout, written relative to $HOME when possible. The trailing marker
  # comment is what restore.sh/verify.sh look for — keep it.
  local src="$VCD_ROOT/terminal/bash/vicecity.bash"
  [[ "$src" == "$HOME/"* ]] && src="\$HOME/${src#"$HOME/"}"
  local line="[ -r \"$src\" ] && . \"$src\"  # vice-city-desktop"
  if grep -qxF "$line" "$HOME/.bashrc" 2>/dev/null; then ok "~/.bashrc already sources vicecity.bash"
  elif grep -q '# vice-city-desktop$' "$HOME/.bashrc" 2>/dev/null; then
    info "updating the ~/.bashrc line to this checkout ($VCD_ROOT)"
    if [[ "$DRY_RUN" != 1 ]]; then
      local esc; esc=$(printf '%s' "$line" | sed -e 's/[&|\\]/\\&/g')
      sed -i -e "s|^.*# vice-city-desktop\$|$esc|" "$HOME/.bashrc"
    fi
  else
    info "appending one line to ~/.bashrc"
    [[ "$DRY_RUN" == 1 ]] || printf '\n# Vice City After Dark (prompt, fzf, zoxide, optional aliases) — remove this line to disable\n%s\n' "$line" >> "$HOME/.bashrc"
  fi
  rm -f "${XDG_CACHE_HOME:-$HOME/.cache}/vice-city/"*.bash 2>/dev/null || true   # refresh cached init scripts
}

step_apps() {
  install_file "$VCD_ROOT/configs/fastfetch/config.jsonc" "$HOME/.config/fastfetch/config.jsonc"
  install_file "$VCD_ROOT/configs/btop/vice-city.theme" "$HOME/.config/btop/themes/vice-city.theme"
  local conf="$HOME/.config/btop/btop.conf"
  if [[ ! -f "$conf" ]]; then
    info "creating minimal $conf (btop fills in the rest on first exit)"
    [[ "$DRY_RUN" == 1 ]] || printf '#? Config file for btop\ncolor_theme = "vice-city"\ntheme_background = False\ntruecolor = True\nrounded_corners = True\n' > "$conf"
  elif ! grep -q '^color_theme = "vice-city"' "$conf"; then
    info "setting btop color_theme in existing $conf (original saved as .vcd-orig)"
    [[ -f "$conf.vcd-orig" ]] || run cp -a "$conf" "$conf.vcd-orig"
    run sed -i 's/^color_theme = .*/color_theme = "vice-city"/' "$conf"
  fi
  if command -v tldr >/dev/null 2>&1 && [[ ! -d "${XDG_CACHE_HOME:-$HOME/.cache}/tealdeer" ]]; then
    info "downloading tldr pages cache (one-off)"
    run tldr --update >/dev/null 2>&1 || warn "tldr --update failed (offline?) — run it later"
  fi
}

step_wallpaper() {
  run "$VCD_ROOT/scripts/wallpapers.sh" prepare
  if [[ "$(gsettings get org.gnome.desktop.background picture-uri)" == *vice-city* ]]; then ok "a Vice City wallpaper is already active"
  else run "$VCD_ROOT/scripts/wallpapers.sh" auto; fi
}

log "Vice City After Dark — install${DRY_RUN:+ }$([[ "$DRY_RUN" == 1 ]] && echo '(dry run)')"
for STEP in preflight packages backup generate fonts theme icons extensions appearance shell terminal apps wallpaper; do
  want "$STEP" || continue
  log "step: $STEP"
  "step_$STEP"
done
ok "Done. New extensions load after your next log-out/log-in (Wayland). Run scripts/verify.sh to check."
