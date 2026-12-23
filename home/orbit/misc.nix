{ pkgs, ... }:
{
  programs.direnv = {
    enable = true;
    # Caches `use flake` / `use nix` environments and keeps them from being
    # garbage-collected. (Already the Home Manager default; pinned here.)
    nix-direnv.enable = true;
    # The hook is loaded from the repo's zsh config (conf.d/900-startup.zsh,
    # cached); Home Manager's generated .zshrc isn't used.
    enableZshIntegration = false;
  };

  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;

    settings = {
      "*" = {
        compression = true;
        # Never forward the agent by default: while you're connected, root (or
        # anyone who compromised) the remote host could use your keys. Enable
        # it per trusted host with its own block (forwardAgent = true), or for
        # one session with `ssh -A`.
        forwardAgent = false;
        SetEnv = {
          TERM = "xterm-256color";
        };
      };
      "github.com" = {
        HostName = "ssh.github.com";
        port = 443;
        User = "git";
      };
    };
  };

  programs.gh = {
    enable = true;
    extensions = with pkgs; [ gh-markdown-preview ];
    settings = {
      git_protocol = "ssh";
      version = 1;
      editor = "";
      prompt = "enabled";
      pager = "";
      aliases = {
        co = "pr checkout";
      };
      http_unix_socket = "";
      browser = "";
    };
  };

  # services.opensnitch-ui.enable = true;

  home.file.".config/atuin/config.toml" = {
    enable = true;
    force = true;
    text = ''
      keymap_mode="vim-insert"
      enter_accept=false
    '';
  };

  home.packages = with pkgs; [ nerd-fonts.jetbrains-mono ];
}
