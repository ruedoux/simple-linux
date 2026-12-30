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

_reload_program() {
  local process="$1"
  local command="${2:-$1}"

  log_start "Started reloading '$command'"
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

  nohup $command >/dev/null 2>&1 &
  log_success "Finished reloading '$command'"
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

_wallpapers_next_index() {
  mkdir -p "$SL_WALLPAPERS_DIR"

  local used=()
  local f base
  for f in "$SL_WALLPAPERS_DIR"/wallpaper-*.*; do
    [ -e "$f" ] || continue
    base="$(basename "$f")"
    if [[ "$base" =~ ^wallpaper-([0-9]+)\.[^.]+$ ]]; then
      used+=("${BASH_REMATCH[1]}")
    fi
  done

  local idx=0
  while [[ " ${used[*]:-} " == *" $idx "* ]]; do
    idx=$((idx + 1))
  done
  echo "$idx"
}

_wallpapers_resolve() {
  local src="$1"

  if [ ! -f "$src" ]; then
    log_err "Error: File '$src' not found." >&2
    return 1
  fi

  mkdir -p "$SL_WALLPAPERS_DIR"

  local resolved_src wallpapers_dir_real
  resolved_src="$(realpath "$src")"
  wallpapers_dir_real="$(realpath "$SL_WALLPAPERS_DIR")"

  if [[ "$resolved_src" == "$wallpapers_dir_real"/* ]]; then
    local existing
    existing="$(basename "$resolved_src")"
    if [[ "$existing" =~ ^wallpaper-[0-9]+\.[^.]+$ ]]; then
      echo "$existing"
      return 0
    fi
  fi

  local ext="${src##*.}"
  [[ "$ext" == "$src" ]] && ext="png"

  local idx dest_name
  idx="$(_wallpapers_next_index)"
  dest_name="wallpaper-${idx}.${ext}"

  cp -f "$src" "$SL_WALLPAPERS_DIR/$dest_name"
  echo "$dest_name"
}

_run_matugen() {
  mkdir -p "$HOME/.config/oh-my-posh"
  matugen image "$WALLPAPER_DEST_PATH" --verbose --prefer saturation --mode "$SL_THEME_MODE"

  # Running Qt6 apps re-read their palette when a file appears or disappears in this directory
  rm "$(mktemp -p "$HOME/.config/qt6ct")"
}

_validate_config() {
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
  return 0
}

switch_theme_mode() {
  case "$SL_THEME_MODE" in
    light)
      toolset.update_config_variable "$SL_CONFIG_PATH" "SL_THEME_MODE" "dark"
      export SL_THEME_MODE="dark"
      ;;
    dark)
      toolset.update_config_variable "$SL_CONFIG_PATH" "SL_THEME_MODE" "light"
      export SL_THEME_MODE="light"
      ;;
  esac

  update_themes
}

update_packages() {
  local failed=0
  for pkg in "$SL_ROOT_DIR/packages/"*; do
    [ -e "$pkg" ] || continue
    local package_name
    package_name="$(basename "$pkg")"
    "$SL_ROOT_DIR/commands/package.sh" install "$SL_ROOT_DIR/packages/$package_name" || {
      log_err "Package failed: $package_name"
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

  SL_QT_THEME="$(
    case "$SL_THEME_MODE" in
      dark)  printf '%s' "$SL_QT_DARK_THEME" ;;
      light) printf '%s' "$SL_QT_LIGHT_THEME" ;;
    esac
  )"
  export SL_QT_THEME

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
  local name=""
  while [[ $# -gt 0 ]]; do
    case "$1" in
      -n|--name)
        name="$2"
        shift 2
        ;;
      -*)
        echo "Unknown option: $1"
        return 1
        ;;
      *)
        break
        ;;
    esac
  done

  if [ -z "$name" ]; then
    log_err "--name is required." >&2
    return 1
  fi

  if [ "$(cat "$SL_WALLPAPER_SELECTED_FILE")" == "$name" ]; then
    log_err "cannot delete current wallpaper"
    return 1
  fi

  rm -f "$SL_WALLPAPERS_DIR/$name"
}

update_wallpaper() {
  local WALLPAPER_BLURRED_DEST_PATH="$SL_ROOT_DIR/files/wallpaper-blurred.png"

  local wallpaper_override=""
  while [[ $# -gt 0 ]]; do
    case "$1" in
      -p|--path)
        wallpaper_override="$2"
        shift 2
        ;;
      -*)
        echo "Unknown option: $1"
        return 1
        ;;
      *)
        break
        ;;
    esac
  done

  local wallpaper_name=""
  if [ -n "${wallpaper_override:-}" ]; then
    wallpaper_name="$(_wallpapers_resolve "$wallpaper_override")" || return 1
    echo -n "$wallpaper_name" > "$SL_WALLPAPER_SELECTED_FILE";
  elif [ ! -f "$WALLPAPER_DEST_PATH" ] && [ -f "$SL_WALLPAPER_SELECTED_FILE" ]; then
    wallpaper_name="$(cat "$SL_WALLPAPER_SELECTED_FILE")"
  fi

  if [ -n "$wallpaper_name" ] && [ -f "$SL_WALLPAPERS_DIR/$wallpaper_name" ]; then
    rsync -a --delete "$SL_WALLPAPERS_DIR/$wallpaper_name" "$WALLPAPER_DEST_PATH"
  fi

  magick "$WALLPAPER_DEST_PATH" -scale 10% -blur 0x2.5 -scale 1000% "$WALLPAPER_BLURRED_DEST_PATH"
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

  # Install per-user flatpak extras from config.env
  if [[ -n "${SL_USER_FLATPAK_PACKAGES:-}" ]]; then
    local pkg
    for pkg in $SL_USER_FLATPAK_PACKAGES; do
      flatpak install flathub --user -y "$pkg"
    done
  fi

  # Apply per-app overrides from config.env
  if [[ -n "${SL_USER_FLATPAK_OVERRIDES:-}" ]]; then
    local entry app_id args
    for entry in $SL_USER_FLATPAK_OVERRIDES; do
      app_id="${entry%%:*}"
      args="${entry#*:}"
      flatpak override "$app_id" --user $args
    done
  fi
}

setup_containers() {
  containerd-rootless-setuptool.sh install
  containerd-rootless-setuptool.sh install-buildkit
  systemctl --user enable --now containerd
  systemctl --user enable --now buildkit
}

_install_roslyn() {
  eval "dotnet tool install --global roslyn-language-server --prerelease 2>/dev/null || dotnet tool update --global roslyn-language-server --prerelease"
}

setup_dev_env() {
  if command -v dotnet &>/dev/null; then
    run_step _install_roslyn "installing roslyn-language-server (dotnet global tool)"
  else
    log_warn "dotnet SDK not found — skipping Roslyn install. Set ENABLE_DEV_EXTRAS=true in settings.env and re-run the system setup."
  fi

  if command -v containerd &>/dev/null || command -v nerdctl &>/dev/null; then
    run_step setup_containers "setting up containers (containerd + buildkit rootless)"
  else
    log_warn "containerd/nerdctl not found — skipping container setup. Set ENABLE_DEV_EXTRAS=true in settings.env and re-run the system setup."
  fi
}

# Runs every step even if an earlier one failed, then reports overall status.
# No "run_step ... ||" here: that would disable errexit inside the step.
reload_all() {
  set +e
  local failed=0
  run_step update_bashrc "updating bashrc"
  ((failed += $?))
  run_step update_yazi_desktop "installing yazi desktop entry"
  ((failed += $?))
  run_step update_packages "updating packages"
  ((failed += $?))
  run_step update_python "updating python (pyenv)"
  ((failed += $?))
  run_step update_flatpacks "updating flatpacks"
  ((failed += $?))
  run_step update_wallpaper "updating wallpaper"
  ((failed += $?))
  run_step update_themes "updating themes"
  ((failed += $?))
  run_step _reload_program "restarting quickshell" qs
  ((failed += $?))

  if [[ $failed -gt 0 ]]; then
    log_err "$failed step(s) failed, see above"
    return 1
  fi
}

usage() {
  local cmd="${SL_USER_CMD:-sl-user controller}"
  echo "Usage:"
  echo "  $cmd reload-all"
  echo "  $cmd config"
  echo "  $cmd reload-quickshell"
  echo "  $cmd update-packages"
  echo "  $cmd update-bashrc"
  echo "  $cmd update-python"
  echo "  $cmd update-themes"
  echo "  $cmd update-flatpacks"
  echo "  $cmd update-wallpaper --path [path]"
  echo "  $cmd remove-wallpaper --name [name]"
  echo "  $cmd switch-theme-mode"
  echo "  $cmd setup-dev-env"
}

case "$SL_THEME_MODE" in
  dark|light) ;;
  *)
    log_err "Unknown theme mode '$SL_THEME_MODE', pick one of [dark/light]"
    return 1
    ;;
esac

_validate_config || exit 1

case "${1:-}" in
  reload-all)
    shift
    run_step reload_all "reloading user profile"
    ;;
  config)
    shift
    $EDITOR "$SL_ROOT_DIR/config.env"
    ;;
  reload-quickshell)
    shift
    _reload_program qs
    ;;
  update-packages)
    shift
    run_step update_packages "updating packages"
    ;;
  update-bashrc)
    shift
    run_step update_bashrc "updating .bashrc"
    ;;
  update-python)
    shift
    run_step update_python "updating python (pyenv)"
    ;;
  update-themes)
    shift
    run_step update_themes "updating themes"
    ;;
  update-wallpaper)
    shift
    run_step update_wallpaper "updating wallpaper" "$@"
    _run_matugen
    ;;
  update-flatpacks)
    shift
    run_step update_flatpacks "updating flatpacks"
    ;;
  remove-wallpaper)
    shift
    run_step remove_wallpaper "removing wallpaper" "$@"
    ;;
  switch-theme-mode)
    shift
    run_step switch_theme_mode "switching theme mode"
    ;;
  setup-dev-env)
    shift
    run_step setup_dev_env "setting up dev environment"
    ;;
  *)
    usage
    exit 1
    ;;
esac
