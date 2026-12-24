# tuned profiles, and the service that picks one from the power source.
{ pkgs, ... }:
let
  x1-charge-limit = pkgs.callPackage ./x1-charge-limit.nix { };

  # The one place that picks the tuned profile from the power source:
  #   AC      -> x1-balanced
  #   battery -> x1-battery-balanced
  #
  # Runs at boot, when the AC state changes (udev), and after resume. It only
  # switches when the AC state actually differs from the last one it applied,
  # so a profile chosen by hand (dashboard Power page / `tuned-adm profile`)
  # stays until the charger is next plugged in or pulled, and duplicate or
  # spurious events are no-ops. `--force` applies regardless.
  #
  # (Hyprland animations off on battery is done in the session by quickshell:
  # home/orbit/desktop/hyprland/quickshell/config/daemons/PowerSaver.qml.)
  x1-power-profile = pkgs.writeShellScriptBin "x1-power-profile" ''
    set -eu
    state=/run/x1-power-profile
    online=$(cat /sys/class/power_supply/AC/online 2>/dev/null || echo 1)
    last=$(cat "$state" 2>/dev/null || echo none)

    if [ "''${1:-}" != "--force" ] && [ "$online" = "$last" ]; then
      echo "AC online=$online unchanged, keeping the current profile"
      exit 0
    fi

    if [ "$online" = 1 ]; then
      profile=x1-balanced
    else
      profile=x1-battery-balanced
      # Unplugged after a "charge to full once": the trip has started, so
      # bring the normal charge limit back.
      if [ -e /run/x1-charge-full ]; then
        ${x1-charge-limit}/bin/x1-charge-limit limit
      fi
    fi
    ${pkgs.tuned}/bin/tuned-adm profile "$profile"
    echo "$online" > "$state"
    echo "AC online=$online -> $profile"
  '';

  gt = "/sys/class/drm/card1/device/drm/card1/gt/gt0";
  uncoreDie = "/sys/devices/system/cpu/intel_uncore_frequency/package_00_die_00";

  # One x1-* profile on top of `common`. Everything but `cpu` (passed to
  # tuned's cpu plugin as is) is the same set of knobs with other values:
  #   platformProfile  ACPI platform profile
  #   saving           USB autosuspend and audio codec power-down on
  #   dynamicBoost     intel_pstate HWP dynamic boost (0 / 1)
  #   gpu              iGPU frequencies in MHz { min, max, boost }, SLPC
  #                    profile, and whether SLPC ignores the efficient frequency
  #   uncore           uncore frequency range in kHz { min, max }
  #   aspm             PCIe ASPM policy
  #   dirty            page cache writeback, centisecs { expire, writeback }
  mkProfile =
    {
      cpu,
      platformProfile,
      saving,
      dynamicBoost,
      gpu,
      uncore,
      aspm,
      dirty,
    }:
    {
      main.include = "common";

      inherit cpu;

      acpi.platform_profile = platformProfile;
      usb.autosuspend = if saving then 1 else 0;
      audio =
        if saving then
          {
            timeout = 1;
            reset_controller = true;
          }
        else
          { timeout = 0; };

      cpu_dynamic_boost = {
        type = "sysfs";
        "/sys/devices/system/cpu/intel_pstate/hwp_dynamic_boost" = dynamicBoost;
      };

      gpu = {
        type = "sysfs";
        path = "/sys/class/drm/card1/";
        devices_udev_regex = ".*card1.*";
        "${gt}/rps_min_freq_mhz" = gpu.min;
        "${gt}/rps_max_freq_mhz" = gpu.max;
        "${gt}/rps_boost_freq_mhz" = gpu.boost;
        "${gt}/slpc_power_profile" = gpu.slpcProfile;
        "${gt}/slpc_ignore_eff_freq" = if gpu.ignoreEfficientFreq then 1 else 0;
      };

      uncore = {
        type = "sysfs";
        path = "/sys/devices/system/cpu/intel_uncore_frequency";
        "${uncoreDie}/min_freq_khz" = uncore.min;
        "${uncoreDie}/max_freq_khz" = uncore.max;
      };

      aspm = {
        type = "sysfs";
        path = "/sys/module/pcie_aspm";
        "/sys/module/pcie_aspm/parameters/policy" = aspm;
      };

      sysctl_vm = {
        type = "sysctl";
        "vm.dirty_expire_centisecs" = dirty.expire;
        "vm.dirty_writeback_centisecs" = dirty.writeback;
      };
    };
