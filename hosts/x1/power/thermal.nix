# CPU power limits: thermald owns the sustained limit, x1-power-burst raises
# the burst limit.
{ pkgs, ... }:
{
  services.thermald = {
    enable = true;
    ignoreCpuidCheck = true;
  };

  # thermald (--adaptive, Lenovo's DPTF tables) owns the sustained limit
  # (PL1): 15 W in every platform profile, lowered smoothly when the CPU or
  # chassis (SEN2) heats up. Measured 2026-11-28 (i7-1165G7):
  #   - PL1 15 W on AC: steady ~2.9 GHz all-core at ~80-88 C.
  #   - PL1 28 W: 96-97 C (TjMax-3) within seconds, barely faster (~3.0 GHz),
  #     then thermald clamped it to 10 W (1.4-1.7 GHz) and settled at 15 W.
  #     The chassis can't shed more than ~15 W sustained.
  #   - Battery: x1-battery-balanced (no_turbo) caps at 1.2 GHz, ~12 W for the
  #     whole laptop under full load; power limits never come into play.
  # So the only gain left is the burst limit (PL2): thermald sets it to 20 W
  # when it starts and never touches it again, so raise it to 40 W after
  # thermald (and after resume). Short loads (launches, a few files to
  # compile) boost to 3.5-4 GHz for up to PL1's ~28 s window. No effect on
  # battery (no turbo).
  #
  # throttled used to force PL1 15/12 W, PL2 25 W and the TCC trip (90/85 C)
  # every 5 s; it overrode thermald's adjustments, so it's gone.
  systemd.services.x1-power-burst = {
    description = "Raise the CPU burst power limit (PL2) to 40 W";
    after = [ "thermald.service" ];
    partOf = [ "thermald.service" ]; # thermald restarted -> re-apply
    # thermald: re-run whenever it starts; multi-user: also started by a
    # rebuild (switch doesn't restart thermald, so it wouldn't run otherwise).
    wantedBy = [
      "thermald.service"
      "multi-user.target"
    ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      # thermald writes its limits shortly after it starts.
      sleep 5
      for d in /sys/class/powercap/intel-rapl:0 /sys/class/powercap/intel-rapl-mmio:0; do
        [ -e "$d/constraint_1_power_limit_uw" ] && echo 40000000 > "$d/constraint_1_power_limit_uw"
      done
    '';
  };

  powerManagement.resumeCommands = ''
    # Firmware may reset the power limits on wake (x1-power-burst above).
    ${pkgs.systemd}/bin/systemctl restart --no-block x1-power-burst.service
  '';
}
