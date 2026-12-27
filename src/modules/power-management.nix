# Battery tuning (runtime power states) + Intel thermal throttling management.
# Both are built-in NixOS modules, no new flake inputs. power-profiles-daemon
# is disabled since it conflicts with TLP (both manage the same power knobs).
{ ... }: {
  services.power-profiles-daemon.enable = false;
  services.thermald.enable = true;

  services.tlp = {
    enable = true;
    settings = {
      CPU_ENERGY_PERF_POLICY_ON_AC = "balance_performance";
      CPU_ENERGY_PERF_POLICY_ON_BAT = "power";
      CPU_BOOST_ON_AC = 1;
      CPU_BOOST_ON_BAT = 0;
      PLATFORM_PROFILE_ON_BAT = "low-power";

      # Slows battery aging, on supported laptops.
      START_CHARGE_THRESH_BAT0 = 75;
      STOP_CHARGE_THRESH_BAT0 = 80;
    };
  };
}
