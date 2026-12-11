# shellcheck shell=bash
# Shared helpers for Vice City After Dark scripts. Sourced, not executed.

VCD_ROOT="${VCD_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
VCD_PALETTE="$VCD_ROOT/themes/palette.json"
DRY_RUN="${DRY_RUN:-0}"

if [[ -t 1 ]]; then
  C_PINK=$'\e[38;2;255;107;170m'; C_CYAN=$'\e[38;2;101;217;235m'; C_MINT=$'\e[38;2;112;225;210m'
  C_PEACH=$'\e[38;2;255;184;140m'; C_RED=$'\e[38;2;255;83;112m'; C_DIM=$'\e[38;2;168;155;181m'; C_RST=$'\e[0m'
else
  C_PINK=''; C_CYAN=''; C_MINT=''; C_PEACH=''; C_RED=''; C_DIM=''; C_RST=''
fi

log()  { printf '%s==>%s %s\n' "$C_PINK" "$C_RST" "$*"; }
info() { printf '%s  ->%s %s\n' "$C_CYAN" "$C_RST" "$*"; }
ok()   { printf '%s  ok%s %s\n' "$C_MINT" "$C_RST" "$*"; }
warn() { printf '%s warn%s %s\n' "$C_PEACH" "$C_RST" "$*" >&2; }
die()  { printf '%s fail%s %s\n' "$C_RED" "$C_RST" "$*" >&2; exit 1; }

# run CMD...: execute, or only print it in dry-run mode.
run() {
  if [[ "$DRY_RUN" == 1 ]]; then
    printf '%s  dry%s %s\n' "$C_DIM" "$C_RST" "$(printf '%q ' "$@")"
  else
    "$@"
  fi
}

need() { local c; for c in "$@"; do command -v "$c" >/dev/null 2>&1 || die "missing dependency: $c"; done; }

# palette KEY -> hex (looks in colors, then derived)
palette() {
  python3 -I -c 'import json,sys
p=json.load(open(sys.argv[1])); k=sys.argv[2]
print((p["colors"].get(k) or p["derived"][k])["hex"])' "$VCD_PALETTE" "$1"
}

# same_value A B: true if equal as strings or as numbers (dconf stores 0.78 as 0.78000000000000003)
same_value() {
  [[ "$1" == "$2" ]] && return 0
  [[ "$1" =~ ^-?[0-9.]+$ && "$2" =~ ^-?[0-9.]+$ ]] && [[ "$(LC_ALL=C printf '%.6f' "$1")" == "$(LC_ALL=C printf '%.6f' "$2")" ]]
}
# dset KEY VALUE: dconf write only if different
dset() {
  local cur; cur="$(dconf read "$1" 2>/dev/null || true)"
  same_value "$cur" "$2" && return 0
  info "dconf $1: ${cur:-<unset>} -> $2"
  run dconf write "$1" "$2"
}
# gset SCHEMA KEY VALUE: set a gsettings key only if it differs (idempotent, dry-run aware)
# user_set SCHEMA KEY [SCHEMADIR]: true if the key has an explicit user value (not just a default).
# Needed because Ubuntu's session can display different effective defaults than a plain shell sees
# (e.g. Ubuntu Dock stayed on the left while the schema default read BOTTOM).
user_set() {
  python3 -I -c 'import sys
from gi.repository import Gio
schema, key = sys.argv[1], sys.argv[2]
if len(sys.argv) > 3:
    src = Gio.SettingsSchemaSource.new_from_directory(sys.argv[3], Gio.SettingsSchemaSource.get_default(), False)
    s = Gio.Settings.new_full(src.lookup(schema, True), None, None)
else:
    s = Gio.Settings.new(schema)
sys.exit(0 if s.get_user_value(key) is not None else 1)' "$@" 2>/dev/null
}
gset() {
  local cur; cur="$(gsettings get "$1" "$2" 2>/dev/null || true)"
  if same_value "$cur" "$3" && user_set "$1" "$2"; then return 0; fi
  info "gsettings $1 $2: $cur -> $3"
  run gsettings set "$1" "$2" "$3"
}
# gset_ext SCHEMADIR SCHEMA KEY VALUE: same, for extension schemas
gset_ext() {
  local cur; cur="$(gsettings --schemadir "$1" get "$2" "$3" 2>/dev/null || true)"
  if same_value "$cur" "$4" && user_set "$2" "$3" "$1"; then return 0; fi
  info "gsettings $2 $3: $cur -> $4"
  run gsettings --schemadir "$1" set "$2" "$3" "$4"
}

# install_file SRC DEST: copy if different; back up a pre-existing foreign DEST once.
install_file() {
  local src="$1" dest="$2"
  if [[ -f "$dest" ]] && cmp -s "$src" "$dest"; then return 0; fi
  if [[ -f "$dest" && ! -f "$dest.vcd-orig" ]] && ! grep -q 'Vice City After Dark' "$dest" 2>/dev/null; then
    info "preserving existing $dest as $dest.vcd-orig"
    run cp -a "$dest" "$dest.vcd-orig"
  fi
  info "install $dest"
  run mkdir -p "$(dirname "$dest")"
  run cp "$src" "$dest"
}

parse_common_flags() {
  for a in "$@"; do
    case "$a" in
      -n|--dry-run) DRY_RUN=1 ;;
    esac
  done
  export DRY_RUN
}
