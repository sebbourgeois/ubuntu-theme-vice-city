# shellcheck shell=bash
# Vice City After Dark — interactive Bash integration.
#
# Sourced from ~/.bashrc by ONE guarded line (added by scripts/install.sh):
#   [ -r "<checkout>/terminal/bash/vicecity.bash" ] && . "<checkout>/terminal/bash/vicecity.bash"  # vice-city-desktop
#
# Guarantees:
#  * Interactive shells only — scripts, `bash -c`, scp/rsync and `ssh host cmd` are untouched.
#  * Never redefines existing commands (ls, cat, cd, grep, find stay standard).
#  * Adds to PROMPT_COMMAND, never replaces it; keeps history, aliases, PATH, completions.
#  * Per-prompt work is pure Bash (no subprocesses) apart from Starship itself.
#  * Personal toggles: ~/.config/vice-city/bash.conf (see bash.conf.example).

case $- in *i*) ;; *) return 0 ;; esac
[[ -n "${VCD_BASH_LOADED:-}" ]] && return 0
VCD_BASH_LOADED=1

# Checkout root = two levels above this file, wherever the repository was cloned.
_vcd_self="${BASH_SOURCE[0]}"; [[ "$_vcd_self" == */* ]] || _vcd_self="./$_vcd_self"
VCD_ROOT="${VCD_ROOT:-$(cd "${_vcd_self%/*}/../.." && pwd)}"; unset _vcd_self
VCD_CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/vice-city"
VCD_CONF="${XDG_CONFIG_HOME:-$HOME/.config}/vice-city"

# ---- user toggles (defaults) -----------------------------------------------
VCD_PROMPT=1            # Starship prompt
VCD_FZF_KEYS=1          # fzf Ctrl-R (history), Ctrl-T (files), Alt-C (cd)
VCD_ZOXIDE=1            # `z` / `zi` smart cd (does NOT replace cd)
VCD_ALIASES=1           # optional extra aliases below (never shadows existing commands)
VCD_FASTFETCH=0         # run fastfetch when a terminal opens
[[ -r "$VCD_CONF/bash.conf" ]] && . "$VCD_CONF/bash.conf"

[[ -r "$VCD_ROOT/terminal/bash/generated.bash" ]] && . "$VCD_ROOT/terminal/bash/generated.bash"

# ---- cached init scripts (avoid re-running `tool init` on every shell start) --
# _vcd_cached NAME BINARY CMD... : source CMD's output, cached until BINARY changes.
_vcd_cached() {
  local name="$1" bin="$2"; shift 2
  local f="$VCD_CACHE/$name.bash"
  if [[ ! -s "$f" || "$bin" -nt "$f" ]]; then
    mkdir -p "$VCD_CACHE" && "$@" > "$f.tmp" 2>/dev/null && mv -f "$f.tmp" "$f"
  fi
  [[ -s "$f" ]] && . "$f"
}

# ---- infrastructure context classification (pure Bash, no subprocess) -------
VCD_ENV_PROD=(); VCD_ENV_NONPROD=()
_vcd_load_envs() {
  VCD_ENV_PROD=(); VCD_ENV_NONPROD=()
  local f="$VCD_CONF/environments.conf" line k v item
  [[ -r "$f" ]] || return 0
  while IFS= read -r line || [[ -n "$line" ]]; do
    line="${line%%#*}"; [[ "$line" == *=* ]] || continue
    k="${line%%=*}"; v="${line#*=}"; k="${k//[[:space:]]/}"
    local -a items; IFS=',' read -r -a items <<< "$v"
    for item in "${items[@]}"; do
      item="${item#"${item%%[![:space:]]*}"}"; item="${item%"${item##*[![:space:]]}"}"
      [[ -z "$item" ]] && continue
      case "$k" in prod) VCD_ENV_PROD+=("$item") ;; nonprod) VCD_ENV_NONPROD+=("$item") ;; esac
    done
  done < "$f"
}
_vcd_classify() {  # prints prod|nonprod|unknown for $1
  local p
  for p in "${VCD_ENV_PROD[@]}";    do [[ "$1" == $p ]] && { REPLY=prod; return; }; done
  for p in "${VCD_ENV_NONPROD[@]}"; do [[ "$1" == $p ]] && { REPLY=nonprod; return; }; done
  REPLY=unknown
}
_vcd_set_ctx() {  # _vcd_set_ctx PREFIX VALUE  -> exports exactly one of PREFIX_{PROD,NONPROD,UNKNOWN}
  unset "${1}_PROD" "${1}_NONPROD" "${1}_UNKNOWN"
  [[ -z "$2" ]] && return
  _vcd_classify "${3:-$2}"
  case "$REPLY" in
    prod) export "${1}_PROD=$2" ;; nonprod) export "${1}_NONPROD=$2" ;; *) export "${1}_UNKNOWN=$2" ;;
  esac
}
_vcd_precmd() {
  # AWS: profile (+ region) from environment only. Never reads credentials files.
  local prof="${AWS_PROFILE:-${AWS_VAULT:-${AWS_DEFAULT_PROFILE:-}}}" reg="${AWS_REGION:-${AWS_DEFAULT_REGION:-}}"
  if [[ -n "$prof" ]]; then _vcd_set_ctx VCD_AWS "${prof}${reg:+ ($reg)}" "$prof"; else _vcd_set_ctx VCD_AWS ""; fi
  # Terraform: workspace from TF_WORKSPACE or .terraform/environment, only in Terraform dirs.
  local ws=""
  if [[ -n "${TF_WORKSPACE:-}" ]]; then ws="$TF_WORKSPACE"
  elif [[ -d .terraform ]]; then
    if [[ -r .terraform/environment ]]; then read -r ws < .terraform/environment; else ws=default; fi
  fi
  _vcd_set_ctx VCD_TF "$ws"
  # Window title (Ubuntu's default PS1 did this; Starship replaces PS1).
  printf '\e]0;%s@%s: %s\a' "$USER" "${HOSTNAME%%.*}" "${PWD/#$HOME/\~}"
}

vcd-env-reload() {
  _vcd_load_envs
  python3 -I "$VCD_ROOT/scripts/generate.py" --only starship >/dev/null && echo "environment rules reloaded"
}
kon()  { export VCD_K8S=1; }   # always show Kubernetes context in this shell
koff() { unset VCD_K8S; }

# ---- prompt -------------------------------------------------------------------
if [[ "$VCD_PROMPT" == 1 && "${TERM:-dumb}" != dumb ]] && command -v starship >/dev/null 2>&1; then
  _vcd_load_envs
  export STARSHIP_CONFIG="$VCD_ROOT/terminal/starship/starship.toml"
  export STARSHIP_LOG=error
  starship_precmd_user_func="_vcd_precmd"
  _vcd_cached starship-init "$(command -v starship)" starship init bash --print-full-init
fi

# ---- tools --------------------------------------------------------------------
if [[ "$VCD_ZOXIDE" == 1 ]] && command -v zoxide >/dev/null 2>&1; then
  _vcd_cached zoxide-init "$(command -v zoxide)" zoxide init bash --hook pwd   # provides z, zi
fi
if [[ "$VCD_FZF_KEYS" == 1 ]] && command -v fzf >/dev/null 2>&1; then
  _vcd_cached fzf-init "$(command -v fzf)" fzf --bash
  command -v fdfind >/dev/null 2>&1 && export FZF_DEFAULT_COMMAND='fdfind --type f --hidden --exclude .git' \
    && export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND" && export FZF_ALT_C_COMMAND='fdfind --type d --hidden --exclude .git'
fi

# ---- optional aliases (only names that are free; existing aliases/commands win) --
_vcd_alias() { alias "$1" >/dev/null 2>&1 || type -t "$1" >/dev/null 2>&1 || alias "$1=$2"; }
if [[ "$VCD_ALIASES" == 1 ]]; then
  command -v batcat >/dev/null 2>&1 && _vcd_alias bat 'batcat'          # Ubuntu names it batcat
  command -v fdfind >/dev/null 2>&1 && _vcd_alias fd 'fdfind'           # Ubuntu names it fdfind
  if command -v eza >/dev/null 2>&1; then
    _vcd_alias lx 'eza -lah --group-directories-first --icons=auto --time-style=long-iso'
    _vcd_alias lt 'eza --tree --level=2 --icons=auto --group-directories-first'
  fi
  _vcd_alias ff 'fastfetch'
fi
unset -f _vcd_alias

[[ "$VCD_FASTFETCH" == 1 && -z "${SSH_CONNECTION:-}" ]] && command -v fastfetch >/dev/null 2>&1 && fastfetch
