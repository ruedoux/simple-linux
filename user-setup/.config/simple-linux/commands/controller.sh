#!/usr/bin/env bash
set -euo pipefail

SL_ROOT_DIR="$(dirname "$(dirname "$(realpath "${BASH_SOURCE[0]}")")")"
export SL_ROOT_DIR
export SL_TEMPLATE_DIR="$SL_ROOT_DIR/templates"
export SL_TEMPLATES_JSON="$SL_TEMPLATE_DIR/templates.json"
export SL_WALLPAPERS_DIR="$SL_ROOT_DIR/files/wallpapers"
export SL_WALLPAPER_SELECTED_FILE="$SL_WALLPAPERS_DIR/.selected"
export SL_CONFIG_DEFAULT_PATH="$SL_ROOT_DIR/config.default.env"
export SL_CONFIG_PATH="$SL_ROOT_DIR/config.env"
export WALLPAPER_DEST_PATH="$SL_ROOT_DIR/files/wallpaper.png"
export SL_LOG_FILE="${SL_LOG_FILE:-$SL_ROOT_DIR/sl-user.log}"
source "$SL_ROOT_DIR/.sl-lib.sh"
load_config

# If not running in a terminal (e.g. via nohup or triggered by another process),
# redirect all output to log file to prevent nohup.out creation
if [[ ! -t 1 ]]; then
  exec >> "$SL_LOG_FILE" 2>&1
fi

# Each command runs the function of the same name, with _ instead of -.
COMMANDS=(
  "reload-all"
  "config"
  "reload-quickshell"
  "update-packages"
  "update-bashrc"
  "update-python"
  "update-themes"
  "update-flatpacks"
  "update-wallpaper [--path <file>]"
  "remove-wallpaper --name <name>"
  "switch-theme-mode"
  "setup-dev-env"
)

RELOAD_ALL_STEPS=(
  update-bashrc
  update-yazi-desktop
  update-packages
  update-python
  update-flatpacks
  apply-wallpaper
  update-themes
  reload-quickshell
)

run_command() {
  local name="$1"
  shift
  run_step "${name//-/_}" "$name" "$@"
}

# Prints the value of a command's only option, or nothing if it wasn't given.
_option_value() {
  local long="$1" short="$2"
  shift 2
  case "${1:-}" in
    "") ;;
    "$long"|"$short") echo "${2:?$1 needs a value}" ;;
    *) log_err "Unknown option: $1"; return 1 ;;
  esac
}

_reload_program() {
  local process="$1"

  log_start "Started reloading '$process'"
  if pgrep -x "$process" >/dev/null; then
    pkill "$process" || true

    for _ in {1..50}; do
      if ! pgrep -x "$process" >/dev/null; then
        break
      fi
      sleep 0.1
    done

    if pgrep -x "$process" >/dev/null; then
      pkill -9 "$process" || true
    fi
  fi

  nohup "$process" >/dev/null 2>&1 &
  log_success "Finished reloading '$process'"
}

_render_templates() {
  local sl_vars
  sl_vars="$(compgen -A variable | grep '^SL_' | sed 's/^/${/;s/$/}/' | tr '\n' ' ')"

  local src dest
  while IFS=$'\t' read -r src dest; do
    [ -z "$src" ] && continue

    src="$(echo "$src" | envsubst)"
    dest="$(echo "$dest" | envsubst)"
    if [ ! -f "$src" ]; then
      log_warn "template not found: $src"
      continue
    fi

    mkdir -p "$(dirname "$dest")"
    envsubst "$sl_vars" < "$src" > "$dest"
    log_ok "Exported: $src -> $dest"
  done < <(jq -r 'to_entries[] | "\(.key)\t\(.value)"' "$SL_TEMPLATES_JSON")
}

# Copies a new wallpaper into the collection and prints its name there.
_store_wallpaper() {
  local src
  src="$(realpath "$1")"

  if [ ! -f "$src" ]; then
    log_err "File '$src' not found."
    return 1
  fi

  mkdir -p "$SL_WALLPAPERS_DIR"
  local name
  name="$(basename "$src")"

  if [[ "$(dirname "$src")" != "$(realpath "$SL_WALLPAPERS_DIR")" || ! "$name" =~ ^wallpaper-[0-9]+\.[^.]+$ ]]; then
    local extension="png" index=0
    [[ "$name" == *.* ]] && extension="${name##*.}"
    while compgen -G "$SL_WALLPAPERS_DIR/wallpaper-$index.*" >/dev/null; do
      index=$((index + 1))
    done
    name="wallpaper-$index.$extension"
    cp -f "$src" "$SL_WALLPAPERS_DIR/$name"
  fi

  echo "$name"
}

