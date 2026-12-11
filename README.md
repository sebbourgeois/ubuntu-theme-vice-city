# Vice City After Dark

A dark, Miami-after-sunset desktop identity for Ubuntu GNOME — midnight plum surfaces, restrained
neon-pink accents, lavender, cyan and mint for state — built as reproducible, reversible
infrastructure-as-code. Purely aesthetic inspiration: no game branding, logos or characters.

| | |
|---|---|
| **Supported** | Ubuntu 26.04 LTS, GNOME Shell 50 (Wayland). Earlier GNOME (≥ 48) probably works; extension pins may differ. |
| **Shell** | Bash (unchanged as login shell). No Zsh. |
| **Repository** | <https://github.com/sebbourgeois/ubuntu-theme-vice-city> |
| **Privileges** | `sudo` only for `apt install` of missing packages. Everything else is user-level (`~/.local/share`, `~/.config`, dconf). No system files are modified. |

## Palette

Single source of truth: [`themes/palette.json`](themes/palette.json).

| Token | Hex | Use |
|---|---|---|
| `bg` | `#100D18` | Midnight — views, terminal background |
| `bg_alt` | `#1C1727` | Plum — windows, header bars, dock |
| `surface` | `#292035` | Deep purple — popovers, dialogs, cards |
| `pink` | `#FF6BAA` | Primary accent — selection, toggles, prompt |
| `lavender` | `#B794F6` | Secondary accent — paths, folders |
| `cyan` | `#65D9EB` | Information |
| `peach` | `#FFB88C` | Warnings, *unclassified* infra contexts |
| `mint` | `#70E1D2` | Success |
| `fg` | `#F1E8F7` | Primary text |
| `fg_muted` | `#A89BB5` | Secondary text |
| `red` | `#FF5370` | Errors, production badges |

All text/background pairs meet WCAG AA or better (see `reports/contrast.txt`).

## What it installs

