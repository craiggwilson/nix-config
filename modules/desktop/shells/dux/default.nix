{
  config.substrate.modules.desktop.shells.dux = {
    tags = [ "desktop:shells:dux" ];

    nixos = {
      hdwlinux.desktop.shells.dux.prettyName = "Dux";
    };

    homeManager =
      {
        config,
        host,
        inputs,
        lib,
        pkgs,
        wrap,
        hasTag,
        ...
      }:
      let
        colors = config.hdwlinux.theme.colors.hexWithHashtag;
        pins = import ../../../../lib/pins.nix;
        hasCloudflareWarp = hasTag "service:cloudflare-warp";
        idle = config.hdwlinux.desktop.idle;
        dmsPackage = inputs.dux-shell.lib.mkDmsShell pkgs;
        # Dux's privacy indicator counts WirePlumber's noise-suppression
        # filter chain as microphone activity: it is a virtual
        # Stream/Input/Audio node with no app consuming it. Skip virtual
        # nodes so only real capture apps light the indicator.
        dmsPrivacyPatched = dmsPackage.overrideAttrs (old: {
          # Patch in the original build so bin/dms embeds the patched QML path.
          postInstall = old.postInstall + ''
            substituteInPlace $out/share/quickshell/dms/Services/PrivacyService.qml \
              --replace-fail \
                'if (!looksLikeSystemVirtualMic(node)) {' \
                'if (!looksLikeSystemVirtualMic(node) && node.properties?.["node.virtual"] !== "true") {'
          '';
        });
        mkPlugin =
          {
            owner,
            repo,
            rev,
            hash,
            path ? null,
          }:
          let
            source = pkgs.fetchFromGitHub {
              inherit
                owner
                repo
                rev
                hash
                ;
            };
          in
          if path == null then
            source
          else
            pkgs.runCommand "dms-${repo}-${path}" { } ''
              mkdir -p "$out"
              cp -r ${source}/${path}/. "$out/"
            '';
        castSrc = mkPlugin {
          inherit (pins.dux-plugin-cast)
            owner
            repo
            rev
            hash
            ;
          path = "Cast";
        };
        dankKDEConnectSrc = mkPlugin {
          inherit (pins.dux-plugin-dank-kde-connect)
            owner
            repo
            rev
            hash
            ;
          path = "DankKDEConnect";
        };
        dankscaleSrc = mkPlugin {
          inherit (pins.dms-dankscale)
            owner
            repo
            rev
            hash
            ;
        };
        homeAssistantMonitorSrc = mkPlugin {
          inherit (pins.dms-plugin-hass)
            owner
            repo
            rev
            hash
            ;
        };
        quickCaptureSrc = mkPlugin {
          inherit (pins.dms-plugin-quick-capture)
            owner
            repo
            rev
            hash
            ;
          path = "quickCapture";
        };
        warpToggleSrc = mkPlugin {
          inherit (pins.dms-warp-toggle)
            owner
            repo
            rev
            hash
            ;
        };
        dms = wrap.package {
          package = dmsPrivacyPatched;

          runtimeInputs = [
            pkgs.gpu-screen-recorder
            pkgs.wf-recorder
            pkgs.ffmpeg
            pkgs.imagemagick
            pkgs.img2pdf
            pkgs.tesseract
            pkgs.zbar
            pkgs.curl
            pkgs.jq
            pkgs.sqlite
            pkgs.cava
            pkgs.hdwlinux.cast-helper
            pkgs.hdwlinux.doubletake
            pkgs.gst_all_1.gstreamer
            pkgs.gst_all_1.gst-plugins-base
            pkgs.gst_all_1.gst-plugins-good
            pkgs.gst_all_1.gst-plugins-bad
            pkgs.gst_all_1.gst-libav
            pkgs.pipewire
            pkgs.libheif
            pkgs.pulseaudio
            pkgs.kdePackages.kdeconnect-kde
            pkgs.valent
            pkgs.tailscale
            config.programs.opencode.package
          ]
          ++ lib.optional hasCloudflareWarp pkgs.cloudflare-warp;
        };
        theme = pkgs.formats.json { };
        themeFile = theme.generate "hdwlinux-dms.json" {
          name = "hdwlinux";
          dark = {
            primary = colors.base0E;
            primaryText = colors.base00;
            primaryContainer = colors.base02;
            secondary = colors.base0D;
            surface = colors.base00;
            surfaceText = colors.base05;
            surfaceVariant = colors.base01;
            surfaceVariantText = colors.base04;
            surfaceTint = colors.base0E;
            background = colors.base00;
            backgroundText = colors.base05;
            outline = colors.base03;
            surfaceContainerLowest = colors.base11;
            surfaceContainerLow = colors.base01;
            surfaceContainer = colors.base02;
            surfaceContainerHigh = colors.base03;
            surfaceContainerHighest = colors.base04;
            error = colors.base08;
            warning = colors.base0A;
            info = colors.base0C;
            matugen_type = "scheme-tonal-spot";
          };
        };
        dmsOverview = pkgs.writeShellScriptBin "dms-overview" ''
          set -eu
          if [ -n "''${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
            exec ${dms}/bin/dms ipc call hypr toggleOverview
          fi
          exec ${pkgs.niri}/bin/niri msg action toggle-overview
        '';
      in
      {
        home.packages = [
          dmsOverview
        ];

        programs.dank-material-shell = {
          enable = true;
          systemd.enable = true;
          package = dms;
          enableDynamicTheming = false;
          enableAudioWavelength = false;
          enableCalendarEvents = true;
          plugins = {
            cast = {
              src = castSrc;
              settings.audioTarget = "local";
            };
            dankKDEConnect.src = dankKDEConnectSrc;
            dankscale = {
              src = dankscaleSrc;
              settings.lastAccount = "craiggwilson@github";
            };
            homeAssistantMonitor.src = homeAssistantMonitorSrc;
            quickCapture = {
              src = quickCaptureSrc;
              settings = {
                backgroundAutoApply = false;
                showToolbarBorder = false;
                doneAction = "clipboard";
              };
            };
          }
          // lib.optionalAttrs hasCloudflareWarp {
            warpToggle.src = warpToggleSrc;
          };
          settings =
            (builtins.fromJSON (builtins.readFile ./${host}-settings.json))
            // {
              currentThemeName = "custom";
              customThemeFile = "${config.xdg.configHome}/dms/themes/hdwlinux-dms.json";
            }
            # Central idle policy as DMS IdleService timeouts (seconds; 0
            # disables). DMS splits AC and battery profiles; the policy has
            # one value for both, except suspend, which only applies on
            # battery unless suspendOnAc is set.
            // {
              acLockTimeout = idle.lockTimeout;
              acMonitorTimeout = idle.monitorTimeout;
              acPostLockMonitorTimeout = idle.postLockMonitorTimeout;
              acSuspendTimeout = if idle.suspendOnAc then idle.suspendTimeout else 0;
              batteryLockTimeout = idle.lockTimeout;
              batteryMonitorTimeout = idle.monitorTimeout;
              batteryPostLockMonitorTimeout = idle.postLockMonitorTimeout;
              batterySuspendTimeout = idle.suspendTimeout;
            };
        };

        xdg.configFile = lib.mkMerge [
          {
            "dms/themes/hdwlinux-dms.json".source = themeFile;

            # DMS's own plugin manager installs plugins as symlinks into
            # ~/.config/dms/plugins/.repos. Home Manager only auto-backs-up
            # non-symlink targets, so it aborts activation on those with
            # "would be clobbered". Force replacement of everything DMS owns.
            "dms/plugin_settings.json".force = true;
            "dms/settings.json".force = true;
          }
          (lib.mapAttrs' (
            name: _: lib.nameValuePair "dms/plugins/${name}" { force = true; }
          ) config.programs.dank-material-shell.plugins)
        ];

        systemd.user.services.dms.Unit.ConditionEnvironment = "HDWLINUX_SHELL=dux";
        systemd.user.services.dcal.Unit.ConditionEnvironment = "HDWLINUX_SHELL=dux";

        programs.dank-calendar = {
          enable = true;
          systemd.enable = true;
        };
      };
  };
}