in
{
  # nixos-hardware's laptop profile turns TLP on by default; tuned does the job here.
  services.tlp.enable = false;

  services.tuned = {
    enable = true;

    settings = {
      # Off: with dynamic tuning, tuned's cpu plugin keeps a 100us PM QoS
      # latency request (/dev/cpu_dma_latency) whenever load is above its
      # threshold. This CPU's deep idle states take 253us (C7s) and 1048us
      # (C10) to exit, so they were forbidden and cores idled ~94% in C1,
      # keeping the package out of PC8/PC10 (several watts at idle).
      dynamic_tuning = false;
      reapply_sysctl = false;
    };

    # No tuned-ppd: it switched profiles on battery events too and fought
    # with manual choices. x1-power-profile (above) owns AC-based switching.
    ppdSupport = false;

    profiles = {
      common = {
        misc = {
          type = "sysfs";
          "/sys/power/mem_sleep" = "deep";

          # disable wake-on-lan
          "/sys/class/net/wlp0s20f3/device/power/wakeup" = "disabled";

          # (Battery charge thresholds: x1-charge-limit, not tuned, so a
          # profile switch can't cancel "charge to full once".)

          # Active governor
          "/sys/devices/system/cpu/intel_pstate/status" = "active";

          "/sys/bus/pci/devices/0000:00:08.0/power/control" = "auto";
          "/sys/bus/pci/devices/0000:00:1f.0/power/control" = "auto";
          "/sys/bus/pci/devices/0000:00:04.0/power/control" = "auto";
          "/sys/bus/pci/devices/0000:00:14.3/power/control" = "auto";
          "/sys/bus/pci/devices/0000:00:1f.5/power/control" = "auto";
          "/sys/bus/pci/devices/0000:00:00.0/power/control" = "auto";
          "/sys/bus/pci/devices/0000:00:14.2/power/control" = "auto";
          "/sys/bus/pci/devices/0000:04:00.0/power/control" = "auto";
          "/sys/bus/pci/devices/0000:00:0a.0/power/control" = "auto";

          "/sys/devices/system/cpu/cpuidle/current_governor" = "teo";
        };

        disk = {
          devices = "nvme0n1";
          readahead = 4096;
          elevator = "none";
        };
      };

      x1-performance = mkProfile {
        cpu = {
          governor = "performance";
          energy_perf_bias = "performance";
          energy_performance_preference = "performance";
          min_perf_pct = 0; # ALLOW the CPU to drop frequency at idle so it can cool down
          max_perf_pct = 100;
          boost = 1;
          no_turbo = 0;
          sampling_down_factor = 100;
        };
        platformProfile = "performance";
        saving = false;
        dynamicBoost = 1;
        gpu = {
          min = 400;
          max = 1300;
          boost = 1300;
          slpcProfile = "base";
          ignoreEfficientFreq = false;
        };
        uncore = {
          min = 1000000;
          max = 3600000;
        };
        aspm = "performance";
        dirty = {
          expire = 300;
          writeback = 1500;
        };
      };

      x1-balanced = mkProfile {
        cpu = {
          governor = "powersave";
          energy_perf_bias = "balance-power";
          energy_performance_preference = "balance_power";
          min_perf_pct = 0;
          max_perf_pct = 100;
          boost = 1;
          no_turbo = 0;
          sampling_down_factor = 1;
        };
        platformProfile = "balanced";
        saving = false;
        dynamicBoost = 1;
        gpu = {
          min = 100;
          max = 600;
          boost = 700;
          slpcProfile = "base";
          ignoreEfficientFreq = true;
        };
        uncore = {
          min = 400000;
          max = 2000000;
        };
        aspm = "default";
        dirty = {
          expire = 300;
          writeback = 1500;
        };
      };

      x1-battery-balanced = mkProfile {
        cpu = {
          governor = "powersave";
          energy_perf_bias = "balance-power";
          energy_performance_preference = "balance_power";
          min_perf_pct = 0;
          max_perf_pct = 60;
          boost = 0;
          no_turbo = 1;
          sampling_down_factor = 1;
        };
        platformProfile = "low-power";
        saving = true;
        dynamicBoost = 1;
        gpu = {
          min = 100;
          max = 600;
          boost = 600;
          slpcProfile = "power_saving";
          ignoreEfficientFreq = true;
        };
        uncore = {
          min = 400000;
          max = 1800000;
        };
        aspm = "powersave";
        dirty = {
          expire = 5000;
          writeback = 3000;
        };
      };

      x1-powersave = mkProfile {
        cpu = {
          governor = "powersave";
          energy_perf_bias = "power";
          energy_performance_preference = "power";
          min_perf_pct = 0;
          max_perf_pct = 50; # Strict clamp to keep the laptop completely silent and ice-cold
          boost = 0;
          no_turbo = 1;
        };
        platformProfile = "low-power";
        saving = true;
        dynamicBoost = 0;
        gpu = {
          min = 100;
          max = 400;
          boost = 400;
          slpcProfile = "power_saving";
          ignoreEfficientFreq = true;
        };
        uncore = {
          min = 400000;
          max = 1000000;
        };
        aspm = "powersupersave";
        dirty = {
          expire = 6000;
          writeback = 6000;
        };
      };
    };
  };

  # ppdSupport = false only stops NixOS wiring tuned-ppd up: the tuned package
  # still ships the unit and its net.hadess.PowerProfiles D-Bus activation, so
  # a PowerProfiles call started it, it crashed on the missing
  # /etc/tuned/ppd.conf, and every `nixos-rebuild switch` exited with status 4.
  # enable = false masks the unit (/dev/null).
  systemd.services.tuned-ppd.enable = false;

  # AC-based profile switching (replaces the acpid handler: ThinkPad firmware
  # also raises ac_adapter events for thermal/lap-detect changes, and acpid
  # never ran at boot, so booting on battery kept the AC profile).
  systemd.services.x1-power-profile = {
    description = "Select the tuned profile for the current power source";
    after = [ "tuned.service" ];
    requires = [ "tuned.service" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${x1-power-profile}/bin/x1-power-profile";
    };
  };

  # Charger plugged / unplugged.
  services.udev.extraRules = ''
    SUBSYSTEM=="power_supply", KERNEL=="AC", ACTION=="change", RUN+="${pkgs.systemd}/bin/systemctl start --no-block x1-power-profile.service"
  '';

  # Plugged / unplugged while asleep (udev may not report it).
  powerManagement.resumeCommands = ''
    ${pkgs.systemd}/bin/systemctl start --no-block x1-power-profile.service
  '';

  # `sudo x1-power-profile --force` re-applies the automatic choice.
  environment.systemPackages = [ x1-power-profile ];
}
