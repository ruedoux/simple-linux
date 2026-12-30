# simple-linux

Takes a machine from the Arch ISO to a themed Hyprland desktop, and keeps it updated.

- **[system-setup/](system-setup/README.md)**: Arch installer and system updates (root)
- **[user-setup/](user-setup/README.md)**: dotfiles, theming, user level package manager and CLI tools (no root)

<p align="center">
  <img src="preview-light.webp" width="48%" alt="Simple Linux — Light theme">
  &nbsp;
  <img src="preview-dark.webp" width="48%" alt="Simple Linux — Dark theme">
</p>

## Features

- LUKS2 encrypted Btrfs, Unified Kernel Images without a bootloader, Secure Boot with custom keys
- Light and dark themes generated from the wallpaper with matugen
- Quickshell desktop shell: bar, notifications, app menu, wallpaper browser
- PKGBUILD style packages installed into `$HOME`
- Tools for backups, containers, git accounts and coding agents

[Wallpaper attributions](user-setup/.config/simple-linux/files/README.md)
