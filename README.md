<div align="center">
  <h1>Kanekira-Shell</h1>
  <p>
    A <strong>3-Mode Wayland desktop shell</strong> powered by <strong>Quickshell</strong> — uniting <strong>Serpantinum</strong>, <strong>Windows 11 (Waffle)</strong>, and <strong>Real Caelestia Shell</strong> with first-class support for both <strong>Niri</strong> and <strong>Hyprland</strong>.
  </p>
  <p>
    <a href="https://github.com/Chantha-Khemara-dev/Kanekira-Shell/blob/main/LICENSE.md">
      <img src="https://img.shields.io/badge/License-AGPLv3-blue.svg?style=for-the-badge" alt="AGPLv3 License" />
    </a>
  </p>
</div>

---

## Features

- **3-Mode Interactive Switcher (`Mod + Shift + W`)** — Floating smoked-glass blurred switcher (`Serpantinum`, `Windows 11`, `Caelestia`) with keyboard navigation (`← →`, `1 / 2 / 3`, `Enter`, `Esc`) and a clean icon-and-name transition overlay (`hypr-mode-toggle.sh`).
  - **Mode 1 — Serpantinum**: Floating dock with WhiteSur macOS icon styling & optional accent tinting, custom widgets, GlyphArt & custom wallpaper shaders, selectable lockscreen intro animations with blur, and festive bar faces/effects.
  - **Mode 2 — Windows 11 (Waffle UI)**: Fluent taskbar, Start menu, Action Center, Notifications, and dedicated Settings window.
  - **Mode 3 — Real Caelestia Shell**: Material 3 shell running natively on **Niri** (`caelestia-niri`) and **Hyprland** (`upstream`), integrated with:
    - **Nexus Settings Extensions**: Scale & size sliders (`Font`, `Padding`, `Spacing`, `Rounding`, `Border thickness/rounding`, `Bar width`, `Window preview size`, `Launcher item width/height`, `Sidebar/Utilities width`), live **Colour Schemes & Material 3 Variants** picker (`15` built-in schemes via `caelestia-cli`), and **Audio Visualiser (Cava)** controls.
    - **Smooth Performance**: Intel iGPU VAAPI hardware decode (`QSG_RHI_BACKEND=opengl`, `QSG_RENDER_LOOP=basic`), zero offscreen FBO copies on idle live video wallpapers, pre-cached `360px` video thumbnails + paginated wallpaper grid, debounced launcher preview, real-time throttled OSD volume/brightness sliders, crisp bar clock rendering, and scaled OS logo sizing.
    - **Wallpaper Sync**: Current wallpaper (including live video wallpapers) automatically syncs across all 3 modes.
- **Display Switcher (`Mod + P`)** — Quick Quickshell display & projector switcher (`display-switcher`).
- **Dual-Compositor First-Class Support (`Niri` & `Hyprland`)** — Automatically installs/updates layer rules (`caelestia-background` overview backdrop & `hypr-mode-switcher` dark blur), keybinds, and autostart configs for both **Niri** (`compositors/niri/`) and **Hyprland** (`compositors/hyprland/`), plus Sway & Mango templates.
- **Full Rice & Dotfiles Included** — Automatically deploys `serpantinum`, `caelestia-cli` (`~/.config/caelestia/cli.json`), **Waybar**, **Fish**, **Starship**, **Kitty**, **Alacritty**, **Fastfetch**, **Btop**, **Cava** (PipeWire `source = auto`), and **GTK 3/4** configs (existing user configs are backed up before replacement).
- **Audio & Gamma Daemons** — Integrates `serpantinum-audio` (PipeWire EQ & dynamic audio), `serpantinum-gamma` (blue light filter & schedule), and `serpantinum-core`.

---

## Quick Installation (Fresh Install)

Supports **Arch Linux** (and derivatives like CachyOS, EndeavourOS, Manjaro), **Fedora**, and **Void Linux** on both **Niri** and **Hyprland**.

### Option 1: One-Line Automated Installer (Recommended)

Run the interactive installer (lets you choose compositor, SDDM theme, and wallpapers):

```bash
curl -fsSL https://raw.githubusercontent.com/Chantha-Khemara-dev/Kanekira-Shell/main/install/get.sh | bash
```

