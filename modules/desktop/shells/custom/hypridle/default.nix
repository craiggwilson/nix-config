{
  config.substrate.modules.desktop.shells.custom.hypridle = {
    tags = [ "desktop:shells:custom" ];

    homeManager =
      {
        config,
        pkgs,
        lib,
        ...
      }:
      let
        idle = config.hdwlinux.desktop.idle;
        dpmsOff = "hyprctl -i 0 dispatch dpms off || niri msg action power-off-monitors";
        dpmsOn = "hyprctl -i 0 dispatch dpms on || niri msg action power-on-monitors";
        # Suspend only on battery: any online Mains/USB supply means AC, and
        # a machine with no Battery supply (a desktop) is treated as on AC.
        suspendIfOnBattery = ''
          bat=0
          for f in /sys/class/power_supply/*/type; do
            t=$(cat "$f" 2>/dev/null)
            [ "$t" = Battery ] && bat=1
            if { [ "$t" = Mains ] || [ "$t" = USB ]; } && [ "$(cat "''${f%type}online" 2>/dev/null)" = 1 ]; then
              exit 0
            fi
          done
          if [ "$bat" = 1 ]; then systemctl suspend; fi
        '';
      in
      {
        home.packages = [ pkgs.hypridle ];

        services.hypridle = {
          enable = true;
          settings = {
            general = {
              lock_cmd = "pidof hyprlock || hyprlock";
              before_sleep_cmd = "loginctl lock-session";
              after_sleep_cmd = dpmsOn;
            };

            listener = [
              {
                timeout = 240;
                on-timeout = "brightnessctl -s set 10";
                on-resume = "brightnessctl -r";
              }
              {
                # hypridle has no post-lock hook, so approximate it: fire at
                # the post-lock timeout but only when already locked.
                timeout = idle.postLockMonitorTimeout;
                on-timeout = "if pgrep -x hyprlock; then ${dpmsOff}; fi";
                on-resume = dpmsOn;
              }
              {
                timeout = idle.lockTimeout;
                on-timeout = "loginctl lock-session";
              }
              {
                timeout = idle.monitorTimeout;
                on-timeout = dpmsOff;
                on-resume = dpmsOn;
              }
              {
                timeout = idle.suspendTimeout;
                on-timeout = if idle.suspendOnAc then "systemctl suspend" else suspendIfOnBattery;
              }
            ];
          };
        };

        # Overrides home-manager's own string-valued definition.
        systemd.user.services.hypridle.Unit.ConditionEnvironment = lib.mkForce "HDWLINUX_SHELL=custom";
      };
  };
}
