#!/usr/bin/env bash
# wallpapers.sh — validate, prepare, install and apply Vice City After Dark wallpapers.
#
#   wallpapers.sh list                 list available wallpapers and their status
#   wallpapers.sh validate             check originals (format, size, aspect ratio)
#   wallpapers.sh prepare              build display-ready copies from originals/ (never modifies originals)
#   wallpapers.sh apply NAME           set NAME as desktop + lock-screen background
#   wallpapers.sh auto                 day/night schedule via GNOME's native timed-background XML (no daemon)
#   wallpapers.sh status               show what GNOME currently uses
#   add --dry-run to any command to see what it would do.
#
# Layout:
#   wallpapers/originals/<name>.png    untouched generated assets (source of truth)
#   ~/.local/share/backgrounds/vice-city/<name>.png    prepared copies GNOME points to
set -Eeuo pipefail
source "$(dirname "$(readlink -f "$0")")/lib.sh"
parse_common_flags "$@"
ARGS=(); for a in "$@"; do [[ "$a" == -n || "$a" == --dry-run ]] || ARGS+=("$a"); done
set -- "${ARGS[@]+"${ARGS[@]}"}"

ORIG="$VCD_ROOT/wallpapers/originals"
OUT="${XDG_DATA_HOME:-$HOME/.local/share}/backgrounds/vice-city"
NAMES=(sunset-boulevard midnight-vice vice-minimal ocean-drive purple-horizon)
MIN_W=1920; MIN_H=1200

# Native monitor geometry (largest logical monitor). Falls back to 1920x1200.
monitor_size() {
  local s
  s=$(gdbus call --session --dest org.gnome.Mutter.DisplayConfig --object-path /org/gnome/Mutter/DisplayConfig \
      --method org.gnome.Mutter.DisplayConfig.GetCurrentState 2>/dev/null \
      | grep -oE "\('[0-9]+x[0-9]+@[0-9.]+', [0-9]+, [0-9]+, [0-9.]+, [0-9.]+, \[[^]]*\], \{[^}]*'is-current': <true>" \
      | grep -oE "^\('[0-9]+x[0-9]+" | tr -d "('" | sort -t x -k1,1nr | head -1) || true
  echo "${s:-1920x1200}"
}

src_for() { local n="$1" e; for e in png webp jpg jpeg; do [[ -f "$ORIG/$n.$e" ]] && { echo "$ORIG/$n.$e"; return; }; done; return 1; }

cmd_list() {
  printf '%-18s %-10s %-12s %s\n' NAME ORIGINAL PREPARED CURRENT
  local cur; cur="$(gsettings get org.gnome.desktop.background picture-uri-dark)"
  for n in "${NAMES[@]}" $(ls "$ORIG" 2>/dev/null | sed -E 's/\.(png|webp|jpe?g)$//' | sort -u); do
    [[ " ${SEEN:-} " == *" $n "* ]] && continue; SEEN="${SEEN:-} $n"
    local o="missing" p="no" c=""
    src_for "$n" >/dev/null && o="yes"
    [[ -f "$OUT/$n.png" ]] && p="yes"
    [[ "$cur" == *"/$n.png'" ]] && c="<- active"
    printf '%-18s %-10s %-12s %s\n' "$n" "$o" "$p" "$c"
  done
  if [[ "$cur" == *vice-city-timed.xml* ]]; then echo "(day/night schedule active)"; fi
}

cmd_validate() {
  need vipsheader
  local n f w h bad=0 mon mw mh
  mon="$(monitor_size)"; mw="${mon%x*}"; mh="${mon#*x}"
  log "Validating originals against monitor ${mon}"
  for n in "${NAMES[@]}"; do
    if ! f="$(src_for "$n")"; then warn "$n: missing (expected $ORIG/$n.png)"; bad=1; continue; fi
    w=$(vipsheader -f width "$f") h=$(vipsheader -f height "$f")
    if (( w < MIN_W || h < MIN_H )); then warn "$n: ${w}x${h} is below ${MIN_W}x${MIN_H}"; bad=1; continue; fi
    local ar_img ar_mon
    ar_img=$(python3 -I -c "print(round($w/$h,3))"); ar_mon=$(python3 -I -c "print(round($mw/$mh,3))")
    if [[ "$ar_img" != "$ar_mon" ]]; then info "$n: ${w}x${h} (aspect $ar_img) will be centre-cropped to $ar_mon"; fi
    if (( w * 2 < mw * 3 )); then info "$n: ${w}x${h} is below 1.5x native; generating larger looks sharper"; fi
    ok "$n: ${w}x${h} $(file -b --mime-type "$f")"
  done
  return $bad
}

