{
  config.substrate.modules.desktop.idle = {
    tags = [ "desktop" ];

    # Single source of truth for the idle policy, translated by each shell
    # into its native mechanism: custom -> hypridle listeners, noctalia ->
    # idle.behavior, dux -> DMS IdleService timeouts. postLockMonitorTimeout
    # maps to dux acPostLockMonitorTimeout, noctalia locked_timeout, and a
    # hypridle listener that only fires when already locked. When
    # suspendOnAc is false, dux disables its AC suspend profile while
    # custom and noctalia check /sys/class/power_supply at timeout time.
    generic =
      { lib, ... }:
      let
        idleOption =
          default: description:
          lib.mkOption {
            type = lib.types.ints.positive;
            inherit default description;
          };
      in
      {
        options.hdwlinux.desktop.idle = {
          lockTimeout = idleOption 300 "Seconds of inactivity before the session locks.";
          monitorTimeout = idleOption 360 "Seconds of inactivity before monitors power off.";
          postLockMonitorTimeout = idleOption 60 "Seconds after the shell locks, with no further input, before monitors power off.";
          suspendOnAc = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Whether idle suspend also applies on AC power; when false, the machine suspends from idle only on battery.";
          };
          suspendTimeout = idleOption 1800 "Seconds of inactivity before the system suspends (on battery, unless suspendOnAc).";
        };
      };
  };
}
