{
  config.substrate.modules.programs.herdr.app = {
    tags = [
      "profile:ai"
      "profile:programming"
    ];

    homeManager =
      {
        config,
        lib,
        pkgs,
        ...
      }:
      let
        cfg = config.hdwlinux.programs.herdr;
        herdrApp = pkgs.hdwlinux.herdr-app;
        herdrWebBrowser = pkgs.hdwlinux.herdr-web-browser;
        agentMetadataPlugin = pkgs.runCommand "herdr-agent-metadata-plugin" { } ''
          mkdir -p "$out"
          cp ${./app/agent-metadata-plugin.js} "$out/agent-metadata-plugin.js"
          cp ${./app/agent-metadata-tui.js} "$out/tui.js"
          printf '%s\n' '${
            builtins.toJSON {
              name = "herdr-agent-metadata-plugin";
              private = true;
              type = "module";
            }
          }' > "$out/package.json"
        '';
        browserDesktopMods = pkgs.runCommand "herdr-web-browser-desktop-mods" { } ''
          mkdir -p "$out"
          cp -R "${herdrWebBrowser}/share/herdr-web-browser/desktop/." "$out/"
          substituteInPlace "$out/herdr-web-browser/main.js" \
            --replace-fail '"__HERDR_BROWSER_BIN__"' '"${lib.getExe herdrWebBrowser}"'
        '';

        jsonFormat = pkgs.formats.json { };

        # The obsidian mod is pinned to the configured vault; auto-detection
        # needs Obsidian running.
        obsidianVault = "~/Projects/github.com/craiggwilson/${cfg.vault}";

        # keys.json's send: values are terminal control characters, spelled
        # here as JSON escapes for fromJSON; toJSON escapes them right back
        # in the generated file.
        sendKey = json: "send:${builtins.fromJSON json}";

        # Desktop keybinds matched to the herdr TUI keymap
        # (modules/programs/herdr/default.nix) on top of herdr-app's shipped
        # defaults. Custom chords are alt/alt+shift except terminal Ctrl+C/V.
        # Alt+p keeps the app palette action; ctrl+shift+p remains its other
        # binding. The TUI's prefix (alt+a)
        # bindings have no app equivalent — keys.json binds single chords
        # only — so those actions keep the app's shipped shortcuts. TUI
        # tabs map to app tabs, TUI workspaces to app spaces.
        keys = {
          global = {
            # Pane navigation: TUI focus_pane_* (arrows + hjkl). alt+down/up
            # replace the app default's agent.next/agent.prev.
            "alt-down" = "pane.go:down";
            "alt-h" = "pane.go:left";
            "alt-j" = "pane.go:down";
            "alt-k" = "pane.go:up";
            "alt-left" = "pane.go:left";
            "alt-l" = "pane.go:right";
            "alt-right" = "pane.go:right";
            "alt-up" = "pane.go:up";

            # Pane movement: TUI swap_pane_* (shift + arrows/hjkl).
            "alt-shift-down" = "pane.swap:down";
            "alt-shift-h" = "pane.swap:left";
            "alt-shift-j" = "pane.swap:down";
            "alt-shift-k" = "pane.swap:up";
            "alt-shift-left" = "pane.swap:left";
            "alt-shift-l" = "pane.swap:right";
            "alt-shift-right" = "pane.swap:right";
            "alt-shift-up" = "pane.swap:up";

            # Pane management: TUI zoom, close_pane, split_horizontal
            # (stacked) and split_vertical (side by side).
            "alt-w" = "pane.close";
            "alt-z" = "pane.zoom";
            "alt--" = "pane.split:down";
            "alt-\\" = "pane.split:right";

            # Tabs: TUI new/close/rename/switch/next/previous_tab. alt+1..9
            # replace the app default's space.select — the TUI switches tabs
            # with them and has no numbered space switching.
            "alt-1" = "tab.select:1";
            "alt-2" = "tab.select:2";
            "alt-3" = "tab.select:3";
            "alt-4" = "tab.select:4";
            "alt-5" = "tab.select:5";
            "alt-6" = "tab.select:6";
            "alt-7" = "tab.select:7";
            "alt-8" = "tab.select:8";
            "alt-9" = "tab.select:9";
            "alt-t" = "tab.new";
            "alt-x" = "tab.close";
            "alt-shift-t" = "tab.rename";
            "alt-]" = "tab.next";
            "alt-[" = "tab.prev";

            # Spaces: TUI next/previous_workspace.
            "alt-tab" = "space.next";
            "alt-shift-tab" = "space.prev";

            # Agents: TUI next/previous_agent.
            "alt-shift-." = "agent.next";
            "alt-shift-," = "agent.prev";

            # Mods. The scratch terminal (our app/scratch mod) is a modal
            # terminal over everything, one per space (shared across
            # machines: it lives on the space's machine, found by its label
            # from any machine), toggled hidden-and-back.
            "alt-`" = "scratch.toggle";
            "alt-p" = "app.palette";
            "alt-o" = "mod.open:obsidian";
            "alt-m" = "herdwatch.toggle";

            # herdr-app shipped defaults kept (no alt counterpart). New app
            # defaults added by upgrades must be merged in here by hand: an
            # edited keys.json is never rewritten by the app.
            "ctrl-+" = "app.zoom_in";
            "ctrl--" = "app.zoom_out";
            "ctrl-0" = "app.zoom_reset";
            "ctrl-=" = "app.zoom_in";
            "ctrl-?" = "app.help";
            "ctrl-shift-/" = "app.help";
            "ctrl-shift-?" = "app.help";
            "ctrl-shift-b" = "layout.toggle:sidebar";
            "cmd-shift-b" = "mod.open:herdr-web-browser";
            "ctrl-shift-n" = "space.new";
            "ctrl-shift-k" = "mod.open:picker";
            "ctrl-shift-p" = "app.palette";
            "ctrl-," = "app.settings";
            "ctrl-shift-l" = "layout.switch";
            "shift-f2" = "space.rename";
          };

          # Terminal focus: copy selections with Ctrl+C, but leave interrupts
          # alone when there is no selection; Ctrl+V is ordinary paste.
          terminal = {
            "ctrl-backspace" = sendKey "\"\\u0017\"";
            "ctrl-c" = "terminal.copy";
            "ctrl-left" = sendKey "\"\\u001bb\"";
            "ctrl-right" = sendKey "\"\\u001bf\"";
            "ctrl-shift-c" = "terminal.copy";
            "ctrl-shift-v" = "terminal.paste";
            "ctrl-shift-f" = "terminal.search";
            "ctrl-v" = "terminal.paste";
            "ctrl-insert" = "terminal.copy";
            "shift-insert" = "terminal.paste";
          };

          # While the obsidian mod has the keyboard.
          "mod:obsidian" = {
            "alt-enter" = "obsidian.send";
            "alt-j" = "obsidian.next";
            "alt-k" = "obsidian.prev";
            "alt-s" = "obsidian.save";
          };
        };

        keysFile = jsonFormat.generate "herdr-app-keys.json" keys;

        # Obsidian mod config, pinned to one vault (the mod's auto-detection
        # needs Obsidian running). Installed once: edits after that stick.
        obsidianConfig = (pkgs.formats.json { }).generate "herdr-app-obsidian.json" {
          vault = obsidianVault;
        };

        # Third-party mods, fetched and pinned. To update one, bump both rev
        # and hash: the rev from the repo, the hash from
        # `nix hash path` on the extracted
        # https://github.com/<owner>/<repo>/archive/<rev>.tar.gz tree.
        #
        # What they run, from each repo's own disclosure and a code review:
        # - herdr-web-browser (MattJColes): Nix-built CLI, with a separate
        #   Nix Chromium binary and Herdr state profile; cookie import and
        #   global agent-instruction setup stay disabled.
        # - herdr-app-jj (sebcbi1): jj and git in the space's folder, on
        #   this machine and on connected ones. No network.
        # - herdr-mod-tab-host (gadenbuie): sh -c running the show commands
        #   that installed mods declare in their mod.json.
        # - herdr-ttt (cha2maru): sh/hc to find ttt; if missing it can offer
        #   ttt's install.sh piped to sh, only after a confirm click.
        # - herdwatch (bryan-duarte): ssh to the hosts in
        #   ~/.config/herdwatch/hosts.conf for read-only probes, and the
        #   confirmed actions offered in its console (kill a process tree,
        #   remove a worktree, docker prune) over the same ssh.
        # - herdr-obsidian (cunderw): rg/hc/tail/xdg-open/an editor over the
        #   vault, and ~/.claude transcripts to save an agent's reply.
        jjSrc = pkgs.fetchFromGitHub {
          owner = "sebcbi1";
          repo = "herdr-app-jj";
          rev = "1ffdc17f5f36b50f3ee502fadf5abf3f4742c1fd";
          hash = "sha256-WH5221VZXo6W1kLg390HQha26Y+Mzx9CQWK2QIxcG/c=";
        };
        tabHostSrc = pkgs.fetchFromGitHub {
          owner = "gadenbuie";
          repo = "herdr-mod-tab-host";
          rev = "e272a8238afe0d7c38e9091b95b3968f408fe57f";
          hash = "sha256-wu0PJBBSPVOuw8b/wRiohc41AMOefqx556Wwa6x+SV0=";
        };
        tttSrc = pkgs.fetchFromGitHub {
          owner = "cha2maru";
          repo = "herdr-ttt";
          rev = "146ecb24ae5b86cba24cb2616e3336d176b9926c";
          hash = "sha256-mAuDH0WTocHDcNt4yTilEHBwYxIjDJmTK7aL+M9iK6o=";
        };
        herdwatchSrc = pkgs.fetchFromGitHub {
          owner = "bryan-duarte";
          repo = "herdwatch";
          rev = "55730af1513f235f1abb37d7d2d5c8222f3dd16c";
          hash = "sha256-Zod8rNZuOKdRQFWyQEQhRmjtj0s86q7MNeBQTUjkcfE=";
        };
        obsidianSrc = pkgs.fetchFromGitHub {
          owner = "cunderw";
          repo = "herdr-obsidian";
          rev = "099878139ed7179180022214616d2ab59df52db0";
          hash = "sha256-wc4wkiCoLo4rehs3RW6Dr30I7k7bIzT1VaHxZnd6v0U=";
        };

        # jj-workspace: workspaces land in ~/Projects/workspaces/<repo>/<name>
        # (upstream puts them in ~/.herdr/worktrees/<repo>/<name> and offers
        # no config knob for it, hence the one-line substitution).
        jjWorkspaceMod = pkgs.runCommand "herdr-jj-workspace" { } ''
          cp -r ${jjSrc}/mods/jj-workspace $out
          chmod -R +w $out
          substituteInPlace $out/main.js \
            --replace-fail '`''${home}/.herdr/worktrees`' '`''${home}/Projects/workspaces`'
        '';

        # Add the workspace-nav folder action to the pinned context menu.
        jjMenuMod = pkgs.runCommand "herdr-jj-menu" { nativeBuildInputs = [ pkgs.patch ]; } ''
          cp -r ${jjSrc}/mods/jj-menu $out
          chmod -R +w $out
          (cd $out && patch -p1 < ${./app/jj-menu.patch})
        '';

        # Every mod to install: name -> source folder. Fetched from the
        # pinned repos above (jj-workspace with a one-line substitution),
        # plus the Nix-managed local mods.
        mods = {
          herdwatch = "${herdwatchSrc}/mods/herdwatch";
          jj-changes = "${jjSrc}/mods/jj-changes";
          jj-menu = jjMenuMod;
          jj-status = "${jjSrc}/mods/jj-status";
          jj-workspace = jjWorkspaceMod;
          obsidian = "${obsidianSrc}/mods/obsidian";
          scratch = "${./app/scratch}";
          tab-host = "${tabHostSrc}/mods/tab-host";
          ttt-tabs = "${tttSrc}/mods/ttt-tabs";
          workspace-console = "${./app/workspace-console}";
          workspace-nav = "${./app/workspace-nav}";
          workspace-tabs = "${./app/workspace-tabs}";
          herdr-web-browser = "${browserDesktopMods}/herdr-web-browser";
          herdr-web-browser-picker = "${browserDesktopMods}/herdr-web-browser-picker";
          herdr-web-browser-settings = "${browserDesktopMods}/herdr-web-browser-settings";
          herdr-web-browser-theme = "${browserDesktopMods}/herdr-web-browser-theme";
          herdr-web-browser-toast = "${browserDesktopMods}/herdr-web-browser-toast";
        };

        browserConfig = pkgs.writeText "herdr-web-browser-config.toml" ''
          # This Chromium binary and Herdr-owned profile are separate from user Chrome.
          chrome_path = "${lib.getExe pkgs.chromium}"
          install_agents = false
        '';

        browserProgram = jsonFormat.generate "herdr-web-browser-program.json" {
          name = "Browser";
          icon = "mods/herdr-web-browser/icon.svg";
          tint = true;
          tile = "#1a73e8";
          color = "#ffffff";
          run = [
            (lib.getExe herdrWebBrowser)
            "menu-open"
          ];
        };

        # herdr-app owns its config folder: it rewrites files on upgrade and
        # through its ctrl-alt-shift-escape escape hatch, and it does not
        # hot-reload symlinked mod folders. Config therefore lands as
        # activation copies of store content rather than xdg symlinks.
        installHerdrAppConfig = ''
          app_home="''${XDG_CONFIG_HOME:-$HOME/.config}/herdr-app"
          mkdir -p "$app_home/layouts" "$app_home/mods"

          # Mods first: the app's key parser drops <mod>.<command> bindings
          # whose mod folder is missing at keys.json load time. chmod before
          # rm: an earlier activation's cp -a preserved the store's read-only
          # directory modes, which made rm fail and abort this whole script;
          # chmod after cp so the app can write its type stubs and the next
          # rm works.
          ${lib.concatStringsSep "\n" (
            lib.mapAttrsToList (name: src: ''
              chmod -R u+w "$app_home/mods/${name}" 2>/dev/null || true
              rm -rf "$app_home/mods/${name}"
              run cp -a ${src} "$app_home/mods/${name}"
              chmod -R u+w "$app_home/mods/${name}"
              verboseEcho "herdr-app: installed mod '${name}'"
            '') mods
          )}

          # The HTML plan workflow replaces the old Markdown-only pane.
          chmod -R u+w "$app_home/mods/plan-view" 2>/dev/null || true
          rm -rf "$app_home/mods/plan-view"

          for name in herdr-web-browser herdr-web-browser-picker herdr-web-browser-settings herdr-web-browser-theme herdr-web-browser-toast; do
            run ${herdrApp}/bin/herdr-app check "$app_home/mods/$name"
          done

          # Remove the old Nix-managed panel so tab-host no longer exposes it.
          chmod -R u+w "$app_home/mods/plannotator" 2>/dev/null || true
          rm -rf "$app_home/mods/plannotator"

          # Install our workspace layout without changing the selected layout.
          run install -Dm644 ${./app/layouts/hdwlinux.json} "$app_home/layouts/hdwlinux.json"
          verboseEcho "herdr-app: installed layout hdwlinux"

          run install -Dm644 ${keysFile} "$app_home/keys.json"
          verboseEcho "herdr-app: installed keys.json"

          programs_src="$app_home/programs.json"
          [ -f "$programs_src" ] || printf '{}' > "$programs_src"
          programs_next="$programs_src.next"
          if ${pkgs.jq}/bin/jq --argjson browser "$(cat ${browserProgram})" \
            '.programs = (.programs // {}) | .programs["herdr-web-browser"] = $browser' \
            "$programs_src" > "$programs_next"; then
            run mv "$programs_next" "$programs_src"
            verboseEcho "herdr-app: registered Browser in programs.json"
          else
            rm -f "$programs_next"
            errorEcho "herdr-app: could not register Browser in programs.json"
            exit 1
          fi

          if [ ! -e "$app_home/obsidian.json" ]; then
            run install -Dm644 ${obsidianConfig} "$app_home/obsidian.json"
            verboseEcho "herdr-app: installed obsidian.json"
          fi

        '';
      in
      {
        # Herdr owns its TUI adapter; removing this module drops the plugin reference too.
        programs.opencode.cli.plugins = [ { package = "${agentMetadataPlugin}"; } ];

        # The compositor scratch workspaces launch herdr-app through the
        # desktop apps abstraction (app-herdr); super+t keeps app-terminal —
        # ghostty — as the standalone terminal.
        hdwlinux.desktop.apps.herdr = lib.mkIf (config ? hdwlinux.desktop.apps) {
          package = herdrApp;
          desktopName = "herdr-app.desktop";
        };

        home.file.".config/herdr/plugins/config/herdr-web-browser/config.toml".source = browserConfig;

        home.packages = [
          herdrApp
          herdrWebBrowser
          # Opens a self-contained HTML plan in the Herdr browser beside the agent.
          (pkgs.writeShellApplication {
            name = "plan-show";
            runtimeInputs = [
              herdrWebBrowser
              pkgs.coreutils
            ];
            text = ''
              [ $# -eq 1 ] || { echo "usage: plan-show <plan.html>" >&2; exit 2; }
              file=$(realpath -e "$1")
              case "$file" in
                *.html|*.htm) ;;
                *) echo "plan-show: expected an HTML file, got $file" >&2; exit 2 ;;
              esac
              herdr-web-browser open "$file" --show
            '';
          })
        ];

        home.activation.herdrAppConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] installHerdrAppConfig;
      };
  };
}
