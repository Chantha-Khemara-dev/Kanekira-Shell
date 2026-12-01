<div align="center">
  <h1>Kanekira-Shell</h1>
  <p>
    A dual-mode Wayland desktop shell powered by <strong>Quickshell</strong> — combining the customized <strong>Serpantinum</strong> shell with a switchable <strong>Windows 11 (Waffle)</strong> UI, custom shaders, lockscreen intro animations, and a built-in display switcher.
  </p>
  <p>
    <a href="https://github.com/Chantha-Khemara-dev/Kanekira-Shell/blob/main/LICENSE.md">
      <img src="https://img.shields.io/badge/License-AGPLv3-blue.svg?style=for-the-badge" alt="AGPLv3 License" />
    </a>
  </p>
</div>

<div align="center">
  <img src="docs/assets/banner.png" alt="Kanekira-Shell" width="850" />
</div>

## Previews

| | |
|---|---|
| ![Preview 1](docs/assets/previews/preview_1.png) | ![Preview 2](docs/assets/previews/preview_2.png) |
| ![Preview 3](docs/assets/previews/preview_3.png) | ![Preview 4](docs/assets/previews/preview_4.png) |

---

## Features

- **Dual-Mode Shell (`Mod + Shift + W`)** — Seamlessly switch between **Mode 1 (Serpantinum)** and **Mode 2 (Windows 11 / Waffle UI)** behind a frosted transition overlay (`hypr-mode-toggle.sh`).
- **Display Switcher (`Mod + P`)** — Quick Quickshell display & projector switcher (`display-switcher`).
- **Lockscreen Intro Animations & Blur** — Selectable lockscreen intro effects (liquid drop, tile flip, glitch melt, shatter, page curl, ember burn, christmas blizzard) with adjustable backdrop blur.
- **Custom Shaders & Festive Theme** — GlyphArt wallpaper shader, festive/Christmas bar faces and effects, and per-module bar accent colors.
- **Multi-Compositor Support** — Includes full **Niri** (`config.kdl` + `config.d/`) and **Hyprland** (`hyprland.conf` + Lua config) setups, plus Sway and Mango templates in `compositors/`.
- **Full Rice & Dotfiles Included** — Automatically deploys `serpantinum` (`settings.json` & `win11-config.json`), **Waybar**, **Fish**, **Starship**, **Kitty**, **Alacritty**, **Fastfetch**, **Btop**, **Cava**, and **GTK 3/4** configs (existing configs are backed up to `~/.config/kanekira-backup/`).
- **Audio & Gamma Daemons** — Integrates `serpantinum-audio` (PipeWire EQ & dynamic audio), `serpantinum-gamma` (blue light filter & schedule), and `serpantinum-core`.

---

## Quick Installation

Supports **Arch Linux** (and derivatives like CachyOS, EndeavourOS, Manjaro), **Fedora** (and derivatives), and **Void Linux**.

### Option 1: One-Line Automated Installer (Recommended)

Run the interactive installer (lets you choose compositor, SDDM theme, and wallpapers):

```bash
curl -fsSL https://raw.githubusercontent.com/Chantha-Khemara-dev/Kanekira-Shell/main/install/get.sh | bash
```

Or run non-interactively with detected compositor defaults:

```bash
curl -fsSL https://raw.githubusercontent.com/Chantha-Khemara-dev/Kanekira-Shell/main/install/get.sh | bash -s -- --yes
```

> [!NOTE]
> To update later, simply run `kanekira-update` (or `serpantinum update`) in your terminal, or `curl -sL github.com/Chantha-Khemara-dev/Kanekira-Shell/raw/main/update.sh | bash`.

### Option 2: Manual Git Clone

```bash
git clone https://github.com/Chantha-Khemara-dev/Kanekira-Shell.git ~/.config/quickshell/serpantinum
cd ~/.config/quickshell/serpantinum
./install/install.sh
```

> [!TIP]
> You can also run `./install/install.sh --help` to see CLI flags such as `-y`, `-c hyprland`, `--no-sddm`, and `--minimal-wallpapers`.

---

## Running & Keybinds

The installer places `serpantinum`, `serpantinumd`, `hypr-shell-start.sh`, `hypr-mode-toggle.sh`, `hypr-ui-cmd.sh`, `display-switcher`, and `sync-lockscreen-wallpaper.py` into `~/.local/bin/`.

- **Start shell (mode-aware):** `hypr-shell-start.sh` (or `serpantinumd start` for Mode 1)
- **Toggle Mode 1 ↔ Mode 2:** `hypr-mode-toggle.sh` (default bind: `Mod + Shift + W`)
- **Display switcher:** `display-switcher` (default bind: `Mod + P`)
- **Reload shell:** `serpantinum reload` (or `hypr-ui-cmd.sh reload`)

---

## Credits & License

Kanekira-Shell is a customized fork of [serpantinum](https://github.com/ilyamiro/serpantinum) by Illia Miroshnichenko.

Copyright (C) 2026 Illia Miroshnichenko & Kanekira-Shell contributors.

This project is licensed under the GNU Affero General Public License version 3, or (at your option) any later version. See the [LICENSE.md](LICENSE.md) file for full details.
