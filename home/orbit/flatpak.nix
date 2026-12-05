{ ... }:
{
  services.flatpak = {
    enable = true;

    remotes = [
      {
        name = "flathub";
        location = "https://flathub.org/repo/flathub.flatpakrepo";
      }
      {
        name = "artcraft-oci";
        location = "https://getartcraft.com/artcraft-oci.flatpakrepo";
      }
    ];

    packages = [
      "page.codeberg.petsoi.words"
      "com.brave.Browser"
      "com.github.tchx84.Flatseal"
      "org.inkscape.Inkscape"
      "org.gimp.GIMP"
      "io.github.nokse22.trivia-quiz"
      "com.obsproject.Studio"
    ];

    update.auto.enable = false;
  };

}
