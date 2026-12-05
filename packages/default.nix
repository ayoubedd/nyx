{ pkgs, ... }:
{
  reload-failed-services = pkgs.callPackage ./reload-failed-services { };
}
