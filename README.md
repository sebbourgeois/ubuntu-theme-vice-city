<div align="center">

<img src="docs/images/wallpapers-strip.jpg" alt="The five Vice City After Dark wallpapers, from sunset to midnight" width="100%">

# Vice City After Dark

[![Ubuntu 26.04](https://img.shields.io/badge/Ubuntu-26.04_LTS-FF6BAA?style=flat-square&logo=ubuntu&logoColor=white)](https://ubuntu.com)
[![GNOME 50](https://img.shields.io/badge/GNOME_Shell-50_(Wayland)-B794F6?style=flat-square&logo=gnome&logoColor=white)](https://www.gnome.org)
[![Bash](https://img.shields.io/badge/Shell-Bash-70E1D2?style=flat-square&logo=gnubash&logoColor=black)](terminal/bash/vicecity.bash)
[![License: GPL-3.0](https://img.shields.io/badge/License-GPL--3.0-65D9EB?style=flat-square)](LICENSE)

*A Miami-after-sunset desktop for Ubuntu GNOME, built as reproducible, reversible infrastructure-as-code.*

[Features](#features) • [Install](#install) • [Customise](#customise-the-colours) • [Prompt](#terminal-prompt) • [Wallpapers](#wallpapers) • [Restore](#restore) • [Troubleshooting](#troubleshooting)

</div>

Midnight plum surfaces, restrained neon-pink accents, with lavender, cyan and mint for state. Every colour in the
desktop comes from one palette file, every change is backed up first, and one command undoes all of it.

> [!NOTE]
> The look draws loosely on 1980s Miami. It includes no game branding, logos or characters.

## Features

- **One palette, everywhere.** Edit [`themes/palette.json`](themes/palette.json) once. The GTK3/4 apps, GNOME Shell, the terminal, the prompt and the CLI tools all pick up the change.
- **Safe to try.** Every script supports `--dry-run`, takes a timestamped backup before it changes anything, and is idempotent.
- **Easy to undo.** `restore.sh` restores only the settings and files this project manages. Changes you made since installing are kept.
- **User-level only.** `sudo` is used only for `apt install` of missing packages. Nothing is written to system files.
- **Pinned and verified.** The Orchis source, the GNOME extensions and the Nerd Font are pinned to exact versions, and their SHA-256 checksums are verified on download.
- **Accessible contrast.** Every text/background pair meets WCAG AA or better ([`reports/contrast.txt`](reports/contrast.txt)).
- **Production-aware prompt.** Production AWS, Terraform and Kubernetes contexts are flagged in coral. A context that matches no rule is shown in peach and never treated as safe.

## Palette

<img src="docs/images/palette.png" alt="Palette swatches: bg, bg_alt, surface, pink, lavender, cyan, peach, mint, fg, fg_muted, red">

| Token | Hex | Use |
|---|---|---|
| `bg` · `bg_alt` · `surface` | `#100D18` · `#1C1727` · `#292035` | Views and terminal · windows, header bars, dock · popovers, dialogs |
| `pink` | `#FF6BAA` | Primary accent: selection, toggles, prompt |
| `lavender` | `#B794F6` | Secondary accent: paths, folders |
| `cyan` · `mint` | `#65D9EB` · `#70E1D2` | Information · success |
| `peach` · `red` | `#FFB88C` · `#FF5370` | Warnings and unclassified infra · errors and production |
| `fg` · `fg_muted` | `#F1E8F7` · `#A89BB5` | Primary · secondary text |

## What it installs

| Layer | Choice | Notes |
|---|---|---|
| GTK3 + Shell theme | **ViceCity-Pink-Dark**, built from [Orchis](https://github.com/vinceliuice/Orchis-theme) `2026-07-07` | Vendored tarball, SHA-256 pinned, recoloured by `themes/gtk/build-orchis.sh` |
| GTK4 / libadwaita | `~/.config/gtk-4.0/gtk.css` | Uses only libadwaita's public colour variables, and applies only in dark mode |
| Icons | **Papirus-ViceCity** | Inherits Papirus-Dark, with violet folders added via symlinks |
| Cursor | Bibata Modern Classic | Dark with a white outline, so it stays visible on dark windows and bright wallpapers |
| Fonts | Inter Variable 11 · JetBrains Mono 10.5 · Ubuntu Sans Mono 11 (terminal) | Terminal icons come from the JetBrainsMono Nerd Font through a fontconfig fallback rule |
| Extensions | User Themes, **Blur my Shell v78**, **Vitals v86** | Pinned zips. Also restyles Ubuntu Dock and sets 8 px gaps in Tiling Assistant |
| Terminal | Ptyxis profile *Vice City After Dark* | Your original profile is kept |
| Prompt | [Starship](https://starship.rs) | Shows git status, Python venv, timings and production marking on one line |
| CLI | eza, bat, fd, fzf, zoxide, ripgrep, fastfetch, tealdeer, btop | Adds new command names only. `ls`, `cat`, `cd` and `grep` are unchanged |
| Wallpapers | 5 originals, 3584×2240 | Switched on a day/night schedule using GNOME's built-in timed backgrounds (no daemon) |

## Install

**Requirements:** Ubuntu 26.04 LTS with GNOME Shell 50 on Wayland, and Bash. GNOME 48 or later will probably work, but the pinned extension versions may differ.

```bash
git clone https://github.com/sebbourgeois/ubuntu-theme-vice-city.git
cd ubuntu-theme-vice-city
scripts/install.sh --dry-run     # preview every change
scripts/install.sh               # back up, then apply
```

Then **log out and back in** once. On Wayland, GNOME loads new extensions only at login.

> [!TIP]
> To run only some steps, pass them to `--only` (or exclude steps with `--skip`), for example
> `scripts/install.sh --only terminal,apps --no-backup`.
> The steps are `preflight`, `packages`, `backup`, `generate`, `fonts`, `theme`, `icons`, `extensions`,
> `appearance`, `shell`, `terminal`, `apps` and `wallpaper`.

The checkout can live anywhere: the installer adds one line to `~/.bashrc` that points at it. If you move the checkout, run
`scripts/install.sh --only terminal` again to update that line. The Orchis tarball and the extension zips are not stored in git: the installer
downloads them and verifies their checksums.

## Customise the colours

<img src="docs/images/pipeline.png" alt="palette.json and environments.conf feed generate.py, which renders GTK4, Ptyxis, Starship, fzf, fastfetch and btop configs; build-orchis.sh builds the GTK3 and Shell theme; install.sh applies everything">

1. Edit `themes/palette.json`.
2. Regenerate and apply:
   ```bash
   scripts/install.sh --only generate,theme,appearance,terminal,apps --no-backup
   ```
3. Open a new terminal to see the changes. Log out and back in to see the Shell theme change.

## Terminal prompt

```
sb@laptop ~/projects/infra  main:origin/main !2 +1 ?3 ⇡1 🐍 venv  󰅟 acme-prod (eu-west-1) ⚠ PROD  ⏱ 4s ✦1 ✗1 $
```

- **Colours:** the user is mint, the host peach, the path cyan, the branch lavender and git counts pink. Errors are coral, and the `$` turns coral after a failed command.
- **Git counts:** `!` modified · `+` staged · `?` untracked · `✘` deleted · `»` renamed · `$` stashed · `=` conflicted · `⇡⇣` ahead/behind. Read from the local repository only; the prompt never fetches.
- **Context:** the Python venv, AWS profile and region, Terraform workspace and Kubernetes context appear only while active. Kubernetes appears when `KUBECONFIG` is set, inside k8s project folders, or after you run `kon` (`koff` hides it).
- **Production marking:** list your environments in `~/.config/vice-city/environments.conf` (start from [`terminal/environments.conf.example`](terminal/environments.conf.example)), then run `vcd-env-reload`. A `prod` match shows a coral `⚠ PROD`, a `nonprod` match stays calm, and **anything unclassified shows a peach `?`**.

> [!IMPORTANT]
> The prompt makes no network calls and never reads credentials. AWS and Terraform detection is done in pure Bash.

Optional features are toggled in `~/.config/vice-city/bash.conf`: the prompt itself, fzf key bindings (<kbd>Ctrl</kbd>+<kbd>R</kbd>, <kbd>Ctrl</kbd>+<kbd>T</kbd>, <kbd>Alt</kbd>+<kbd>C</kbd>), zoxide (`z`), aliases, and fastfetch when a terminal opens (off by default).
The aliases are `bat` → batcat, `fd` → fdfind, `lx` (eza long listing), `lt` (tree) and `ff` (fastfetch). Each is defined only if that name isn't already taken.

## Wallpapers

| <img src="docs/images/wall-sunset-boulevard.jpg" width="160"> | <img src="docs/images/wall-ocean-drive.jpg" width="160"> | <img src="docs/images/wall-purple-horizon.jpg" width="160"> | <img src="docs/images/wall-midnight-vice.jpg" width="160"> | <img src="docs/images/wall-vice-minimal.jpg" width="160"> |
|:---:|:---:|:---:|:---:|:---:|
| `sunset-boulevard`<br>07:00 | `ocean-drive`<br>17:00 | `purple-horizon`<br>19:30 | `midnight-vice`<br>21:00 | `vice-minimal`<br>any time |

```bash
scripts/wallpapers.sh list | validate | prepare | status
scripts/wallpapers.sh apply midnight-vice     # desktop + lock screen
scripts/wallpapers.sh auto                    # day/night schedule above
```

To add a wallpaper, put `name.png` (at least 1920×1200, ideally 16:10) in `wallpapers/originals/` and add `name` to
`NAMES` in `scripts/wallpapers.sh`. Then run `prepare` and `apply name`. Images in other aspect ratios are centre-cropped, never stretched.
The prompts used to generate the originals are in [`wallpapers/prompts/`](wallpapers/prompts/), so you can regenerate them or create new ones.

## Update and verify

```bash
scripts/update.sh            # report extension releases for your GNOME, the pins, and apt
scripts/update.sh --apply    # install newer compatible extensions (checksummed), then rebuild
scripts/verify.sh --report   # run the automated checks and list the visual checks to do by hand
```

> [!WARNING]
> Run `scripts/update.sh` before you upgrade to a new major version of GNOME. It warns you about any extension that has no release for the new version.

## Restore

```bash
scripts/restore.sh --list
scripts/restore.sh --dry-run                  # default: newest *-pre-install backup
scripts/restore.sh                            # restore managed settings, remove the .bashrc line
scripts/restore.sh --backup original --purge  # first state; also delete installed themes, icons, fonts, extensions
```

Before it changes anything, `restore.sh` saves a `pre-restore` backup. It never removes packages; it prints the `apt remove` command for you to run if you want to.

> [!CAUTION]
> Backups in `backups/` hold dumps of your dconf settings and copies of your shell rc files. They are git-ignored, so keep them out of any public fork.

## Known limitations

- **Snap apps** (Firefox, Thunderbird, Snap Store) bundle their own GTK theme and only follow dark mode and the accent colour.
- **GTK4 apps that hard-code colours**, and GTK4 apps that don't use libadwaita, may show stock Adwaita surfaces in places.
- **The Ubuntu Dock** has no floating-gap option. It is centred, hides automatically, and has a plum background with blur. Dash to Dock isn't used because it would conflict with the Ubuntu Dock.
- **The login screen (GDM)** is intentionally left unthemed.
- Rounded Window Corners was skipped because it adds rendering work for every window. Clipboard Indicator was skipped because a persistent clipboard history captures secrets.
- Orchis targets the GNOME Shell 48 CSS. If a Shell element looks wrong after a GNOME update, reset the Shell theme to the default (see Troubleshooting).

## Troubleshooting

| Symptom | Fix |
|---|---|
| Shell looks broken after login | `gsettings reset org.gnome.shell.extensions.user-theme name` (restores the default Shell theme immediately) |
| Login loop or Shell crash | From a TTY (<kbd>Ctrl</kbd>+<kbd>Alt</kbd>+<kbd>F3</kbd>): `gnome-extensions disable blur-my-shell@aunetx` (and Vitals), then log in |
| Prompt missing | Set `VCD_PROMPT=1` in `~/.config/vice-city/bash.conf`, check `starship --version`, then `rm ~/.cache/vice-city/*.bash` |
| Box characters in the prompt | `fc-match 'Ubuntu Sans Mono:charset=f418'` must print *JetBrainsMono Nerd Font*. If it doesn't, run `scripts/install.sh --only fonts` |
| Laggy animations | In Blur my Shell, turn off the Overview blur first. The panel and dock blurs are static, so they cost little |
| Black wallpaper | `scripts/wallpapers.sh status`, then `scripts/wallpapers.sh apply vice-minimal` |

## Project layout

```
scripts/      install · backup · restore · update · verify · wallpapers · generate.py · lib.sh
themes/       palette.json · gtk/ (Orchis build, gtk4 css) · icons/
terminal/     bash integration · starship.toml · Ptyxis palette · environments.conf.example
fonts/        Nerd Font installer · fontconfig fallback rule
configs/      extension checksums · fastfetch · btop
wallpapers/   originals/ · prompts/
reports/      contrast table, verify reports
```

## Credits

The GTK and Shell theme is built from [Orchis](https://github.com/vinceliuice/Orchis-theme). The project also uses [Papirus](https://github.com/PapirusDevelopmentTeam/papirus-icon-theme) icons, the [Bibata](https://github.com/ful1e5/Bibata_Cursor) cursor, [JetBrains Mono](https://www.jetbrains.com/lp/mono/) / [Nerd Fonts](https://www.nerdfonts.com), [Blur my Shell](https://github.com/aunetx/blur-my-shell) and [Vitals](https://github.com/corecoding/Vitals).
Each keeps its own license, and all are downloaded from upstream rather than redistributed here.
