{
  lib,
  pkgs,
  outOfStore,
  ...
}:
{
  home.packages = with pkgs; [
    eza
    gnutar
    unrar
    unzip
    p7zip
    bzip2
    zoxide
    atuin
    poppler
    fd
    ripgrep
    resvg
    imagemagickBig
    fzf
    jq
    direnv
    atool
  ];

  programs.zsh.enable = true;

  programs.yazi = {
    enable = true;
    settings = {
      mgr = {
        sort_by = "natural";
      };
    };
  };

  home.sessionVariables = {
    ZDOTDIR = "$HOME/.config/zsh";
    EDITOR = "nvim";
    VISUAL = "nvim";
  };

  # Linked file by file to the repo checkout: edits apply in a new shell
  # without a rebuild. ~/.config/zsh stays a real directory, so zsh's own
  # files there (.zcompdump, .zcalc_history) don't end up in the repo.
  xdg.configFile = outOfStore.linkFiles "home/orbit/cli/zsh/config" ./config "zsh";

  # programs.zsh writes its own .zshrc/.zshenv into the same dotDir; the repo
  # copies above are the real ones (they always won before, when this dir was
  # a recursive store link). Its .zprofile (loads hm-session-vars) stays.
  home.file.".config/zsh/.zshrc".enable = lib.mkForce false;
  home.file.".config/zsh/.zshenv".enable = lib.mkForce false;
}
