{ pkgs, ... }:
{
  users.mutableUsers = false;

  programs.zsh = {
    enable = true;
    # The user's .zshrc runs its own cached compinit and sets its own prompt;
    # skip the second, uncached compinit and the suse prompt in /etc/zshrc.
    # (enableCompletion stays on: it links share/zsh for completion files.)
    enableGlobalCompInit = false;
    promptInit = "";
  };
  users.defaultUserShell = pkgs.zsh;
}
