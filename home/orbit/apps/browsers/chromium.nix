{ pkgs, ... }:
{
  programs.chromium = {
    enable = true;

    commandLineArgs = [
      "--ozone-platform-hint=wayland"
      # Chromium only honours the last --enable-features, so keep them all
      # in this one. The Accelerated*/Vaapi* ones turn on VA-API (iHD)
      # video decode/encode; without them video is decoded on the CPU.
      # (Old and new feature names; unknown ones are ignored.)
      "--enable-features=TouchpadOverscrollHistoryNavigation,AcceleratedVideoDecodeLinuxGL,AcceleratedVideoDecodeLinuxZeroCopyGL,AcceleratedVideoEncoder,VaapiVideoDecodeLinuxGL"
      "--disable-sync-preferences"
    ];

    dictionaries = with pkgs.hunspellDictsChromium; [
      en_US
      fr_FR
    ];

    extensions = [
      { id = "cjpalhdlnbpafiamejdnhcphjbkeiagm"; } # uBlock Origin
      { id = "eimadpbcbfnmbkopoojfekhnkhdbieeh"; } # Dark reader
      { id = "nngceckbapebfimnlniiiahkandclblb"; } # Bitwarden
      { id = "mnjggcdmjocbbbhaepdhchncahnbgone"; } # SponsorBlock
    ];
  };
}