Or run non-interactively with defaults (`niri` & `hyprland` configs):

```bash
curl -fsSL https://raw.githubusercontent.com/Chantha-Khemara-dev/Kanekira-Shell/main/install/get.sh | bash -s -- --yes
```

### Option 2: Manual Git Clone

```bash
git clone https://github.com/Chantha-Khemara-dev/Kanekira-Shell.git ~/.config/quickshell/serpantinum
cd ~/.config/quickshell/serpantinum
./install/install.sh
```

> [!TIP]
> Run `./install/install.sh --help` for options (`-y`, `-c hyprland`, `-c niri`, `--no-sddm`, `--minimal-wallpapers`).

---

## Updating an Existing Install

Update in-place without losing your personal configs (automatically pulls the latest scripts, 3-Mode switcher, Caelestia patches, Cava config, and Niri/Hyprland blur rules):

```bash
curl -fsSL https://raw.githubusercontent.com/Chantha-Khemara-dev/Kanekira-Shell/main/update.sh | bash
```

Or from your terminal:

```bash
kanekira-update
```

---

## Running & Keybinds

The installer symlinks helpers into `~/.local/bin/`: `serpantinum`, `serpantinumd`, `hypr-shell-start.sh`, `hypr-mode-toggle.sh`, `hypr-ui-cmd.sh`, `caelestia`, `display-switcher`, `niri-session-guard`, `setup-dual-niri-inir.sh`, and `sync-lockscreen-wallpaper`.

- **Start shell (mode-aware, Niri & Hyprland):** `hypr-shell-start.sh`
- **Open 3-Mode UI Switcher:** `hypr-mode-toggle.sh` (default bind: `Mod + Shift + W`)
- **Direct mode switch:** `hypr-mode-toggle.sh [serpantinum|win11|caelestia|cycle]`
- **Display switcher:** `display-switcher` (default bind: `Mod + P`)
- **Reload shell:** `hypr-ui-cmd.sh reload` (or `serpantinum reload`)

---

## Optional: Dual Niri Sessions (Official iNiR + Kanekira-Shell)

Want to run **Official iNiR** (with native `Update Now` support) alongside **Kanekira-Shell 3-Mode UI** on the same machine without their shells or configs ever overlapping?

### One-Line Automated Setup (Works whether you already have iNiR or not!)

```bash
curl -fsSL https://raw.githubusercontent.com/Chantha-Khemara-dev/Kanekira-Shell/main/dual-niri-setup.sh | bash
```

Or if you already installed Kanekira-Shell:

```bash
kanekira-update --dual-niri
```
*(or run `setup-dual-niri-inir.sh` directly)*

### What happens automatically
- **If you already have Official iNiR:** leaves `~/.config/niri/` untouched on **Niri 1**, places Kanekira-Shell on **Niri 2** (`~/.config/niri-2/`), and isolates both sessions.
- **If you do not have iNiR yet:** safely moves/prepares Kanekira-Shell in **Niri 2** (`~/.config/niri-2/`) first, automatically installs Official iNiR into **Niri 1** (`~/.config/niri/`), and creates both SDDM sessions (`Niri 1 (iNiR)` & `Niri 2 (Serpantinum)`).
- **Automatic protection during updates:** Whenever `iNiR` or `Niri 2` is detected, `kanekira-update` automatically targets `~/.config/niri-2/` and keeps `niri-session-guard` + systemd user drop-ins (`niri.service.d/10-profile-isolation.conf`, `inir.service.d/10-niri1-only.conf`) in sync — single-Niri users without iNiR remain on `~/.config/niri/` unchanged.
- Check Dual Niri status anytime with `kanekira-update --status`.

---

## Credits & License

Kanekira-Shell builds on [serpantinum](https://github.com/ilyamiro/serpantinum), [Caelestia shell](https://github.com/caelestia-dots/shell), and [caelestia-niri](https://github.com/tadeasf/caelestia-niri).

Copyright (C) 2026 Illia Miroshnichenko & Kanekira-Shell contributors.

Licensed under the GNU Affero General Public License version 3 (or any later version). See [LICENSE.md](LICENSE.md).
