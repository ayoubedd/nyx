{ lib, ... }:
{
  imports = [
    ../../profiles/nixos/common
    ../../profiles/nixos/apps/qemu.nix
    ../../profiles/nixos/apps/gns3.nix
    ../../profiles/nixos/apps/docker.nix
    ../../profiles/nixos/apps/thunar.nix
    ../../profiles/nixos/apps/quickshell_greeter.nix
    ../../profiles/nixos/apps/protonvpn.nix
    # Polkit prompts come from quickshell (dialogs/PolkitDialog.qml).

    ./hardware.nix
    ./misc.nix
    ./power.nix
    ./security.nix
    ./sops.nix
    ./disk.nix
    ./net
    ./users.nix
  ];

  networking.hostName = "x1";
  networking.useDHCP = lib.mkDefault true;

  system.stateVersion = "26.11";
}
