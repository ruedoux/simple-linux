# user-setup

User dotfiles, theming, and management commands. Everything is self contained to an individual user.

## Quick Start

Run [setup.sh](setup.sh) to bootstrap a user environment:

```bash
/opt/simple-linux/user-setup/setup.sh
# or from repo root
./user-setup/setup.sh
```

Copies dotfiles via rsync (preserving wallpapers, user `bashrc-extension.sh`, Hyprland `user-overrides.lua`, and any user-added packages in `packages/`), starts PipeWire and HyprSunset user services, configures Hyprland autostart via `.bash_profile`, creates `hyprland-session.target` for session management, then runs `sl-user controller reload-all`.

Safe to run multiple times, but overrides most dotfiles (excluding wallpapers, `bashrc-extension.sh`, Hyprland `user-overrides.lua`, and user-added `.pkg.sh` files).

---

## Controller (`sl-user controller`)

Central management hub at `~/.config/simple-linux/commands/controller.sh`, reached via `sl-user controller`:

| Command | Description |
|---|---|
| `reload-all` | Full environment refresh; runs every step and exits non-zero if any failed |
| `update-packages` | Installs/updates all packages from `packages/` |
| `update-flatpacks` | Adds Flathub remote, updates all, installs packages from `SL_USER_FLATPAK_PACKAGES`, applies `SL_USER_FLATPAK_OVERRIDES` |
| `update-bashrc` | Rsyncs `.bashrc` to `~/.bashrc` (with `.bck` backup) |
| `update-python` | Installs Python via pyenv, sets global version, upgrades pip |
| `update-wallpaper --path <file>` | Set wallpaper, generate blurred variant via ImageMagick, reload hyprpaper, regenerate Material Design colors via matugen |
| `remove-wallpaper --name <name>` | Delete a stored wallpaper (not the active one) |
| `update-themes` | Set GTK/Qt gsettings, render all templates, run matugen. Quickshell picks up the changes itself |
| `switch-theme-mode` | Toggles `dark ↔ light` in `config.env`, re-themes everything |
| `config` | Opens `config.env` in `$EDITOR` |
| `reload-quickshell` | Kills and restarts the Quickshell desktop shell |
| `setup-dev-env` | Initializes containerd rootless + BuildKit, enables user services; also installs Roslyn LSP if dotnet is available |

---

## Configuration

All user-facing settings live in two files under `~/.config/simple-linux/`:

- **`config.default.env`** — managed defaults, sourced first and overwritten on update. Don't edit it.
- **`config.env`** — your overrides, sourced after `config.default.env` and never overwritten.

To change a setting, copy its line from `config.default.env` into `config.env` and edit the value:

```bash
# ~/.config/simple-linux/config.env
SL_THEME_MODE="light"
SL_KB_LAYOUT="us"
```

The defaults are shipped in `config.default.env`.

Run `sl-user controller config` to open `config.env` in `$EDITOR`. Change any value, then run `sl-user controller update-themes` to apply. A full `reload-all` picks up everything.

---

## Theming System

Theming is a matugen pipeline driven by a wallpaper image.

**Pipeline steps** (`sl-user controller update-themes`):

1. **GTK settings** — `gsettings` for GTK theme, color scheme, cursor, icon theme, font, UI scale
2. **Template rendering** — `envsubst` replaces all `${SL_*}` variables in config templates (Kitty, Qt, Kvantum, Hyprland env overrides, Quickshell settings)
3. **matugen** — `matugen image <wallpaper> --prefer saturation --mode <dark|light>` extracts colors into `colors.css` and `colors.conf`
4. **Reload** — Quickshell applies new colors live from `colors.json`, and reloads itself if `Settings.qml` changed

Rendered files (e.g. `Settings.qml`, `kitty.conf`, `colors.lua`) are not in the repo: edit the templates instead.

Monitors need no rendering step of their own. `hyprland/monitors.lua` reads `SL_MONITOR_ORDER`, `SL_MAIN_MONITOR` and `SL_WORKSPACE_COUNT` directly. Each `SL_MONITOR_ORDER` entry is `NAME[:SCALE][:DIRECTION][:MODE]`, e.g. `HDMI-A-1:0.67::2560x1440@144`. Run `hyprctl monitors all` to see names and modes.

---

## User level Package Manager (`sl-user package`)

A user-level package manager for small tools, themes, and utilities. Everything installs into `$HOME` — no root, no sudo. Designed as an AUR replacement for packages where root is overkill: icon themes, cursor themes, CLI tools, font sets.

