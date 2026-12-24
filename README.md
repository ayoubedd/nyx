# nyx

NixOS + Home Manager flake for my laptop: a Hyprland desktop with a shell
written in Quickshell, hardened by default.

![Desktop](assets/images/doc/desktop.webp)

## Hardware

| Hostname | Machine                    | CPU       | RAM  | GPU     |
| -------- | -------------------------- | --------- | ---- | ------- |
| `x1`     | Lenovo X1 Carbon (9th Gen) | i7-1165G7 | 32GB | Iris Xe |

## Screenshots

| Tiling (Neovim, kitty)                    | Launcher                                      |
| ----------------------------------------- | --------------------------------------------- |
| ![Tiling](assets/images/doc/tiling.webp)  | ![Launcher](assets/images/doc/launcher.webp)  |

| Clipboard history                               | Control center                                            |
| ----------------------------------------------- | --------------------------------------------------------- |
| ![Clipboard](assets/images/doc/clipboard.webp)  | ![Control center](assets/images/doc/control-center.webp)  |

| Lock screen                                |
| ------------------------------------------ |
| ![Lock screen](assets/images/doc/lock.webp) |

## Features

### Desktop

- **Compositor**: Hyprland (Wayland), configured in Lua, with vim-style
  bindings and a scrolling layout.
- **Shell**: one Quickshell (QML) config draws the whole desktop:
  - bar with workspaces, media, network speed, battery, sound, Wi-Fi,
    Bluetooth, VPN and privacy indicators
  - launcher: apps, clipboard history, emoji, open windows
  - control center and notification center
  - dashboard: media player, weather, calendar, timers, system monitor,
    wallpaper picker
  - lock screen (password, fingerprint, YubiKey) and a matching greetd greeter
  - OSD, workspace overview, Alt-Tab, polkit and USB device prompts
  - screenshot tool with OCR and QR reading, screen recorder
- **Theming**: Stylix, one colour scheme for GTK, Qt, terminals, the browser
  and the shell.

### System

- **Kernel**: CachyOS (BORE, LTO, x86-64-v4), fetched from a binary cache.
- **Boot and disk**: Disko partitioning, XFS on LUKS, Secure Boot with
  lanzaboote, measured boot, TPM2 unlock with a PIN.
- **Power**: tuned profiles, thermald, battery charge limits.
- **Audio**: PipeWire with WirePlumber, optional noise-suppressed microphone.
- **Secrets**: sops-nix with an age key that only root can read.

### Security

- Firewall on with no open ports, no SSH server.
- DNS through a local routedns proxy over DoH and DoT.
- Proton VPN over WireGuard through NetworkManager, with an nftables kill
  switch.
- USBGuard blocks new USB devices until they are allowed from a prompt.
- Bluetooth pairing is accepted only for a pairing started from the panel.
- No passwordless way to root through `docker` or Nix `trusted-users`.
- LibreWolf with locked preferences and an extension allow-list.

### Tools

- **Shell**: zsh with atuin, zoxide, fzf, yazi and direnv.
- **Editor**: Neovim (lazy.nvim).
- **Terminal**: kitty.
- **Browsers**: LibreWolf (default), Firefox, Chromium.
- **Containers and VMs**: Docker (through `sudo`), QEMU, GNS3.

## Install

> **Prerequisite:** the sops age key must be available as root, at the path
> set in `hosts/<host>/sops.nix`, to decrypt credentials during install.

```bash
just prep-disk x1       # Wipe the disk, create partitions, LUKS and filesystems, mount them
just nix-os-install x1  # Install NixOS
# or both steps in one:
just install-nix x1
```

After the first boot, bind the disk to the TPM (asks for a PIN):

```bash
just tpm-enroll
```

## Daily use

| Command                    | What it does                                 |
| -------------------------- | -------------------------------------------- |
| `just b`                   | Build and switch to the configuration        |
| `just upp`                 | Update all flake inputs                      |
| `just up <input>`          | Update one flake input                       |
| `just gc`                  | Collect garbage older than 14 days           |
| `just fmt`                 | Format all files                             |
| `just tpm-enroll`          | Re-enroll the LUKS TPM2 slot (after firmware updates) |
| `just protonvpn-import <dir>` | Import Proton VPN WireGuard configs       |

## Project Layout

```
flake.nix              Entry point; mkHost "<name>" builds hosts/<name>
hosts/
  x1/                  ThinkPad X1 Carbon Gen 9: hardware, disk, power, security, net
    users.nix          Accounts on this host + their x1-only home bits (kanshi)
    net/               WireGuard tunnels, Proton VPN servers, routedns
profiles/nixos/        Shared NixOS config a host opts into
  common/              Base system (nix, networking, audio, bluetooth, power, sysctl…)
  apps/                docker, qemu, gns3, thunar, protonvpn, quickshell greeter
  hardware/            intel.nix
home/orbit/            orbit's home, the same on every machine
  cli/                 zsh, nix-index
  editors/nvim/
  apps/                browsers, terminals (kitty), media (mpv, imv, zathura)
  desktop/             theming, fonts, xdg
    hyprland/          Hyprland (hypr/*.lua), idle, wallpaper
      quickshell/      The desktop shell (config/*.qml)
packages/              Custom packages (`nix build .#reload-failed-services`)
scripts/               Helper scripts (Proton VPN import, Hyprland Lua stubs)
secrets/               SOPS-encrypted secrets
assets/                Wallpapers and documentation assets
```

## Structure

- A host imports its users; a user's home never knows which machine it's on.
  Anything tied to hardware (monitors, kanshi, TPM, battery) lives in
  `hosts/<host>/`, everything else in `home/<user>/`.
- Adding a machine: create `hosts/<name>/` (with its own `users.nix`) and add
  `<name> = mkHost "<name>";` to `flake.nix`.
- hypr Lua, nvim, zsh and quickshell configs are symlinked to this checkout
  (out of the nix store), so edits apply without a rebuild. The checkout path
  is `nyx.repo` (default `~/Projects/Code/me/nyx`); new files still need one.
- Secrets are encrypted with SOPS (`.sops.yaml`); the host's key setup lives in
  `hosts/<host>/sops.nix`.

## Credit

Inspired by the excellent configs of:

- [Misterio77](https://github.com/Misterio77/nix-config)
- [Aylur](https://github.com/Aylur/dotfiles)
- [hlissner](https://github.com/hlissner/dotfiles)
- [wimpysworld](https://github.com/wimpysworld/nix-config)