cmd_prepare() {
  need vips vipsheader
  local mon mw mh n f w h
  mon="$(monitor_size)"; mw="${mon%x*}"; mh="${mon#*x}"
  run mkdir -p "$OUT"
  for n in "${NAMES[@]}"; do
    f="$(src_for "$n")" || { warn "skip $n (no original)"; continue; }
    if [[ -f "$OUT/$n.png" && "$OUT/$n.png" -nt "$f" ]]; then ok "$n up to date"; continue; fi
    w=$(vipsheader -f width "$f") h=$(vipsheader -f height "$f")
    # Centre-crop to the monitor's aspect ratio if needed (never stretch).
    local cw=$w ch=$h
    if (( w * mh > h * mw )); then cw=$(( h * mw / mh )); elif (( w * mh < h * mw )); then ch=$(( w * mh / mw )); fi
    if (( cw == w && ch == h )); then
      info "$n: aspect matches, copying ${w}x${h} as PNG"
      if [[ "$f" == *.png ]]; then run cp "$f" "$OUT/$n.png"; else run vips copy "$f" "$OUT/$n.png"; fi
    else
      info "$n: cropping ${w}x${h} -> ${cw}x${ch}"
      run vips crop "$f" "$OUT/$n.png" $(( (w-cw)/2 )) $(( (h-ch)/2 )) "$cw" "$ch"
    fi
  done
  ok "Prepared wallpapers in $OUT"
}

cmd_apply() {
  local n="${1:-}"; [[ -n "$n" ]] || die "usage: wallpapers.sh apply NAME (see 'list')"
  [[ -f "$OUT/$n.png" ]] || cmd_prepare
  [[ -f "$OUT/$n.png" || "$DRY_RUN" == 1 ]] || die "no prepared wallpaper named $n"
  local uri="file://$OUT/$n.png"
  gset org.gnome.desktop.background picture-uri "'$uri'"
  gset org.gnome.desktop.background picture-uri-dark "'$uri'"
  gset org.gnome.desktop.background picture-options "'zoom'"
  gset org.gnome.desktop.background primary-color "'$(palette bg)'"
  gset org.gnome.desktop.screensaver picture-uri "'$uri'"
  gset org.gnome.desktop.screensaver picture-options "'zoom'"
  ok "Applied $n"
}

# GNOME-native timed background: gnome-desktop's slideshow XML. No timer, no service.
# Schedule (local time): 07:00 sunset-boulevard -> 17:00 ocean-drive -> 19:30 purple-horizon -> 21:00 midnight-vice
cmd_auto() {
  cmd_prepare
  local xml="$OUT/vice-city-timed.xml"
  # durations in seconds; transitions 30 min each
  local t
  t=$(cat <<EOF
<background>
  <!-- Vice City After Dark day/night cycle. Generated by wallpapers.sh. -->
  <starttime><year>2026</year><month>1</month><day>1</day><hour>7</hour><minute>0</minute><second>0</second></starttime>
  <static><duration>34200</duration><file>$OUT/sunset-boulevard.png</file></static>
  <transition type="overlay"><duration>1800</duration><from>$OUT/sunset-boulevard.png</from><to>$OUT/ocean-drive.png</to></transition>
  <static><duration>7200</duration><file>$OUT/ocean-drive.png</file></static>
  <transition type="overlay"><duration>1800</duration><from>$OUT/ocean-drive.png</from><to>$OUT/purple-horizon.png</to></transition>
  <static><duration>3600</duration><file>$OUT/purple-horizon.png</file></static>
  <transition type="overlay"><duration>1800</duration><from>$OUT/purple-horizon.png</from><to>$OUT/midnight-vice.png</to></transition>
  <static><duration>34200</duration><file>$OUT/midnight-vice.png</file></static>
  <transition type="overlay"><duration>1800</duration><from>$OUT/midnight-vice.png</from><to>$OUT/sunset-boulevard.png</to></transition>
</background>
EOF
)
  # 34200+1800+7200+1800+3600+1800+34200+1800 = 86400 (one day)
  if [[ "$DRY_RUN" == 1 ]]; then info "dry-run: would write $xml"; else printf '%s\n' "$t" > "$xml"; fi
  gset org.gnome.desktop.background picture-uri "'file://$xml'"
  gset org.gnome.desktop.background picture-uri-dark "'file://$xml'"
  gset org.gnome.desktop.background picture-options "'zoom'"
  gset org.gnome.desktop.screensaver picture-uri "'file://$xml'"
  ok "Day/night schedule active (07:00 sunset, 17:00 ocean-drive, 19:30 purple-horizon, 21:00 midnight-vice)"
  info "Revert to a single image any time with: wallpapers.sh apply <name>"
}

cmd_status() {
  echo "monitor:        $(monitor_size)"
  echo "desktop:        $(gsettings get org.gnome.desktop.background picture-uri)"
  echo "desktop (dark): $(gsettings get org.gnome.desktop.background picture-uri-dark)"
  echo "lock screen:    $(gsettings get org.gnome.desktop.screensaver picture-uri)"
  echo "options:        $(gsettings get org.gnome.desktop.background picture-options)"
}

case "${1:-list}" in
  list) cmd_list ;;
  validate) cmd_validate ;;
  prepare) cmd_prepare ;;
  apply) shift; cmd_apply "${1:-}" ;;
  auto) cmd_auto ;;
  status) cmd_status ;;
  -h|--help|help) sed -n '2,16p' "$0" | sed 's/^# \{0,1\}//' ;;
  *) die "unknown command: $1 (try --help)" ;;
esac
