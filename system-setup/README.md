# system-setup

Installs Arch with Hyprland and keeps the system up to date.

| | |
|---|---|
| **Disk** | GPT: 2 GiB EFI, the rest is LUKS2 |
| **Filesystem** | Btrfs: `@`, `@home`, `@swap`, `@var_log`, `@var_cache_pacman` |
| **Boot** | Unified Kernel Images started directly by UEFI, signed with `sbctl` |
| **Firewall** | `nftables`, inbound denied by default |
| **Snapshots** | `timeshift` is installed, but you need to configure it |
| **Disk health** | `smartd` failures show up as desktop notifications |

## Install

You need UEFI, a network connection and Secure Boot in Setup Mode before step 4.

> **The target drive is completely wiped.** Back up your data first.

1. Boot the Arch ISO and clone the repo:

   ```bash
   git clone <repo-url> /tmp/simple-linux
   cd /tmp/simple-linux/system-setup
   ```

2. Set your options in `settings.env` (see [Settings](#settings)).

3. Install the base system. It asks for passwords, then reboots when done:

   ```bash
   ./setup.sh
   ```

   To skip the prompts, export `SETUP_LUKS_PASSWORD`, `SETUP_ROOT_PASSWORD` and `SETUP_PASSWORD_<admin user>`.

4. Log in as the admin user and install the desktop, drivers and packages:

   ```bash
   sudo sl-system sync
   ```

5. Set passwords for the other desktop users with `sudo passwd <user>`, then reboot.

6. Run [user-setup](../user-setup/README.md) as each desktop user.

## Settings

Copy what you want to change from `settings.default.env` into `settings.env`. The defaults file is overwritten on update, `settings.env` is not. After installation both are in `/etc/simple-linux/`.

| Setting | Description |
|---|---|
| `CHECKED` | Must be `"true"` or the installer won't run |
| `DRIVE` | Disk to install on, e.g. `/dev/nvme0n1` |
| `TIMEZONE`, `HOSTNAME`, `ADMIN_USER` | Basic system identity |
| `DESKTOP_USERS` | Users to create, with their groups |
| `ENABLE_GAMING` | Steam, gamescope and lact; only `GAMING_USERS` can run Steam |
| `ENABLE_DEV_EXTRAS` | Container, VM and development tools |
| `ADDITIONAL_PACKAGES` | Extra packages to install |

## Update

```bash
sudo sl-system sync             # update simple-linux (asks first) and the system, apply settings
sudo sl-system sync --no-update # same, without pacman -Syu
sudo sl-system sync --check     # only check for a new simple-linux version; exits 1 if there is one
```

You also get a notification at login when a new version is available.

## Reminders

Due reminders show up as notifications on every login until reset. A weekly `update` and a monthly `btrfs` reminder are built in, `sync` resets `update`.

```bash
sl-system notifications list
sudo sl-system notifications set <name> <seconds> <message>
sudo sl-system notifications reset <name>
sudo sl-system notifications remove <name>
```
