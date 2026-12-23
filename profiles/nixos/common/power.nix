{ ... }:
{
  services.upower.enable = true; # For informing applications of the current power plan mode.

  # Short press of the power key locks the screen instead of powering off.
  # logind sends Lock to the session -> hypridle lock_cmd (quickshell lock).
  services.logind.settings.Login.HandlePowerKey = "lock";
}
