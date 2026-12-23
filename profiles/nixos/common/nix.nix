{ ... }:
{
  nixpkgs.config.allowUnfree = true;

  nix = {
    optimise.automatic = true;

    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 7d";
    };

    settings = {
      download-buffer-size = 524288000;
      sandbox = true;

      experimental-features = [
        "nix-command"
        "flakes"
        "read-only-local-store"
      ];

      # No trusted-users beyond the default (root): a trusted user can make
      # the daemon accept any binary cache or unsigned path, which is root
      # without the sudo password. A cache a project needs goes in
      # `substituters` below, or in `trusted-substituters` to let users opt in.

      # Binary cache for the CachyOS kernel (nix-cachyos-kernel); without it
      # the LTO kernel is compiled locally. Set here, system-wide, and not in
      # the flake's nixConfig: the daemon ignores that from untrusted users.
      # A fresh install has no system config yet, so the justfile passes the
      # same cache to nixos-install.
      substituters = [ "https://cache.lantian.pub/lantian" ];
      trusted-public-keys = [ "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ=" ];

      warn-dirty = false;
    };
  };
}