| Layer | Choice | Notes |
|---|---|---|
| GTK3 + GNOME Shell theme | **ViceCity-Pink-Dark**, built from [Orchis](https://github.com/vinceliuice/Orchis-theme) `2026-07-07` (GPL-3.0) | Vendored tarball, SHA-256 pinned, recoloured from the palette by `themes/gtk/build-orchis.sh` |
| GTK4 / libadwaita | `~/.config/gtk-4.0/gtk.css` | Only libadwaita's public colour variables; dark-mode scoped |
| Icons | **Papirus-ViceCity** (user-level) | Inherits Papirus-Dark, violet folders via symlinks — no sudo, no edits to `/usr/share` |
| Cursor | Bibata Modern Classic | Dark cursor with white outline: visible on dark windows and bright wallpaper |
| Fonts | Inter Variable 11 (UI), JetBrains Mono 10.5 (editors), **Ubuntu Sans Mono 11 (terminal)** | Terminal icons come from JetBrainsMono Nerd Font v3.5.1 via a fontconfig fallback rule |
| Extensions | User Themes, **Blur my Shell v78**, **Vitals v86** (+ Ubuntu's Dock, Tiling Assistant, AppIndicators; existing Caffeine) | Pinned zips with SHA-256 in `configs/extensions/cache/` |
| Terminal | Ptyxis profile "Vice City After Dark" + palette | Original profile kept |
| Prompt | Starship (apt) | One line: user@host, full path, git branch/status, venv, duration, exit code |
| CLI | eza, bat, fd, fzf, zoxide, ripgrep, fastfetch, tealdeer, btop, jq | Opt-in names only; `ls`/`cat`/`cd`/`grep` unchanged |
| Wallpapers | 5 originals, 3584×2240 (16:10) | GNOME-native day/night schedule (no daemon) |

## Layout

```
ubuntu-theme-vice-city/
├── scripts/        install · backup · restore · update · verify · wallpapers · generate.py · lib.sh
├── themes/         palette.json · gtk/ (Orchis build, vendor tarball, gtk4 css) · icons/
├── terminal/       bash/vicecity.bash · starship/starship.toml · profiles/*.palette · environments.conf.example
├── fonts/          install-nerd-font.sh · fontconfig/
├── configs/        extensions/cache · fastfetch · btop
├── wallpapers/     originals/ · prompts/
├── backups/        timestamped snapshots (git-ignored)
└── reports/        verify reports, contrast table, final report
```

## Install / re-apply

```bash
git clone https://github.com/sebbourgeois/ubuntu-theme-vice-city.git
cd ubuntu-theme-vice-city
scripts/install.sh --dry-run     # see what would change
scripts/install.sh               # backup, then apply (idempotent)
scripts/install.sh --only terminal,apps --no-backup   # partial
```
The checkout can live anywhere; `~/.bashrc` gets one line pointing at it. If you move the
checkout, re-run `scripts/install.sh --only terminal` to update that line.
The Orchis source tarball and extension zips are not in git: the install downloads them and checks their SHA-256.
Then **log out and back in** once (Wayland loads new extensions only at login).


## Change colours

1. Edit `themes/palette.json`.
2. `scripts/install.sh --only generate,theme,appearance,terminal,apps --no-backup`
3. Open a new terminal; log out/in for the Shell theme.

`scripts/generate.py` renders: GTK4 css, Ptyxis palette, Starship config, fzf colours, fastfetch, btop.

## Prompt

```
sb@laptop ~/projects/infra  main:origin/main !2 +1 ?3 ⇡1 🐍 venv  󰅟 acme-prod (eu-west-1) ⚠ PROD  ⏱ 4s ✦1 ✗1 $
```
* One line, `add_newline = false`. Always shows `user@host` (root on a coral background, 󰣀 after the host over SSH) and the full path.
* Colours: mint user · peach host · cyan path · lavender branch · pink git counts · coral errors; `$` turns coral after a failing command.
* Git counts: `!` modified · `+` staged · `?` untracked · `✘` deleted · `»` renamed · `$` stashed · `=` conflicted · `⇡⇣` ahead/behind.
* Python venv, AWS profile/region, Terraform workspace, Kubernetes context/namespace — only when active.
  Kubernetes shows when `KUBECONFIG` is set, in k8s project folders, or after `kon` (`koff` hides).
* **Production marking**: edit `~/.config/vice-city/environments.conf` (machine-local, not in this repo), then `vcd-env-reload`.
  `prod` matches → coral `⚠ PROD`; `nonprod` → calm; **anything unclassified → peach `?`** (never assumed safe).
* No network calls, no credential reads; AWS/Terraform detection is pure Bash.
* **Git**: branch + status from local repo state only — no fetch, no network.
  To turn off: set `disabled = true` under `[git_branch]`/`[git_status]` in `scripts/generate.py`, re-run generate.

Toggles in `~/.config/vice-city/bash.conf`: prompt, fzf key bindings (Ctrl-R/Ctrl-T/Alt-C), zoxide (`z`), aliases, fastfetch-on-open (off).
Extra names: `bat`→batcat, `fd`→fdfind, `lx` (eza long), `lt` (tree), `ff` (fastfetch) — only if the name is free.

## Wallpapers

```bash
scripts/wallpapers.sh list | validate | prepare | status
scripts/wallpapers.sh apply midnight-vice     # one image, desktop + lock screen
scripts/wallpapers.sh auto                     # 07:00 sunset → 17:00 ocean-drive → 19:30 purple-horizon → 21:00 midnight-vice
```
**Add one:** drop `name.png` (≥ 1920×1200, ideally 16:10) into `wallpapers/originals/`, add `name` to
`NAMES` in `wallpapers.sh`, run `prepare` then `apply name`. Other aspect ratios are centre-cropped, never stretched.
Originals are never modified. Prompts for regeneration (ChatGPT / Nano Banana) live in `wallpapers/prompts/`.

## Update / verify

```bash
scripts/update.sh            # report: extension releases for your GNOME, Orchis/Nerd Font pins, apt
scripts/update.sh --apply    # install newer GNOME-compatible extensions (checksummed), rebuild
scripts/verify.sh --report   # automated checks + list of visual checks for you
```
Before a GNOME major upgrade, run `update.sh`: it warns when an extension has no release for the new version.

## Restore

```bash
scripts/restore.sh --list
scripts/restore.sh --dry-run                 # default target: newest *-pre-install backup
scripts/restore.sh                           # restores managed settings & files, removes the .bashrc line
scripts/restore.sh --backup original --purge # very first state; also delete installed themes/icons/fonts/extensions
```
Restore only touches keys/files this project manages, saves a `pre-restore` backup first, and never
removes packages (it prints the `apt remove` line if you want that).

## Known limitations

* **Ubuntu Dock** has no "floating gap" option; it is centred, auto-hiding, plum + blur. Upstream Dash to Dock
  would conflict with Ubuntu Dock, so it is not used.
* **Rounded Window Corners Reborn** skipped (extra per-window rendering; libadwaita apps are already rounded).
* **Clipboard Indicator** skipped (persistent clipboard history captures secrets).
* **Snap apps** (Firefox, Thunderbird, Snap Store) use their own bundled GTK theme and only follow dark mode/accent.
  Firefox content is unaffected by GTK themes.
* **GTK4 apps that hard-code colours** or non-libadwaita GTK4 apps may show stock Adwaita surfaces in places.
* **Login screen (GDM)** is intentionally not themed.
* Orchis targets Shell 48 CSS; its 2026-07-07 release states GNOME 50 fixes. If a Shell element looks off after a
  GNOME update, clear `user-theme name` (Tweaks → Appearance → Shell) — the default theme returns instantly.

## Troubleshooting

| Symptom | Fix |
|---|---|
| Shell looks broken after login | Tweaks → Extensions/Appearance → set Shell theme to Default, or `gsettings reset org.gnome.shell.extensions.user-theme name` |
| Login loop / shell crash | From a TTY (Ctrl+Alt+F3): `gnome-extensions disable blur-my-shell@aunetx` (and Vitals), then log in |
| Prompt missing | `VCD_PROMPT=1` in `~/.config/vice-city/bash.conf`; check `starship --version`; `rm ~/.cache/vice-city/*.bash` |
| Stray box characters in prompt | `fc-match 'Ubuntu Sans Mono:charset=f418'` must print *JetBrainsMono Nerd Font*; rerun `install.sh --only fonts` |
| Laggy animations | Blur my Shell → disable Overview blur first; panel/dock blur are static (cheap) |
| Wallpaper black | `scripts/wallpapers.sh status`; `scripts/wallpapers.sh apply vice-minimal` |

## License

[GPL-3.0](LICENSE), matching [Orchis](https://github.com/vinceliuice/Orchis-theme), from which the GTK and Shell theme is built.
Papirus icons (GPL-3.0), Bibata cursor (GPL-3.0), JetBrains Mono / Nerd Fonts (OFL-1.1) and the GNOME extensions keep
their own licenses; they are downloaded or installed from their upstreams, not redistributed here.