_run_matugen() {
  mkdir -p "$HOME/.config/oh-my-posh"
  matugen image "$WALLPAPER_DEST_PATH" --verbose --prefer saturation --mode "$SL_THEME_MODE"

  # Running Qt6 apps re-read their palette when a file appears or disappears in this directory
  rm "$(mktemp -p "$HOME/.config/qt6ct")"
}

_validate_config() {
  if [[ "$SL_THEME_MODE" != "dark" && "$SL_THEME_MODE" != "light" ]]; then
    log_err "Unknown theme mode '$SL_THEME_MODE', pick one of [dark/light]"
    return 1
  fi

  local var val
  for var in SL_WORKSPACE_COUNT SL_NOTIFICATION_TIMEOUT_MS SL_FONT_SIZE; do
    val="${!var:-}"
    if ! [[ "$val" =~ ^[0-9]+$ ]] || [ "$val" -lt 1 ]; then
      log_err "Invalid $var='$val' in $SL_CONFIG_PATH — must be a positive integer"
      return 1
    fi
  done

  for var in SL_QS_SCALE SL_UI_SCALE; do
    val="${!var:-}"
    if ! awk -v n="$val" 'BEGIN { exit !(n ~ /^[0-9]+([.][0-9]+)?$/ && n + 0 > 0) }'; then
      log_err "Invalid $var='$val' in $SL_CONFIG_PATH — must be a positive number"
      return 1
    fi
  done
}

config() {
  "${EDITOR:-nvim}" "$SL_CONFIG_PATH"
}

reload_quickshell() {
  _reload_program qs
}

switch_theme_mode() {
  local new_mode="dark"
  [[ "$SL_THEME_MODE" == "dark" ]] && new_mode="light"

  toolset.update_config_variable "$SL_CONFIG_PATH" "SL_THEME_MODE" "$new_mode"
  SL_THEME_MODE="$new_mode"
  update_themes
}

update_packages() {
  local failed=0 pkg
  for pkg in "$SL_ROOT_DIR/packages/"*; do
    [ -e "$pkg" ] || continue
    "$SL_ROOT_DIR/commands/package.sh" install "$pkg" || {
      log_err "Package failed: $(basename "$pkg")"
      failed=1
    }
  done
  return "$failed"
}

update_bashrc() {
  rsync -a --backup --suffix=".bck" "$SL_ROOT_DIR/.bashrc" "$HOME/.bashrc"
}

update_yazi_desktop() {
  mkdir -p "$HOME/.local/share/applications"
  cat > "$HOME/.local/share/applications/yazi.desktop" << EOF
[Desktop Entry]
Type=Application
Name=Yazi File Manager
Exec=${SL_TERMINAL} --class yazi -e yazi %U
Terminal=false
Categories=System;FileTools;FileManager;
MimeType=inode/directory;
NoDisplay=true
EOF
  update-desktop-database "$HOME/.local/share/applications/"
}

update_themes() {
  local color_scheme="prefer-$SL_THEME_MODE"
  local gtk_theme="adw-gtk3-$SL_THEME_MODE"

  export SL_QT_THEME="$SL_QT_LIGHT_THEME"
  [[ "$SL_THEME_MODE" == "dark" ]] && SL_QT_THEME="$SL_QT_DARK_THEME"

  SL_FONT_SIZE_SCALED="$(awk -v s="$SL_FONT_SIZE" -v f="$SL_UI_SCALE" 'BEGIN { printf "%g", s * f }')"
  export SL_FONT_SIZE_SCALED

  # Hyprland can't start without these files, so generate them before anything that may fail
  _render_templates
  _run_matugen

  gtk-update-icon-cache -f "$HOME/.local/share/icons/$SL_ICON_THEME" || log_warn "Could not refresh icon cache for $SL_ICON_THEME"
  gsettings set org.gnome.desktop.interface gtk-theme "$gtk_theme"
  gsettings set org.gnome.desktop.wm.preferences theme "$gtk_theme"
  gsettings set org.gnome.desktop.interface color-scheme "$color_scheme"
  gsettings set org.gnome.desktop.interface cursor-theme "$SL_HYPRCURSOR_THEME"
  gsettings set org.gnome.desktop.interface icon-theme "$SL_ICON_THEME"
  gsettings set org.gnome.desktop.interface text-scaling-factor "$SL_UI_SCALE"
  gsettings set org.gnome.desktop.interface font-name "$SL_FONT $SL_FONT_SIZE"
}

