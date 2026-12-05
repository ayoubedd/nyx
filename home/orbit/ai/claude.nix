{ pkgs, ... }: {
  # Chrome for the Claude in Chrome extension
  # The wrapper passes --enable-features=WaylandWindowDecorations and Chrome
  # only honours the last --enable-features, so it's repeated here. The
  # Accelerated*/Vaapi* ones turn on VA-API (iHD) video decode/encode
  # instead of CPU decoding (old and new names; unknown ones are ignored).
  home.packages = [
    (pkgs.google-chrome.override {
      commandLineArgs = [
        "--enable-features=WaylandWindowDecorations,AcceleratedVideoDecodeLinuxGL,AcceleratedVideoDecodeLinuxZeroCopyGL,AcceleratedVideoEncoder,VaapiVideoDecodeLinuxGL"
      ];
    })
  ];

  programs.claude-code = {
    enable = true;
    skills = {
      skill-creator = ./skills/skill-creator.md;
      seo-optimizer = ./skills/seo-optimizer.md;
      ripgrep = ./skills/ripgrep.md;
    };

    lspServers = {
      go = {
        args = [
          "serve"
        ];
        command = "gopls";
        extensionToLanguage = {
          ".go" = "go";
        };
      };
      typescript = {
        args = [
          "--lsp"
          "--stdio"
        ];
        command = "tsc";
        extensionToLanguage = {
          ".js" = "javascript";
          ".jsx" = "javascriptreact";
          ".ts" = "typescript";
          ".tsx" = "typescriptreact";
        };
      };
    };
  };
}
