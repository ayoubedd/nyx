# x1 power management:
#   ./tuned.nix    tuned profiles and AC-based switching between them
#   ./charge.nix   battery charge thresholds
#   ./thermal.nix  thermald and the CPU burst power limit
{ ... }:
{
  imports = [
    ./tuned.nix
    ./charge.nix
    ./thermal.nix
  ];

  boot.kernelParams = [
    "intel_pstate=enable"

    # Net
    "iwlwifi.power_save=true"
    "iwlwifi.power_level=5"
    "iwlmvm.power_scheme=3"

    # Storage
    "nvme_core.default_ps_max_latency_us=10000"

    # Intel i915 Graphics
    "i915.enable_fbc=1"
    # Up to PSR2 (the panel reports PSR = yes [0x03]: PSR2 + selective
    # update), with intel.nix's enable_psr2_sel_fetch. Was 1 (PSR1 only).
    # If the screen flickers or freezes until the mouse moves, go back to 1.
    "i915.enable_psr=2"
    "i915.enable_guc=3"

    # Force PCIe Runtime Power Management across the board
    "pcie_aspm=force"

    "rcutree.enable_rcu_lazy=1"
  ];

  # services.irqbalance.enable = true; # disabled cuz, cachyos kernel prefer last used cpu for cache locality

  services.pipewire.extraConfig.pipewire."99-input-denoiser" = {
    "context.properties" = {
      "default.clock.min-quantum" = 1024; # Reduces wakeups
    };
  };
  # Ensure wireplumber suspends idle nodes
  services.pipewire.wireplumber.extraConfig."10-power-clean" = {
    "monitor.bluez.properties" = {
      "bluez5.suspend-on-idle" = true;
    };
  };
}