remove_wallpaper() {
  local name
  name="$(_option_value --name -n "$@")"

  if [ -z "$name" ]; then
    log_err "--name is required."
    return 1
  fi

  if [ "$(cat "$SL_WALLPAPER_SELECTED_FILE")" == "$name" ]; then
    log_err "cannot delete current wallpaper"
    return 1
  fi

  rm -f "$SL_WALLPAPERS_DIR/$name"
}

# Without --path, reapplies the current wallpaper.
update_wallpaper() {
  apply_wallpaper "$@"
  _run_matugen
}

apply_wallpaper() {
  local path name=""
  path="$(_option_value --path -p "$@")"

  if [ -n "$path" ]; then
    name="$(_store_wallpaper "$path")"
    echo -n "$name" > "$SL_WALLPAPER_SELECTED_FILE"
  elif [ ! -f "$WALLPAPER_DEST_PATH" ] && [ -f "$SL_WALLPAPER_SELECTED_FILE" ]; then
    name="$(cat "$SL_WALLPAPER_SELECTED_FILE")"
  fi

  if [ -n "$name" ] && [ -f "$SL_WALLPAPERS_DIR/$name" ]; then
    rsync -a "$SL_WALLPAPERS_DIR/$name" "$WALLPAPER_DEST_PATH"
  fi

  magick "$WALLPAPER_DEST_PATH" -scale 10% -blur 0x2.5 -scale 1000% "$SL_ROOT_DIR/files/wallpaper-blurred.png"
  _reload_program hyprpaper
}

_init_pyenv() {
  export PYENV_ROOT="${PYENV_ROOT:-$HOME/.pyenv}"
  if [[ -x "$PYENV_ROOT/bin/pyenv" ]]; then
    eval "$("$PYENV_ROOT/bin/pyenv" init - bash)" || log_warn "pyenv init reported an error"
  else
    log_warn "pyenv not found at $PYENV_ROOT/bin/pyenv — run update-packages first"
  fi
}

update_python() {
  _init_pyenv
  if ! command -v pyenv >/dev/null 2>&1; then
    log_warn "pyenv not installed — skipping python setup"
    return 0
  fi
  pyenv install --skip-existing "$SL_PYENV_PYTHON_VER"
  pyenv global $SL_PYENV_PYTHON_VER
  pip install --upgrade pip
  which python
  which pip
  python --version
}

update_flatpacks() {
  flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
  flatpak update

  local pkg
  for pkg in ${SL_USER_FLATPAK_PACKAGES:-}; do
    flatpak install flathub --user -y "$pkg"
  done

  # Entries look like "app.id:--flag"
  local entry
  for entry in ${SL_USER_FLATPAK_OVERRIDES:-}; do
    flatpak override "${entry%%:*}" --user "${entry#*:}"
  done
}

_setup_containers() {
  containerd-rootless-setuptool.sh install
  containerd-rootless-setuptool.sh install-buildkit
  systemctl --user enable --now containerd
  systemctl --user enable --now buildkit
}

_install_roslyn() {
  dotnet tool install --global roslyn-language-server --prerelease 2>/dev/null \
    || dotnet tool update --global roslyn-language-server --prerelease
}

setup_dev_env() {
  if command -v dotnet &>/dev/null; then
    run_step _install_roslyn "installing roslyn-language-server (dotnet global tool)"
  else
    log_warn "dotnet SDK not found — skipping Roslyn install. Set ENABLE_DEV_EXTRAS=true in settings.env and re-run the system setup."
  fi

  if command -v containerd &>/dev/null || command -v nerdctl &>/dev/null; then
    run_step _setup_containers "setting up containers (containerd + buildkit rootless)"
  else
    log_warn "containerd/nerdctl not found — skipping container setup. Set ENABLE_DEV_EXTRAS=true in settings.env and re-run the system setup."
  fi
}

# Runs every step even if an earlier one failed, then reports overall status.
reload_all() {
  set +e
  local step failed=0
  for step in "${RELOAD_ALL_STEPS[@]}"; do
    # Not "run_command ... ||": that would disable errexit inside the step
    run_command "$step"
    ((failed += $?))
  done

  if [[ $failed -gt 0 ]]; then
    log_err "$failed step(s) failed, see above"
    return 1
  fi
}

usage() {
  echo "Usage:"
  printf '  sl-user controller %s\n' "${COMMANDS[@]}"
}

is_command() {
  local entry
  for entry in "${COMMANDS[@]}"; do
    [[ "${entry%% *}" == "$1" ]] && return 0
  done
  return 1
}

if ! is_command "${1:-}"; then
  usage
  exit 1
fi

# "config" must stay usable to repair an invalid config
[[ "$1" == "config" ]] || _validate_config || exit 1

run_command "$@"