### Package Format (`.pkg.sh`)

Follows PKGBUILD conventions.

### Commands

```bash
sl-user package install <package-file> # Install
sl-user package install <package-file> --force # Reinstall regardless of version
sl-user package uninstall <package-file|package-name> # Remove all tracked files (file or bare name)
sl-user package list # List installed packages + versions
```

### Safety Features

| Feature | Detail |
|---|---|
| **Checksum verification** | All downloads verified against `sha256sums` |
| **Path traversal protection** | Rejects `..`, `../`, absolute paths, and newlines in paths |
| **File conflict detection** | Refuses to overwrite files owned by a different package |
| **Manifest tracking** | Every installed file recorded in `~/.local/share/install-package/db/` |
| **Orphan cleanup** | On version change, removes files no longer in the new version |
| **Empty directory pruning** | Cleans directories left empty after removal |


---

## CLI Toolkit (`sl-user toolset`)

Available on PATH from `.bashrc`. Dispatch subcommands:

| Subcommand | Description |
|---|---|
| `backup` | Restic backup (local, remote, push, pull). Accepts a `--config <file>` flag pointing to a standalone JSON config with repository details. |
| `containers` | nerdctl container management via compose: `up-all`, `down-all`, `up`, `down`, `restart` (with host side health checks via labels). |
| `git-switch` | Switch git accounts and SSH keys per session. Reads profiles from a configurable directory. |
| `agent <claudecode\|opencode>` | Run a coding agent in a container with the current directory mounted. `--build` rebuilds the image first. |

Containers are defined solely in `compose.yaml`. To opt a service into a host-side
readiness check (waited on by `up`/`up-all`), add a `sl.healthcheck` label:

```yaml
services:
  myapp:
    image: ...
    labels:
      sl.healthcheck: "curl -sf http://localhost:8080/healthz"
```

The command runs on the host in a retry loop until it succeeds or times out.
Services without the label are started without waiting.

### Notifications

Notifications are managed at the system level (see `system-setup`). `smartd`
writes world-readable `.alert` files to `/var/lib/simple-linux/alerts`.
`sl-notifications` stores each reminder as a single `<name>.stamp` file
(`last` timestamp, `interval`, and `msg`). Create one with
`sl-notifications set <name> <seconds> <msg>`, restart its countdown with
`sl-notifications reset <name>`, delete it with
`sl-notifications remove <name>`, and inspect timers with
`sl-notifications list`. On every login, Quickshell runs
`sl-notifications notify`, which turns smartd alerts and any due reminder
into a desktop notification. A reminder fires on every login once its interval
has elapsed, until re-set (`sl-system-sync` resets "update" after updating).

Quickshell also runs `sl-notifications check-update` on startup — a read-only git check
of `/opt/simple-linux` that sends a desktop notification when a new version is
available, prompting you to run `sudo sl-system-sync`.

---

## Desktop Environment

| Component | Role |
|---|---|
| **Hyprland** | Lua-based Wayland compositor. Modular config split across `env`, `env-overrides`, `keybinds`, `colors`, `rules`, `monitors`, `workspaces`, `default-apps`, `user-overrides`. |
| **Quickshell** | Custom Qt/QML desktop shell — status bar (CPU, memory, network, volume), notification center, app menu with system actions, system tray, wallpaper browser. |
| **Hyprlock** | Lock screen with blurred wallpaper. |
| **Hypridle** | Idle daemon: dim screen → lock → DPMS off. |
| **Hyprsunset** | Night light / blue light filter. |
| **Kitty** | Terminal emulator (config generated from template with font and size from `config.env`). |
| **Yazi** | Terminal file manager with desktop entry for `kitty --class yazi -e yazi`. |
| **Fastfetch** | System info displayed on login. |
| **feh** | Lightweight image viewer. |
| **mpv** | Media player with custom config. |
| **Neovim** | Fully configured text editor (Lua init, plugin manager, LSP support). |
| **Oh My Posh** | Shell prompt themer, colored via matugen template. |
| **PipeWire** | Audio server. |
| **Qt5ct / Qt6ct** | Qt5/Qt6 color scheme configuration, colors generated by matugen. |
| **Kvantum** | SVG-based Qt theming engine (Catppuccin Mocha/Latte Mauve variants). |

GTK theming uses `adw-gtk3` (dark/light toggled by `SL_THEME_MODE`). Both GTK3 and GTK4 import `colors.css` generated by matugen.

