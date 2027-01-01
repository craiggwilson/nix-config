# MangoWM: dwm-style tags, not workspaces. Config is rendered directly (like
# the niri module) because nixpkgs ships no NixOS module for it; upstream
# github:mangowm/mango carries NixOS/HM modules and outpaces nixpkgs, so
# switch to the flake if a needed feature lands there first.
#
# Facts that shape this module (verified against the 0.19.x source):
# - Config resolves from $HOME/.config/mango directly; XDG_CONFIG_HOME is
#   ignored (load.c builds the path from the home directory). Hot reload
#   exists but is opt-in (auto_reload_config=1, set below); `mango -p`
#   validates a file without starting.
# - tag_num=10 gives one tag per hdwlinux workspace action (1-10); tag 0 is
#   mango's special-workspace overlay, unused here.
# - The bind conflict check fails a config load over duplicate *user* binds
#   only; mango's built-in defaults (VT switches) are exempt. The dux shell's
#   dms/*.conf fragments are sourced last, so a DMS rebind of a key hdwlinux
#   owns surfaces as a mangonag error instead of failing silently.
# - window_rule app_id/title matching is case-sensitive PCRE2 (unanchored),
#   so rules anchor their patterns.
{
  config.substrate.modules.desktop.compositors.mango = {
    tags = [ "desktop:compositors:mango" ];

    nixos =
      {
        pkgs,
        ...
      }:
      {
        environment.systemPackages = [
          pkgs.mango
          # Screen share/capture route through xdg-desktop-portal-wlr, which
          # has no picker of its own (it tries slurp/wmenu/wofi/rofi/... in
          # order and sharing fails without one).
          pkgs.xdg-desktop-portal-wlr
          pkgs.slurp
        ];

        hdwlinux.desktop.compositors.mango = {
          command = "/run/current-system/sw/bin/mango";
          comment = "A dwm-style tagged tiling Wayland compositor";
          desktopName = "mango";
          prettyName = "Mango";
        };

        environment.sessionVariables = {
          GSK_RENDERER = "gl";
        };

        xdg.portal = {
          enable = true;
          # The package ships a system mango-portals.conf fallback
          # (ScreenCast/Screenshot=wlr, default=gtk); this adds the
          # gnome-keyring Secret backend the other compositors use.
          config.mango = {
            default = [ "gtk" ];
            "org.freedesktop.impl.portal.FileChooser" = [ "dfiles" ];
            "org.freedesktop.impl.portal.ScreenCast" = [ "wlr" ];
            "org.freedesktop.impl.portal.Screenshot" = [ "wlr" ];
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
        colors = config.hdwlinux.theme.colors.hex;
        # mango colors are 0xRRGGBBAA; the palette is bare 6-digit hex.
        color = name: alpha: "0x${colors.${name}}${alpha}";

        # Native dispatch mappings. Resolution order matches the niri/hyprland
        # modules: native dispatch, then the hdwlinux-action dispatcher (shell
        # overrides), then the action's default command.
        nativeActionCommands = {
          # centerwin centers a floating window inside the usable (reserved)
          # area; mango's scratchpad placement centers on the whole monitor,
          # which read as off-center. Tiled windows ignore it (the scroller
          # keeps the focused window on-screen via scroller_prefer_center).
          centerColumn = "centerwin";
          closeWindow = "killclient";
          exitCompositor = "quit";
          # No consume/expel; swap places with the neighbor instead.
          consumeWindowLeft = "exchange_client,left";
          consumeWindowRight = "exchange_client,right";
          focusWindowDown = "focusdir,down";
          focusWindowLeft = "focusdir,left";
          focusWindowRight = "focusdir,right";
          focusWindowUp = "focusdir,up";
          focusWorkspaceDown = "viewtoright";
          focusWorkspaceUp = "viewtoleft";
          # Scroller proportions are absolute, not incremental.
          increaseColumnWidth = "set_proportion,0.95";
          # Floating windows only; tiled height is layout-driven.
          increaseWindowHeight = "resizewin,+0,+50";
          maximizeWindow = "togglemaximizescreen";
          moveColumnDown = "move_client,down";
          moveColumnLeft = "move_client,left";
          moveColumnRight = "move_client,right";
          moveColumnUp = "move_client,up";
          moveWorkspaceDown = "tagtoright";
          moveWorkspaceUp = "tagtoleft";
          switchColumnWidth = "switch_proportion_preset";
          # No native hotkey overlay; same cheatsheet spawn as hyprland
          # (needs the custom shell's vicinae on PATH).
          showHotkeyOverlay = "spawn,uwsm app -- vicinae vicinae://launch/keybind-cheatsheet";
          toggleFloating = "togglefloating";
          toggleFullscreen = "togglefullscreen";
          toggleOverview = "toggleworkspaceoverview";
          # Named scratchpad: spawns app-herdr when missing, otherwise toggles
          # visibility — the semantics niri needed a patched scratchpad for.
          toggleScratchpad = "toggle_named_scratchpad,herdr-app,none,app-herdr";
        };
        nativeActions =
          nativeActionCommands
          // lib.concatMapAttrs (number: _: {
            "focusWorkspace${number}" = "view,${number}";
            "moveColumnToWorkspace${number}" = "tag,${number}";
          }) (lib.genAttrs (map toString (lib.range 1 10)) (_: { }));

        # Actions that carry a binding but have no mango dispatch equivalent.
        # Left unbound and documented in the config rather than mapped to
        # something misleading.
        unmappedActions = {
          toggleTabbedDisplay = "mango has no tab/group toggle; groups exist via groupjoin/groupleave/groupfocus (unbound)";
        };

        resolveCommand =
          name: action:
          if unmappedActions ? ${name} then
            null
          else if nativeActions ? ${name} then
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
            throw "mango: action '${name}' has no native mapping, command, or commandOverride";

        modifierMap = {
          Mod = "SUPER";
          Ctrl = "CTRL";
          Shift = "SHIFT";
          Alt = "ALT";
        };
        renderModifiers =
          modifiers:
          if modifiers == [ ] then
            "NONE"
          else
            lib.concatStringsSep "+" (map (m: modifierMap.${m} or (lib.toUpper m)) modifiers);
        renderBinding =
          binding: command:
          let
            parts = lib.splitString "+" binding;
          in
          "bind=${renderModifiers (lib.init parts)},${lib.last parts},${command}";

        actionBindings =
          lib.concatMapStringsSep "\n"
            (
              name:
              let
                action = config.hdwlinux.desktop.actions.${name};
                spec = resolveCommand name action;
              in
              if spec == null then
                "# ${name} (${action.binding}): ${unmappedActions.${name}}"
              else if spec.type == "native" then
                renderBinding action.binding spec.value
              else
                renderBinding action.binding "spawn,${lib.concatStringsSep " " spec.argv}"
            )
            (
              lib.filter (name: config.hdwlinux.desktop.actions.${name}.binding != null) (
                builtins.attrNames config.hdwlinux.desktop.actions
              )
            );

        # dwm-style tagsets: the action bindings above view one tag alone
        # (Mod+<digit>) and move a window to one tag alone (Mod+Shift+<digit>);
        # these add the combine keys. Both dispatches ignore degenerate cases
        # in the source: toggling the last tag off the view, or a window's
        # last tag, does nothing.
        tagCombineBindings = lib.concatMapStringsSep "\n" (
          number:
          let
            key = if number == 10 then "0" else toString number;
          in
          ''
            bind=SUPER+CTRL,${key},toggleview,${toString number}
            bind=SUPER+ALT+SHIFT,${key},toggletag,${toString number}''
        ) (lib.range 1 10);

        mouseBindingCommands = {
          focusWindowLeft = "focusdir,left";
          focusWindowRight = "focusdir,right";
          focusWorkspaceDown = "viewtoright_have_client";
          focusWorkspaceUp = "viewtoleft_have_client";
          moveWindow = "moveresize,curmove";
          resizeWindow = "moveresize,curresize";
        };
        axisDirections = {
          mouse_left = "LEFT";
          mouse_right = "RIGHT";
          mouse_up = "UP";
          mouse_down = "DOWN";
        };
        mouseBindings = lib.concatMapStringsSep "\n" (
          binding:
          let
            parts = lib.splitString "+" binding.binding;
            target = lib.last parts;
            modifiers = renderModifiers (lib.init parts);
            command = mouseBindingCommands.${binding.action};
          in
          # "mouse_left"-style targets are wheel axes; "mouse:272"-style
          # targets are hardware buttons (272/273 = left/right).
          if axisDirections ? ${target} then
            "axisbind=${modifiers},${axisDirections.${target}},${command}"
          else
            "mousebind=${modifiers},code:${lib.removePrefix "mouse:" target},${command}"
        ) (lib.attrValues config.hdwlinux.desktop.mouseBindings);

        gestureBindings =
          lib.concatMapStringsSep "\n"
            (
              gesture:
              let
                fingers = toString gesture.fingers;
              in
              if gesture.action == "workspaceSwitch" && gesture.direction == "vertical" then
                # Inverted vs the wheel convention: up = next tag, down =
                # previous, so the swipe follows the finger (niri/hyprland).
                ''
                  gesturebind=none,up,${fingers},viewtoright
                  gesturebind=none,down,${fingers},viewtoleft''
              else if gesture.action == "columnMovement" && gesture.direction == "horizontal" then
                ''
                  gesturebind=none,left,${fingers},focusdir,left
                  gesturebind=none,right,${fingers},focusdir,right''
              else
                ""
            )
            (
              lib.filter (
                gesture: gesture.action == "workspaceSwitch" || gesture.action == "columnMovement"
              ) config.hdwlinux.desktop.gestures
            );

        # herdr-app dropdown (Mod+Grave): the named-scratchpad rule makes
        # toggle_named_scratchpad spawn-and-toggle it; size comes from the
        # scratchpad_*_ratio settings.
        windowRules = [
          "window_rule=is_named_scratchpad:1,app_id:herdr-app"
          # hyprland's special:dropdown (border_size = 0) and niri's stash
          # show herdr without a window border; mango's scratchpad ring read
          # as an extra border inside the dux shell.
          "window_rule=no_border:1,app_id:^herdr-app$"
          # Keep secrets and chat out of screen share/capture (niri parity).
          "window_rule=shield_when_capture:1,app_id:^1password$"
          "window_rule=shield_when_capture:1,app_id:^slack$"
          # 1Password Quick Access floats instead of tiling (hyprland parity).
          "window_rule=is_floating:1,stay_focused:1,title:^Quick Access — 1Password$"
        ]
        # Per-app opacity (hyprland's set plus niri's codium/obsidian).
        ++ map (app: "window_rule=focused_opacity:0.95,unfocused_opacity:0.85,app_id:${app}") [
          "^code$"
          "^codium$"
          "^com.mitchellh.ghostty$"
          "^firefox$"
          "^jetbrains$"
          "^dev.duxlabs.files$"
          "^(Slack|slack)$"
          "^spotify$"
          "^steam$"
          "^obsidian$"
        ];

        # blur_layer=1 blurs every layer surface; the hyprland module's blur
        # layer-rules allowlist never included the dux shell's frame chrome or
        # its transparent edge-exclusion strips, whose gutters frosted into a
        # visible inner border under the global blur. Keep them crisp like
        # they were under hyprland (bar/toast/tooltip/popout keep the frost).
        layerRules = [
          "layer_rule=no_blur:1,layer_name:^dms:(frame|dankisland|desktop|fade-to|lock|blurwallpaper|monitor-identify|niri-overview-spotlight|notification-popup|spotlight:clickcatcher)"
        ];

        # Scroller is mango's PaperWM-style layout (the niri/hyprland-scrolling
        # analog) on every tag; tile is reachable via IPC or a rebind.
        tagRules = map (number: "tag_rule=id:${toString number},layout_name:scroller") (lib.range 1 10);

        configConf = ''
          # MangoWM configuration — generated by
          # modules/desktop/compositors/mango (substrate). Rebuild to change;
          # mango hot-reloads this file on change. Validate with:
          #   mango -c ~/.config/mango/config.conf -p

          # ── Tags ──────────────────────────────────────────────────────────
          # One tag per hdwlinux workspace action (1-10); tag 0 is mango's
          # special-workspace overlay (unused).
          tag_num=10

          # ── Layout ────────────────────────────────────────────────────────
          # Mod+= widens the focused window, Mod+R cycles the niri presets.
          circle_layout=scroller,tile
          scroller_default_proportion=0.9
          scroller_proportion_preset=0.33333,0.95
          # Centering precedence: prefer_overspread and focus_center must be 0
          # for prefer_center to take effect; together they keep the focused
          # window centered only when it leaves the view (niri-ish).
          scroller_prefer_overspread=0
          scroller_focus_center=0
          scroller_prefer_center=1
          ${lib.concatStringsSep "\n" tagRules}

          # ── Gaps, borders, theme ──────────────────────────────────────────
          # Gaps/border mirror hyprland; colors come from the catppuccin
          # palette via hdwlinux.theme.colors.
          gap_inner_horizontal=5
          gap_inner_vertical=5
          gap_outer_horizontal=20
          gap_outer_vertical=20
          border_px=2
          border_radius=10
          root_color=${color "base00" "ff"}
          border_color=${color "base03" "ff"}
          focus_color=${color "base0E" "ff"}
          urgent_color=${color "base06" "ff"}
          scratchpad_color=${color "base0D" "ff"}
          focused_opacity=1.0
          unfocused_opacity=1.0
          blur=1
          blur_layer=1
          blur_params_num_passes=2
          blur_params_radius=7
          shadows=1
          shadow_only_floating=0
          # hyprland keeps shadows subtle (range 4, base00 at ~60% alpha);
          # the first pass here (size 8, blur 20, ~70% alpha) rendered as a
          # wide blurred halo around every window.
          shadows_size=4
          shadows_blur=8
          shadows_color=${color "base11" "99"}

          # ── Animations ────────────────────────────────────────────────────
          # Snappy open/close with a slightly springy open curve (hyprland's
          # bezier 0.05,0.9 -> 0.1,1.05).
          animations=1
          animation_type_open=slide
          animation_type_close=slide
          animation_duration_open=250
          animation_duration_close=200
          animation_duration_move=300
          animation_duration_tag=300
          animation_curve_open=0.05,0.9,0.1,1.05
          animation_curve_close=0.05,0.7,0.1,1
          animation_curve_move=0.46,1.0,0.29,1
          # Vertical tag switches (mango defaults to horizontal slide).
          tag_animation_direction=0

          # ── Input ─────────────────────────────────────────────────────────
          # xkb and touchpad settings mirror the niri module (compose:ralt,
          # ctrl:nocaps, tap, drag-while-tapping, natural scrolling).
          xkb_rules_layout=us
          xkb_rules_options=compose:ralt,ctrl:nocaps
          tap_to_click=1
          tap_and_drag=1
          drag_lock=1
          trackpad_natural_scrolling=1
          trackpad_disable_while_typing=1
          mouse_natural_scrolling=0

          # ── Misc ──────────────────────────────────────────────────────────
          # Hot reload is opt-in; the watcher tracks this file and the
          # sourced dms fragments, so live edits apply without a restart.
          auto_reload_config=1
          xwayland_persistence=1
          sync_obj_enable=1
          # Floating windows stay exactly where placed (hyprland/niri have no
          # edge snapping; the first pass here snapped the scratchpad off
          # center), and focus does not follow the mouse (sloppy_focus
          # defaults to 1).
          enable_floating_snap=0
          sloppy_focus=0
          axis_bind_apply_timeout=100
          cursor_size=24
          cursor_hide_timeout=0
          # One global scratchpad pile (niri parity). Floating scratchpads
          # ignore exclusive zones, so the dux frame's edge band (y≈35-47)
          # is cleared by sizing to 92% of the usable height: a centered
          # 95% scratchpad top (y≈46) slid under the band and looked cut
          # off. 0.92 puts the top at y≈62.
          single_scratchpad=1
          scratchpad_width_ratio=0.95
          scratchpad_height_ratio=0.92
          enable_hotarea=0
          overview_gap_inner=5
          overview_gap_outer=20

          # ── Window & layer rules ──────────────────────────────────────────
          ${lib.concatStringsSep "\n" windowRules}
          ${lib.concatStringsSep "\n" layerRules}

          # ── Key bindings ──────────────────────────────────────────────────
          # Generated from hdwlinux.desktop.actions; Mod -> SUPER, keys are
          # xkb keysym names (resolved case-insensitively against the layout).
          ${actionBindings}

          # ── Tag combine bindings ──────────────────────────────────────────
          # Mod+Ctrl+<digit> toggles a tag in/out of the current view (the
          # combined view arranges under the current tag's layout);
          # Mod+Alt+Shift+<digit> toggles the focused window's membership in
          # a tag. Digit 0 is tag 10.
          ${tagCombineBindings}

          # ── Mouse bindings ────────────────────────────────────────────────
          # Generated from hdwlinux.desktop.mouseBindings: wheel axes use
          # axisbind, dragged buttons use mousebind.
          ${mouseBindings}

          # ── Touchpad gestures ─────────────────────────────────────────────
          # Generated from hdwlinux.desktop.gestures; gesture_live previews
          # the tag transition while dragging.
          gesture_live=1
          ${gestureBindings}

          # ── Dux (DMS) shell fragments ─────────────────────────────────────
          # The dux shell manages these; source_optional keeps the config
          # loadable before DMS has written them.
          source_optional=./dms/binds.conf
          source_optional=./dms/windowrules.conf
          source_optional=./dms/layout.conf
          source_optional=./dms/cursor.conf
          source_optional=./dms/input.conf
          source_optional=./dms/outputs.conf
        '';
      in
      {
        xdg.configFile."mango/config.conf".text = configConf;

        # mango starts mango-session.target (which pulls in
        # graphical-session.target) itself at startup and imports its env into
        # the systemd/dbus user environment; link the unit from the package so
        # `systemctl --user` finds it both under the greetd+uwsm sessions and
        # when mango runs straight from a TTY.
        home.file.".config/systemd/user/mango-session.target".source =
          "${pkgs.mango}/lib/systemd/user/mango-session.target";
      };
  };
}
