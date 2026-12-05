# nyx

NixOS + Home-Manager flake for two machines.

## Hardware

| Hostname | Machine                    | CPU       | RAM  | GPU      |
| -------- | -------------------------- | --------- | ---- | -------- |
| `x1`     | Lenovo X1 Carbon (9th Gen) | i7-1165G7 | 32GB | Iris Xe  |
| `kraken` | Custom AMD desktop         | R5 3600   | 32GB | RTX 2060 |

## Screenshots

![Application Launcher](/assets/images/doc/app-launcher.png)
![Editor](/assets/images/doc/editor.png)
![GUI file manager](/assets/images/doc/gui-file-manager_blueman.png)
![TUI file manager](/assets/images/doc/tui-file-manager.png)

## Key Features

- **Window Manager** — Hyprland (Wayland) with vim-style bindings
- **Theming** — Stylix for system-wide colorscheming
- **Shell** — Zsh with atuin, yazi, zoxide
- **Audio** — PipeWire with wireplumber
- **Secrets** — SOPS-encrypted secrets per machine
- **Install** — Disko for declarative disk partitioning + LUKS
- **Development** — Devenv, Neovim

## Install

> **Prerequisite:** The SOPS private key must be available to decrypt credentials during install.

```bash
just prep-disk x1       # Destroy disk, setup partitions, lucks, filesystem and mount partitions
just nix-os-install x1  # Install NixOS
# or
just install-nix x1 # does both steps in one
```

## Project Layout

```
flake.nix              Entry point; mkHost "<name>" builds hosts/<name>
hosts/
  x1/                  ThinkPad X1 Carbon Gen 9: hardware, disk, power, security, net
    users.nix          Accounts on this host + their x1-only home bits (kanshi)
profiles/nixos/        Shared NixOS config a host opts into
  common/              Base system (nix, networking, audio, bluetooth, sysctl…)
  apps/                docker, qemu, gns3, thunar, quickshell greeter
  hardware/            intel.nix
home/orbit/            orbit's home, the same on every machine
  cli/                 zsh, nix-index
  editors/nvim/
  apps/                browsers, terminals (kitty), media (mpv, imv, zathura)
  desktop/             theming, fonts, xdg
    hyprland/          Hyprland (hypr/*.lua), idle, wallpaper, quickshell shell
packages/              Custom packages (`nix build .#reload-failed-services`)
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
- Dev convenience via `justfile` (`just b`, `just upp`, `just gc`, `just tpm-enroll`…).

## Credit

Inspired by the excellent configs of:

- [Misterio77](https://github.com/Misterio77/nix-config)
- [Aylur](https://github.com/Aylur/dotfiles)
- [hlissner](https://github.com/hlissner/dotfiles)
- [wimpysworld](https://github.com/wimpysworld/nix-config)
