# Changelog

## 1.1.0 — 2026-12-11

### Changed
- Starship prompt is now a one-liner modelled on the user's other config: always shows `user@host`, full path, branch with remote, detailed git counts (`!2 +1 ?3 ⇡1`), 🐍 venv, ⏱ duration, ✦ jobs, ✗ exit code, `$` prompt character. Colours mapped to the palette (mint user, peach host, cyan path, lavender branch, pink git status, coral errors). Prod/nonprod infra markers kept. Previous config in `backups/20261211-starship/`.

## 1.0.0 — 2026-12-10

Initial implementation on Ubuntu 26.04.1 / GNOME Shell 50.1 (Wayland).

### Added
- `themes/palette.json` design tokens; `scripts/generate.py` renders GTK4, Ptyxis, Starship, fzf, fastfetch, btop configs.
- ViceCity-Pink-Dark GTK3 + Shell theme (Orchis 2026-07-07, vendored + SHA-256, recoloured, compact panel).
- Papirus-ViceCity user icon theme (violet folders), Bibata Modern Classic cursor, Inter / JetBrains Mono fonts.
- JetBrainsMono Nerd Font v3.5.1 (checksum-verified, user-level).
- Extensions: User Themes enabled; Blur my Shell v78, Vitals v86 installed (pinned zips). Vitals public-IP polling disabled.
- Ubuntu Dock restyle, Tiling Assistant 8 px gaps.
- Ptyxis "Vice City After Dark" profile + palette (original profile kept).
- Starship two-line prompt with prod/nonprod/unclassified marking for AWS, Terraform, Kubernetes; git modules disabled pending approval.
- Optional CLI tooling: eza, bat, fd, fzf, zoxide, ripgrep, fastfetch, tealdeer.
- Five 16:10 wallpapers (GPT Image 2.6 via Higgsfield) + prompts; GNOME-native day/night schedule.
- Scripts: install, backup, restore, update, verify, wallpapers — idempotent, `--dry-run`.

### Changed
- Terminal font: Ubuntu Sans Mono 11 instead of JetBrains Mono Nerd Font 11 (felt too widely spaced);
  icons kept through a fontconfig fallback rule (`fonts/fontconfig/60-vice-city-terminal.conf`).
- Ptyxis palette now sets window-frame colours (TitlebarBackground/Foreground, Superuser, Remote, Bell, Cursor).
- Pre-existing Ptyxis profile switched from "Matrix" to the Vice City palette so restored tabs match (user-approved; reverted by restore.sh).
- Git branch/status enabled in the prompt (user-approved 2026-12-10).
- Added gir1.2-gtop-2.0 (Vitals needs it for the storage sensor; showed "No data" without it).
- Shell theme: appended overrides for Ubuntu Yaru's `!important` panel rules (top bar was forced to #131313).
- lib.sh `gset`: also writes keys that only had defaults (Ubuntu Dock ignored its BOTTOM default and stayed on the left).
- Dock confirmed at the bottom, centred and floating; top bar confirmed midnight-tinted (screenshot checks via the desktop portal).
