# Battery charge thresholds: the normal limit at boot, and the two units the
# battery menu starts. The script itself is ./x1-charge-limit.nix.
{ pkgs, ... }:
let
  x1-charge-limit = pkgs.callPackage ./x1-charge-limit.nix { };
in
{
  systemd.services.x1-charge-limit = {
    description = "Battery charge limit (75-85%)";
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${x1-charge-limit}/bin/x1-charge-limit limit";
    };
  };
  systemd.services.x1-charge-full = {
    description = "Charge the battery to 100% once (until unplugged)";
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${x1-charge-limit}/bin/x1-charge-limit full";
    };
  };

  # Let the logged-in user (local, active session) start just those two
  # units from the battery menu, without a password. Nothing else.
  security.polkit.extraConfig = ''
    polkit.addRule(function(action, subject) {
      if (action.id == "org.freedesktop.systemd1.manage-units" &&
          subject.local && subject.active && subject.isInGroup("users")) {
        var unit = action.lookup("unit");
        var verb = action.lookup("verb");
        if ((unit == "x1-charge-full.service" || unit == "x1-charge-limit.service") &&
            (verb == "start" || verb == "restart")) {
          return polkit.Result.YES;
        }
      }
    });
  '';

  environment.systemPackages = [ x1-charge-limit ];
}
