# greetd login screen drawn by Quickshell (./quickshell-greeter), styled like
# the desktop lock screen. Runs inside cage (minimal kiosk compositor) as the
# `greeter` user.
#
# Safety: if the Quickshell greeter fails *before* launching a session (crash,
# compositor error), the wrapper falls back to tuigreet, the previous text
# greeter. TTY logins (Ctrl+Alt+F2…) are unaffected either way.
{
  pkgs,
  lib,
  config,
  ...
}:
let
  # Shown by default (still editable on the login screen).
  defaultUser = "orbit";

  # Sessions offered by the picker: every installed Wayland session (same
  # list tuigreet used). Default: the uwsm-managed Hyprland one.
  sessionsDir = "${config.services.displayManager.sessionData.desktops}/share/wayland-sessions";
  defaultSessionName = "Hyprland (uwsm-managed)";
  # Fallback if the session list can't be read.
  sessionCommand = [
    "${config.programs.uwsm.package}/bin/uwsm"
    "start"
    "-e"
    "-D"
    "Hyprland"
    "hyprland.desktop"
  ];

  # Remembers the last chosen session (writable by the greeter user).
  stateDir = "/var/cache/nyx-greeter";

  # The greeter user can't read anything in /home, so the wallpaper and the
  # shared Theme/Icon components are copied into the store.
  # Same picture as the lock screen (~/Pictures/Wallpapers/lockscreen.png,
  # copied into the repo since the greeter can't read /home).
  wallpaper = ../../../assets/images/wallpapers/lockscreen.png;
  shellConfig = ../../../home/orbit/desktop/hyprland/quickshell/config;

  greeterConfig = pkgs.runCommand "nyx-quickshell-greeter" { } ''
    mkdir -p $out
    cp ${./quickshell-greeter}/*.qml $out/
    cp ${shellConfig + "/common/Theme.qml"} $out/Theme.qml
    cp ${shellConfig + "/common/Icon.qml"} $out/Icon.qml
  '';

  # Colours and fonts for Theme.qml: the same stylix-generated file the
  # desktop reads from ~/.config/nyx (theming.nix), straight from the store.
  themeJson = config.home-manager.users.${defaultUser}.xdg.configFile."nyx/theme.json".source;

  # Same cursor as the desktop (gtk.cursorTheme / stylix in theming.nix).
  cursorPackage = pkgs.volantes-cursors;
  cursorTheme = "volantes_cursors";
  cursorSize = "24";

  tuigreet = "${pkgs.tuigreet}/bin/tuigreet --time --remember --remember-user-session --asterisks -g 'FREE AS IN FREEDOM'";

  greeter = pkgs.writeShellScript "nyx-greeter" ''
    export NYX_GREETER_USER=${lib.escapeShellArg defaultUser}
    export NYX_GREETER_SESSION=${lib.escapeShellArg (builtins.toJSON sessionCommand)}
    export NYX_GREETER_SESSION_NAME=${lib.escapeShellArg defaultSessionName}
    export NYX_GREETER_SESSIONS_DIR=${sessionsDir}
    export NYX_GREETER_STATE=${stateDir}
    export NYX_GREETER_WALLPAPER=${wallpaper}
    export NYX_THEME=${themeJson}
    export XDG_CACHE_HOME=/tmp/nyx-greeter-cache
    # cage draws no decorations, so Qt would add its own title bar.
    export QT_WAYLAND_DISABLE_WINDOWDECORATION=1
    # HiDPI: cage has no output scaling, so on a 4K panel everything would be
    # tiny. Scale the greeter with Qt instead (renders at full resolution, not
    # an upscaled image): 2x if a connected display is >= 3000px wide, else 1x.
    scale=1
    for status in /sys/class/drm/card*-*/status; do
      [ "$(cat "$status" 2>/dev/null)" = connected ] || continue
      width=$(head -n1 "$(dirname "$status")/modes" 2>/dev/null | cut -dx -f1)
      [ -n "$width" ] && [ "$width" -ge 3000 ] && scale=2
    done
    export QT_SCALE_FACTOR=$scale
    export QT_ENABLE_HIGHDPI_SCALING=1

    # Same cursor as the desktop (cage and the greeter both read these);
    # cage doesn't scale the cursor either, so size it to match.
    export XCURSOR_PATH=${cursorPackage}/share/icons
    export XCURSOR_THEME=${cursorTheme}
    export XCURSOR_SIZE=$(( ${cursorSize} * scale ))

    # The greeter touches this right before handing the session to greetd.
    # cage can crash on its way out after that (segfault in libwayland-server
    # when the client quits), which must not trigger the fallback.
    export NYX_GREETER_LAUNCHED="''${XDG_RUNTIME_DIR:-/tmp}/nyx-greeter-launched"
    rm -f "$NYX_GREETER_LAUNCHED"

    # -s: allow VT switching; -m last: use the last-connected output.
    ${pkgs.cage}/bin/cage -s -m last -- \
      ${pkgs.quickshell}/bin/quickshell -p ${greeterConfig}
    status=$?

    if [ "$status" -eq 0 ] || [ -e "$NYX_GREETER_LAUNCHED" ]; then
      rm -f "$NYX_GREETER_LAUNCHED"
      exit 0
    fi

    echo "nyx-greeter: quickshell greeter failed (exit $status), falling back to tuigreet" >&2
    exec ${tuigreet}
  '';
in
{
  services.greetd = {
    enable = true;
    settings.default_session = {
      command = "${greeter}";
      user = "greeter";
    };
  };

  systemd.tmpfiles.rules = [ "d ${stateDir} 0755 greeter greeter -" ];

  # The greeter runs outside the user's session, so its fonts must be
  # system-wide (Theme.qml: Noto Sans + Material Symbols icons).
  fonts.packages = with pkgs; [
    noto-fonts
    material-symbols
  ];
}
