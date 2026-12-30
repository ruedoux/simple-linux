# user-setup

Dotfiles, theming and tools for a single user. Run it as user:

```bash
/opt/simple-linux/user-setup/setup.sh
```

Re-running it updates the dotfiles and **overwrites your changes to them**, except for:

- `~/.config/simple-linux/`: `config.env`, `bashrc-extension.sh`, wallpapers and packages you added
- `~/.config/hypr/hyprland/user-overrides.lua`

## Configuration

Copy what you want to change from `config.default.env` into `config.env`, both in `~/.config/simple-linux/`. The defaults file is overwritten on update.

```bash
sl-user controller config     # open config.env in $EDITOR
sl-user controller reload-all # apply everything
```

`SL_MONITOR_ORDER` is a comma separated list of `NAME[:SCALE][:DIRECTION][:MODE]`, for example: `HDMI-A-1:0.67::2560x1440@144`. `hyprctl monitors all` lists names and modes.

## Controller (`sl-user controller`)

| Command | Description |
|---|---|
| `reload-all` | Update packages, flatpaks and Python, then reapply all config and themes |
| `config` | Edit `config.env` |
| `switch-theme-mode` | Toggle dark and light |
| `update-themes` | Regenerate and apply themes |
| `update-wallpaper [--path <file>]` | Set the wallpaper and regenerate colors |
| `remove-wallpaper --name <name>` | Delete a stored wallpaper that isn't in use |
| `update-packages` | Install or update everything in `packages/` |
| `update-flatpacks` | Update flatpaks and install `SL_USER_FLATPAK_PACKAGES` |
| `update-python` | Install the configured Python version with pyenv |
| `update-bashrc` | Replace `~/.bashrc`, keeping a `.bck` backup |
| `reload-quickshell` | Restart the desktop shell |
| `setup-dev-env` | Set up rootless containers and the Roslyn language server |

## Theming

`update-themes` fills the templates in `~/.config/simple-linux/templates/` with your config, then matugen generates colors from the wallpaper using `~/.config/matugen/templates/`. Generated files such as `kitty.conf`, `colors.lua` and `Settings.qml` get overwritten. For edits I suggest editing this repo instead and running `setup.sh`.

## Packages (`sl-user package`)

Installs PKGBUILD style `.pkg.sh` files into `$HOME` without root. Downloads are checked against `sha256sums`, and installed files are tracked so they can be removed cleanly.

```bash
sl-user package install <package-file> [--force] # --force reinstalls the same version
sl-user package uninstall <package-file|package-name>
sl-user package list
```

See [packages/](.config/simple-linux/packages/) for examples.

## Tools (`sl-user toolset`)

| Command | Description |
|---|---|
| `backup [--remote\|--push\|--pull]` | Restic backups, configured with JSON files (see `backup --help`) |
| `containers <up\|down\|restart> -n <name>` | Manage one service from `compose.yaml` |
| `containers <up-all\|down-all>` | Manage all of them |
| `git-switch --account <name>` | Switch git identity and SSH key, run it as `eval "$(sl-user toolset git-switch --account <name>)"` |
| `agent <claudecode\|opencode> [--build]` | Run a coding agent in a container with the current directory mounted |

`git-switch` profiles live in `~/.config/git-accounts/<name>` and define `SSH_KEY`, `USER_NAME` and `USER_EMAIL`.

To make `containers` wait until a service is ready, add a label with a command to run on the host:

```yaml
labels:
  sl.healthcheck: "curl -sf http://localhost:8080/healthz"
```
