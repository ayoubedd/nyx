# Who lives on x1. Accounts are defined here; each user's home comes from
# home/<user> (machine-agnostic), plus the x1-only bits below it.
{
  inputs,
  pkgs,
  lib,
  config,
  ...
}:
{
  programs.hyprland = {
    enable = true;
    withUWSM = true;
  };

  users.users.root = {
    hashedPasswordFile = config.sops.secrets.root_password.path;
  };

  users.users.orbit = {
    isNormalUser = true;
    extraGroups = [
      "wheel"
      "video"
      "audio"
      "kvm"
    ]
    ++ lib.optional config.virtualisation.libvirtd.enable "libvirtd"
    # Not in "docker": the group can talk to the rootful daemon's socket,
    # which is root without the sudo password (docker run -v /:/host ...).
    # Use `sudo docker`.
    ++ lib.optional config.networking.networkmanager.enable "networkmanager"
    ++ lib.optional config.programs.wireshark.enable "wireshark";
    hashedPasswordFile = config.sops.secrets.orbit_password.path;
    shell = pkgs.zsh;
  };

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    extraSpecialArgs = {
      inherit inputs;
      stateVersion = config.system.stateVersion;
    };

    users.orbit = {
      imports = [
        ../../home/orbit

        # x1-only
        ./kanshi.nix
      ];
    };
  };
}
