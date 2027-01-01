{
  config.substrate.modules.desktop.compositors.niri = {
    tags = [
      "desktop:compositors:niri"
    ];

    nixos =
      {
        lib,
        pkgs,
        ...
      }:
      let
        # Niri built with the gammons scratchpad patch (niri-wm/niri PR #2807,
        # closed unmerged upstream as a primarily-AI PR). The vendored patch is
        # regenerated against niri 26.04 (nixpkgs' current version here) from
        # the PR diff, with these adaptations:
        # - the with_windows caller hunk retargeted from src/niri.rs to
        #   src/screencasting/mod.rs, where it moved by 26.04;
        # - hidden scratchpad tiles kept out of Workspace::tiles() AND out of
        #   the IPC window list: the PR chained them into tiles() (leaking
        #   hidden windows into windows()/has_window() and failing 4 of its own
        #   tests) and exposed them over IPC, where shells (dms) choke on the
        #   phantom windows and spin a core each; hidden = gone from shells'
        #   view, like i3's scratchpad;
        # - the hidden stack lives on the Layout, not per workspace: i3's
        #   scratchpad is one global container, and per-workspace stacks meant
        #   toggling from another workspace or monitor found nothing and
        #   re-spawned the app;
        # - is_scratchpad stays true while a scratchpad is shown, so
        #   "hide a visible scratchpad" works (the PR reset the flag on show,
        #   making that path dead code);
        # - Layout::move_scratchpad ignores windows that are not in any layout
        #   instead of unwrapping (a stale or hidden id over IPC would panic);
        # - focus sync also searches hidden scratchpad windows when clearing
        #   the outgoing window's focused flag; otherwise hiding a focused
        #   window leaves the flag stuck and niri reports two focused windows
        #   forever (IPC event-stream flood, shells reconnect-loop).
        # Rollback is a revert of the change that introduced the patch.
        niriPackage = pkgs.niri.overrideAttrs (old: {
          # ++ not +: nix's + mis-coerces lists containing paths to strings.
          patches = (old.patches or [ ]) ++ [
            ./niri-scratchpad.patch
            # Scratchpad window fly-in (when it appears) and fly-out (when it
            # is dismissed); applied after the scratchpad patch above.
            ./niri-scratchpad-flyin.patch
          ];
        });
        # Toggle helper for the patched compositor. i3-style semantics:
        # visible on the active workspace -> hide; visible on another
        # workspace -> summon it here; hidden -> pop the global scratchpad
        # here (spawn the app only if nothing appeared, i.e. it died while
        # hidden). Hidden windows are deliberately invisible to IPC (shells
        # choke on the phantoms), so a hidden window cannot be looked up by
        # app-id. Usage: <app-id> [spawn-command...]
        scratchpadToggle = pkgs.writeShellApplication {
          name = "niri-scratchpad-native-toggle";
          runtimeInputs = [
            niriPackage
            pkgs.jq
            pkgs.coreutils
          ];
          text = ''
            app_id="''${1:?usage: niri-scratchpad-native-toggle <app-id> [spawn-command...]}"
            shift
            windows=$(niri msg --json windows)
            active_ws=$(niri msg --json workspaces | jq -r '([.[] | select(.is_focused)] + [.[] | select(.is_active)])[0].id // empty')
            visible_id=$(printf '%s' "$windows" | jq -r --arg app "$app_id" '.[] | select(.app_id == $app) | .id' | head -n1)
            window_ws=$(printf '%s' "$windows" | jq -r --arg app "$app_id" '.[] | select(.app_id == $app) | .workspace_id' | head -n1)

            if [ -n "$visible_id" ]; then
              if [ "$window_ws" = "$active_ws" ]; then
                # Already on the active workspace: hide it.
                exec niri msg action move-scratchpad --id "$visible_id"
              fi
              # Visible on another workspace: summon it here. Hide it onto the
              # global scratchpad stack, then pop the most recently hidden
              # tile (this one) onto the active workspace.
              niri msg action move-scratchpad --id "$visible_id"
              niri msg action scratchpad-show
              exit 0
            fi

            # Not visible: pop the global scratchpad onto the active workspace.
            niri msg action scratchpad-show
            sleep 0.2
            visible_id=$(niri msg --json windows | jq -r --arg app "$app_id" '.[] | select(.app_id == $app) | .id' | head -n1)
            if [ -n "$visible_id" ]; then
              exit 0
            fi
            # Still nothing: the app died while hidden or was never spawned.
            if [ "$#" -gt 0 ]; then
              exec niri msg action spawn -- "$@"
            fi
            echo "niri-scratchpad-native-toggle: no window with app-id '$app_id' and no spawn command given" >&2
            exit 1
          '';
        };
      in
      {
        programs = {
          niri = {
            enable = true;
            package = niriPackage;
          };
        };

        hdwlinux.desktop.compositors.niri = {
          command = "/run/current-system/sw/bin/niri-session";
          comment = "A scrollable-tiling Wayland compositor";
          desktopName = "niri";
          prettyName = "Niri";
        };

        services = {
          xserver.desktopManager.runXdgAutostartIfNone = true;
        };

        systemd.packages = [ niriPackage ];

        environment.systemPackages = [ scratchpadToggle ];

        environment.sessionVariables = {
          GSK_RENDERER = "gl";
        };

        xdg.portal = {
          enable = true;
          configPackages = [ niriPackage ];
          config.niri = {
            default = lib.mkForce [
              "gnome"
              "gtk"
            ];
            "org.freedesktop.impl.portal.FileChooser" = [ "dfiles" ];
            # Route screen sharing to gnome portal for window selection support
            "org.freedesktop.impl.portal.ScreenCast" = [ "gnome" ];
            "org.freedesktop.impl.portal.RemoteDesktop" = [ "gnome" ];
            "org.freedesktop.impl.portal.Secret" = [ "gnome-keyring" ];
          };
          xdgOpenUsePortal = true;
        };
      };

    homeManager =
      {
        config,
        lib,
        pkgs,
        ...
      }:
      let
        colors = config.hdwlinux.theme.colors.hexWithHashtag;
        nativeActionCommands = {
          centerColumn = "center-column";
          closeWindow = "close-window";
          consumeWindowLeft = "consume-or-expel-window-left";
          consumeWindowRight = "consume-or-expel-window-right";
          exitCompositor = "quit";
          focusWindowDown = "focus-window-or-monitor-down";
          focusWindowLeft = "focus-column-or-monitor-left";
          focusWindowRight = "focus-column-or-monitor-right";
          focusWindowUp = "focus-window-or-monitor-up";
          focusWorkspaceDown = "focus-workspace-down";
          focusWorkspaceUp = "focus-workspace-up";
          increaseColumnWidth = ''set-column-width "+10%"'';
          increaseWindowHeight = ''set-window-height "+10%"'';
          maximizeWindow = "maximize-window-to-edges";
          moveColumnDown = "move-window-down";
          moveColumnLeft = "move-column-left-or-to-monitor-left";
          moveColumnRight = "move-column-right-or-to-monitor-right";
          moveColumnUp = "move-window-up";
          moveWorkspaceDown = "move-workspace-down";
          moveWorkspaceUp = "move-workspace-up";
          switchColumnWidth = "switch-preset-column-width";
          showHotkeyOverlay = "show-hotkey-overlay";
          toggleFloating = "toggle-window-floating";
          toggleFullscreen = "fullscreen-window";
          toggleOverview = "toggle-overview";
          toggleScratchpad = ''spawn-sh "niri-scratchpad-native-toggle herdr-app app-herdr"'';
          toggleTabbedDisplay = "toggle-column-tabbed-display";
        };
        nativeActions =
          nativeActionCommands
          // lib.concatMapAttrs (number: _: {
            "focusWorkspace${number}" = "focus-workspace ${number}";
            "moveColumnToWorkspace${number}" = "move-column-to-workspace ${number}";
          }) (lib.genAttrs (map toString (lib.range 1 10)) (_: { }));
        # Resolution order: native compositor mapping, then the hdwlinux-action
        # dispatcher (when shell overrides exist), then the default command.
        resolveCommand =
          name: action:
          if nativeActions ? ${name} then
            {
              type = "native";
              value = nativeActions.${name};
            }
          else if action.commandOverride != { } then
            {
              type = "spawn";
              argv = [
                "hdwlinux-action"
                name
              ];
            }
          else if action.command != null then
            (
              if builtins.isList action.command then
                {
                  type = "spawn";
                  argv = action.command;
                }
              else
                {
                  type = "native";
                  value = action.command.value;
                }
            )
          else
            throw "niri: action '${name}' has no native mapping, command, or commandOverride";
        renderSpec =
          spec:
          if spec.type == "native" then
            "{ ${spec.value}; }"
          else
            "{ spawn ${lib.concatMapStringsSep " " builtins.toJSON spec.argv}; }";
        actionBindings =
          lib.concatMapStringsSep "\n"
            (
              name:
              let
                action = config.hdwlinux.desktop.actions.${name};
              in
              "    ${action.binding} hotkey-overlay-title=${
                    if action.showInHotkeyOverlay then builtins.toJSON action.description else "null"
                  } ${renderSpec (resolveCommand name action)}"
            )
            (
              lib.filter (name: config.hdwlinux.desktop.actions.${name}.binding != null) (
                builtins.attrNames config.hdwlinux.desktop.actions
              )
            );
        mouseBindings = lib.concatMapStringsSep "\n" (
          binding:
          let
            niriBinding =
              lib.replaceStrings
                [ "mouse_down" "mouse_up" "mouse_left" "mouse_right" ]
                [ "WheelScrollDown" "WheelScrollUp" "WheelScrollLeft" "WheelScrollRight" ]
                binding.binding;
            action = lib.attrByPath [ binding.action ] null {
              focusWindowLeft = "focus-column-or-monitor-left";
              focusWindowRight = "focus-column-or-monitor-right";
              focusWorkspaceDown = "focus-workspace-down";
              focusWorkspaceUp = "focus-workspace-up";
            };
          in
          lib.optionalString (action != null) "    ${niriBinding} { ${action}; }"
        ) (lib.attrValues config.hdwlinux.desktop.mouseBindings);
      in
      {
        home.packages = [
          (pkgs.xwayland-satellite.override { withSystemd = false; })
        ];

        home.sessionVariables.NIRI_DISABLE_SYSTEM_MANAGER_NOTIFY = "1";

        systemd.user.startServices = true;

        xdg.configFile = {
          "niri/config.kdl".text = ''
            include "colors.kdl"
            include "common.kdl"
            include "noctalia.kdl"
            include "custom.kdl"
            include "dux.kdl"
            include "actions.kdl"
          '';

          "niri/common.kdl".source = ./config/common.kdl;
          "niri/noctalia.kdl".source = ./config/noctalia.kdl;
          "niri/custom.kdl".source = ./config/custom.kdl;
          "niri/dux.kdl".source = ./config/dux.kdl;

          "niri/colors.kdl".text = ''
            layout {
                background-color "${colors.base00}"

                focus-ring {
                    active-color "${colors.base0E}"
                    active-gradient from="${colors.base0E}" to="${colors.base07}" angle=45
                    inactive-color "${colors.base03}"
                    urgent-color "${colors.base06}"
                }

                shadow {
                    on
                    softness 30
                    spread 8
                    offset x=0 y=5
                    draw-behind-window false
                    color "${colors.base11}b0"
                }

                insert-hint {
                    color "${colors.base09}80"
                }

                tab-indicator {
                    active-color "${colors.base0B}"
                    inactive-color "${colors.base03}"
                    urgent-color "${colors.base06}"
                }
            }

            overview {
                backdrop-color "${colors.base00}"
            }

            window-rule {
                match is-window-cast-target=true
                focus-ring {
                    active-color "${colors.base0A}80"
                }
                shadow {
                    on
                    color "${colors.base0A}80"
                }
            }

            window-rule {
                match is-floating=true

                shadow {
                    on
                    
                    softness 40
                    draw-behind-window true
                    spread 25
                    color "${colors.base11}70"
                }

                focus-ring {
                    active-color "${colors.base08}"
                    active-gradient from="${colors.base08}" to="${colors.base12}" angle=45
                }
            }
          '';

          "niri/actions.kdl".text = ''
              binds {
            ${actionBindings}
            ${mouseBindings}
              }
          '';
        };
      };
  };
}
