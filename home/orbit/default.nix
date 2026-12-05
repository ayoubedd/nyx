# orbit's home, the same on every machine. Hosts import this from
# hosts/<host>/users.nix and add their hardware-specific bits there.
{
  config,
  lib,
  stateVersion,
  inputs,
  ...
}:
let
  # Out-of-store links into the repo checkout, so edits to these configs
  # (hypr Lua, nvim, zsh, quickshell) apply without a rebuild.
  #   outOfStore.link "home/orbit/editors/nvim/conf"        one link
  #   outOfStore.linkFiles "home/orbit/cli/zsh/config" ./cli/zsh/config "zsh"
  #     one link per file (for xdg.configFile), so the target directory stays
  #     a real directory other modules/apps can also write into. New files
  #     need a rebuild; edits don't.
  link = path: config.lib.file.mkOutOfStoreSymlink "${config.nyx.repo}/${path}";
  linkFiles =
    repoDir: localDir: target:
    let
      walk =
        rel:
        lib.concatMapAttrs (
          name: type:
          let
            r = if rel == "" then name else "${rel}/${name}";
          in
          if type == "directory" then walk r else { "${target}/${r}".source = link "${repoDir}/${r}"; }
        ) (builtins.readDir (if rel == "" then localDir else localDir + "/${rel}"));
    in
    walk "";
in
{
  options.nyx.repo = lib.mkOption {
    type = lib.types.str;
    default = "${config.home.homeDirectory}/Projects/Code/me/nyx";
    description = "Where this repo is checked out (target of the out-of-store config links).";
  };

  imports = with inputs; [
    stylix.homeModules.stylix
    nix-flatpak.homeManagerModules.nix-flatpak

    ./pkgs.nix
    ./misc.nix
    ./flatpak.nix
    ./git.nix
    ./ai

    ./cli
    ./editors
    ./apps
    ./desktop
  ];

  config = {
    _module.args.outOfStore = { inherit link linkFiles; };

    news.display = "silent";

    # useGlobalPkgs forbids nixpkgs.overlays in HM; overlays are set at the NixOS level
    stylix.overlays.enable = false;

    # Stylix master still declares 26.11 after nixpkgs/HM unstable moved to
    # 27.05; all three track unstable, so the mismatch is only a label lag.
    # Drop this once stylix's release.nix bumps.
    stylix.enableReleaseChecks = false;

    home.username = "orbit";
    home.homeDirectory = "/home/orbit";

    programs.home-manager.enable = true;

    home.file."${config.home.homeDirectory}/Pictures/Wallpapers" = {
      source = ../../assets/images/wallpapers;
      recursive = true;
    };

    home.stateVersion = stateVersion;
  };
}
