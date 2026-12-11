#!/usr/bin/env bash
# verify.sh — check that Vice City After Dark is installed correctly and nothing regressed.
#
# Usage: verify.sh [--report]     (--report also writes reports/verify-<timestamp>.txt)
# Exit code: 0 = all checks passed, 1 = at least one FAIL. WARN does not fail.
# Visual checks (contrast, appearance) cannot be automated — they are listed at the end.
set -uo pipefail
source "$(dirname "$(readlink -f "$0")")/lib.sh"
REPORT=0; [[ "${1:-}" == --report ]] && REPORT=1
PASS=0; FAILS=0; WARNS=0
pass() { ok "$*"; PASS=$((PASS+1)); }
fail() { printf '%s FAIL%s %s\n' "$C_RED" "$C_RST" "$*"; FAILS=$((FAILS+1)); }
wrn()  { warn "$*"; WARNS=$((WARNS+1)); }
chk()  { local d="$1"; shift; if "$@" >/dev/null 2>&1; then pass "$d"; else fail "$d"; fi; }
gis()  { [[ "$(gsettings get "$1" "$2" 2>/dev/null)" == "$3" ]]; }

main() {
log "Environment"
local gs; gs="$(gnome-shell --version | awk '{print $3}')"
info "$(. /etc/os-release; echo "$PRETTY_NAME"), GNOME Shell $gs, kernel $(uname -r)"
chk "Bash is the login shell" test "$(getent passwd "$USER" | cut -d: -f7)" = /bin/bash
chk "Zsh is not installed" bash -c '! command -v zsh'
chk "Extension version validation still enabled" gis org.gnome.shell disable-extension-version-validation false

log "Packages"
local p
for p in gnome-tweaks gnome-shell-extension-manager gnome-shell-extension-user-theme fonts-inter-variable fonts-jetbrains-mono \
         papirus-icon-theme bibata-cursor-theme starship eza bat fd-find fzf zoxide ripgrep fastfetch tealdeer; do
  dpkg-query -W -f='${Status}' "$p" 2>/dev/null | grep -q 'install ok installed' || fail "package missing: $p"
done; pass "required packages installed"

log "Themes, icons, cursor, fonts"
local D="${XDG_DATA_HOME:-$HOME/.local/share}"
chk "GTK3 theme built"              test -f "$D/themes/ViceCity-Pink-Dark/gtk-3.0/gtk.css"
chk "GNOME Shell theme built"       test -f "$D/themes/ViceCity-Pink-Dark/gnome-shell/gnome-shell.css"
chk "Shell theme uses palette pink" grep -qi 'ff6baa' "$D/themes/ViceCity-Pink-Dark/gnome-shell/gnome-shell.css"
chk "Shell theme overrides Yaru's forced grey top bar" grep -q 'overrides for Ubuntu' "$D/themes/ViceCity-Pink-Dark/gnome-shell/gnome-shell.css"
chk "Icon theme Papirus-ViceCity"   test -f "$D/icons/Papirus-ViceCity/index.theme"
chk "Icon symlinks resolve"         test -e "$D/icons/Papirus-ViceCity/48x48/places/folder.svg"
chk "GTK4/libadwaita overrides"     grep -q 'Vice City After Dark' "$HOME/.config/gtk-4.0/gtk.css"
chk "gtk-theme set"                 gis org.gnome.desktop.interface gtk-theme "'ViceCity-Pink-Dark'"
chk "icon-theme set"                gis org.gnome.desktop.interface icon-theme "'Papirus-ViceCity'"
chk "cursor-theme set"              gis org.gnome.desktop.interface cursor-theme "'Bibata-Modern-Classic'"
chk "dark color-scheme"             gis org.gnome.desktop.interface color-scheme "'prefer-dark'"
chk "Shell theme selected"          gis org.gnome.shell.extensions.user-theme name "'ViceCity-Pink-Dark'"
chk "Inter font available"          bash -c "fc-list : family | grep -q '^Inter Variable'"
chk "JetBrains Mono available"      bash -c "fc-list : family | grep -qx 'JetBrains Mono'"
chk "JetBrainsMono Nerd Font"       bash -c "fc-list : family | grep -q 'JetBrainsMono Nerd Font'"
chk "Terminal icons fall back to Nerd Font" bash -c "[[ \$(fc-match -f '%{family[0]}' 'Ubuntu Sans Mono:charset=f418') == 'JetBrainsMono Nerd Font' ]]"
chk "Cursor theme present"          test -d /usr/share/icons/Bibata-Modern-Classic

log "GNOME Shell extensions"
local enabled uuid info state major="${gs%%.*}"
enabled="$(gsettings get org.gnome.shell enabled-extensions)"
for uuid in user-theme@gnome-shell-extensions.gcampax.github.com blur-my-shell@aunetx Vitals@CoreCoding.com \
            ubuntu-dock@ubuntu.com tiling-assistant@ubuntu.com ubuntu-appindicators@ubuntu.com caffeine@patapon.info; do
  local meta=""
  for dir in "$HOME/.local/share/gnome-shell/extensions/$uuid" "/usr/share/gnome-shell/extensions/$uuid"; do
    [[ -f "$dir/metadata.json" ]] && { meta="$dir/metadata.json"; break; }
  done
  [[ -n "$meta" ]] || { fail "$uuid not installed"; continue; }
  python3 -I -c 'import json,sys; m=json.load(open(sys.argv[1])); sys.exit(0 if sys.argv[2] in m["shell-version"] else 1)' "$meta" "$major" \
    || fail "$uuid metadata does not list GNOME $major"
  info="$(gdbus call --session --dest org.gnome.Shell.Extensions --object-path /org/gnome/Shell/Extensions \
          --method org.gnome.Shell.Extensions.GetExtensionInfo "$uuid" 2>/dev/null)"
  state="$(grep -oE "'state': <[0-9.]+>" <<< "$info" | grep -oE '[0-9]+' | head -1)"
  case "$state" in
    1) pass "$uuid active" ;;
    3|4) fail "$uuid in ERROR state: $(grep -oE "'error': <'[^']*'>" <<< "$info")" ;;
    "") wrn "$uuid not loaded by the running shell yet (log out/in after install)" ;;
    *) wrn "$uuid state=$state (not active)" ;;
  esac
