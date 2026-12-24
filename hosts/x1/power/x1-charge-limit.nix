# Battery charge thresholds (ThinkPad). The one place that writes them;
# tuned doesn't, so switching profiles can't undo a full charge.
#   limit  stop at 85%, resume below 75% (normal: keeps the already worn,
#          ~71% health, battery out of the high-voltage range)
#   full   charge to 100% once (start 95, so it starts right away even
#          when sitting at 84%); restored on the next unplug
#          (x1-power-profile, ./tuned.nix) or reboot. Marked by
#          /run/x1-charge-full.
# The kernel needs start < end at every step, hence the write order.
# Started from the battery menu through x1-charge-{full,limit}.service
# (./charge.nix).
{ writeShellScriptBin }:
writeShellScriptBin "x1-charge-limit" ''
  set -eu
  bat=/sys/class/power_supply/BAT0
  case "''${1:-}" in
    full)
      echo 100 > "$bat/charge_control_end_threshold"
      echo 95 > "$bat/charge_control_start_threshold"
      touch /run/x1-charge-full
      ;;
    limit)
      echo 75 > "$bat/charge_control_start_threshold"
      echo 85 > "$bat/charge_control_end_threshold"
      rm -f /run/x1-charge-full
      ;;
    *)
      echo "usage: x1-charge-limit full|limit" >&2
      exit 2
      ;;
  esac
  echo "charge thresholds: $(cat "$bat/charge_control_start_threshold")-$(cat "$bat/charge_control_end_threshold")%"
''