done
chk "libgtop typelib present (Vitals storage sensor)" bash -c "ls /usr/lib/*/girepository-1.0/GTop-2.0.typelib"
chk "Vitals public-IP lookup disabled" bash -c "[[ \$(dconf read /org/gnome/shell/extensions/vitals/include-public-ip) == false ]]"
local errs; errs="$(journalctl --user -b -o cat --no-pager 2>/dev/null | grep -E 'JS ERROR|Extension .* had error|Error loading extension' | grep -iE 'blur-my-shell|Vitals|user-theme|ViceCity|stylesheet' | tail -5)"
if [[ -z "$errs" ]]; then pass "no extension/theme errors in this boot's journal"; else fail "journal errors:"; echo "$errs" | sed 's/^/      /'; fi

log "Terminal & Bash"
chk "~/.bashrc sources vicecity.bash exactly once" bash -c "[[ \$(grep -c '# vice-city-desktop\$' ~/.bashrc) == 1 ]]"
chk "Starship config parses" env STARSHIP_CONFIG="$VCD_ROOT/terminal/starship/starship.toml" starship print-config
chk "git prompt modules enabled (approved 2026-12-10)" bash -c "grep -A1 '^\[git_branch\]' '$VCD_ROOT/terminal/starship/starship.toml' | grep -q 'disabled = false'"
chk "Non-interactive bash untouched (no starship/aliases)" bash -c '[[ -z "$(bash -c "type -t starship_precmd; alias" 2>/dev/null)" ]]'
chk "Interactive bash loads prompt" bash -c 'TERM=xterm-256color bash -ic "type -t starship_precmd" 2>/dev/null | grep -q function'
chk "Original aliases preserved (ll, la, l, alert)" bash -c 'TERM=xterm-256color bash -ic "alias ll la l alert" >/dev/null 2>&1'
chk "ls/cat/cd/grep not redefined" bash -c 'out=$(TERM=xterm-256color bash -ic "alias cat cd 2>&1; type -t cd; alias ls grep" 2>/dev/null); [[ $out == *"builtin"* && $out == *"ls --color=auto"* && $out != *"alias cat="* ]]'
chk "Ptyxis profile present" bash -c "gsettings get org.gnome.Ptyxis profile-uuids | grep -q 7a1ce0c17ade4f7e9f00d7a2c1717a6e"
chk "Ptyxis palette installed" test -f "$HOME/.local/share/org.gnome.Ptyxis/palettes/ViceCityAfterDark.palette"
local ms; ms=$(python3 -I -c '
import subprocess,time,statistics,os
e=dict(os.environ,TERM="xterm-256color"); t=[]
for _ in range(15):
  s=time.perf_counter(); subprocess.run(["bash","-i","-c","exit"],env=e,stdin=subprocess.DEVNULL,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL); t.append((time.perf_counter()-s)*1000)
print(round(statistics.median(t),1))')
if python3 -I -c "import sys; sys.exit(0 if $ms < 60 else 1)"; then pass "interactive bash startup ${ms} ms (< 60 ms budget)"; else wrn "interactive bash startup ${ms} ms (budget 60 ms)"; fi

log "Wallpapers"
local w f
for w in sunset-boulevard midnight-vice vice-minimal ocean-drive purple-horizon; do
  f="$D/backgrounds/vice-city/$w.png"
  [[ -f "$VCD_ROOT/wallpapers/originals/$w.png" ]] || wrn "original missing: $w"
  [[ -f "$f" ]] || { fail "prepared wallpaper missing: $w"; continue; }
  local W H; W=$(vipsheader -f width "$f"); H=$(vipsheader -f height "$f")
  (( W >= 1920 && H >= 1200 )) && pass "$w ${W}x${H}" || fail "$w ${W}x${H} below native"
done
local uri; uri="$(gsettings get org.gnome.desktop.background picture-uri-dark | tr -d "'")"
if [[ "$uri" == *.xml ]]; then
  local missing; missing=$(grep -oE '<(file|from|to)>[^<]+' "${uri#file://}" | sed 's/<[a-z]*>//' | sort -u | while read -r x; do [[ -f "$x" ]] || echo "$x"; done)
  [[ -z "$missing" ]] && pass "day/night schedule references valid files" || fail "schedule references missing files: $missing"
fi

log "Services & resources"
local base="$VCD_ROOT/backups/original/info/user-units-enabled.txt"
if [[ -f "$base" ]]; then
  local new; new=$(comm -13 <(LC_ALL=C sort "$base") <(systemctl --user list-unit-files --state=enabled --no-legend | awk '{print $1}' | LC_ALL=C sort))
  [[ -z "$new" ]] && pass "no new enabled user services" || wrn "user units enabled since original backup: $new"
fi
chk "no autostart entries added by this project" bash -c "! grep -lq 'vice-city' ~/.config/autostart/*.desktop 2>/dev/null"
local rss cpu; read -r rss cpu < <(ps -C gnome-shell -o rss=,%cpu= | head -1)
info "gnome-shell RSS $((rss/1024)) MB, lifetime avg CPU ${cpu}% (baseline at start: 282 MB, 0.7%)"

log "Requires your eyes (cannot be verified from a script)"
cat <<'EOF'
  [ ] Top bar: dark, readable clock; Vitals shows CPU / RAM / net
  [ ] Dock: bottom, centred, plum with blur, pink running dots, auto-hides over windows
  [ ] Quick Settings, calendar & notifications readable; toggles are pink
  [ ] Nautilus / Settings / Text Editor: plum windows, pink selection, violet folders
  [ ] A GTK3 app (e.g. GNOME Tweaks): matches the libadwaita apps
  [ ] Terminal: new Ptyxis window uses "Vice City After Dark" profile & Nerd Font icons
  [ ] Wallpaper visible and sharp; lock screen uses the same image
  [ ] Cursor visible on dark windows and on bright wallpaper areas
  [ ] Animations smooth when opening Activities overview
EOF
echo
printf '%sSummary:%s %d passed, %d warnings, %d failed\n' "$C_PINK" "$C_RST" "$PASS" "$WARNS" "$FAILS"
}

if [[ "$REPORT" == 1 ]]; then
  mkdir -p "$VCD_ROOT/reports"; out="$VCD_ROOT/reports/verify-$(date +%Y%m%d-%H%M%S).txt"
  main > >(tee >(sed 's/\x1b\[[0-9;]*m//g' > "$out")) 2>&1; sleep 0.3; echo "report: $out"
else
  main
fi
[[ "$FAILS" -eq 0 ]]
