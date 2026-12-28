{
  config,
  host,
  lib,
  pkgs,
}:
let
  pins = import ../../../lib/pins.nix;
  flake = config.hdwlinux.flake;
  themeColors = config.hdwlinux.theme.colors;
  jsonFormat = pkgs.formats.json { };
  userDir = "${config.xdg.configHome}/VSCodium/User";

  themeFile = pkgs.writeTextFile {
    name = "vscode-hdwlinux-theme.json";
    text = (import ./_template.nix) themeColors;
  };
  themeExtension =
    pkgs.runCommandLocal "hdwlinux-vscode"
      {
        vscodeExtUniqueId = "hdwlinux.hdwlinux";
        vscodeExtPublisher = "hdwlinux";
        version = "0.0.0";
      }
      ''
        mkdir -p "$out/share/vscode/extensions/$vscodeExtUniqueId/themes"
        ln -s ${./package.json} "$out/share/vscode/extensions/$vscodeExtUniqueId/package.json"
        ln -s ${themeFile} "$out/share/vscode/extensions/$vscodeExtUniqueId/themes/hdwlinux.json"
      '';

  # ---------------------------------------------------------------------------
  # Extension pinning: every extension's version + hash lives in lib/pins.nix
  # (pins.vscodium-extensions), so upgrades are deliberate edits to that one
  # file rather than scattered through the layers below.
  # ---------------------------------------------------------------------------

  # From Open VSX, the registry VSCodium installs from. Publisher case must
  # match the namespace exactly as registered there.
  mkOpenVsixExtension =
    {
      publisher,
      name,
      version,
      hash,
    }:
    pkgs.vscode-utils.buildVscodeExtension {
      pname = "${publisher}-${name}";
      inherit version;
      vscodeExtPublisher = publisher;
      vscodeExtName = name;
      vscodeExtUniqueId = "${publisher}.${name}";
      src = pkgs.fetchurl {
        url = "https://open-vsx.org/api/${publisher}/${name}/${version}/file/${publisher}.${name}-${version}.vsix";
        inherit hash;
        name = "${publisher}.${name}-${version}.vsix";
      };
    };

  # From the VS Code Marketplace. Some publishers ship platform-specific VSIXes;
  # those need arch (e.g. "linux-x64").
  mkPinnedExtension =
    {
      publisher,
      name,
      version,
      hash,
      arch ? "",
    }:
    pkgs.vscode-utils.extensionFromVscodeMarketplace {
      inherit
        publisher
        name
        version
        hash
        arch
        ;
    };

  # ---------------------------------------------------------------------------
  # Layers: each layer has { extensions, settings }.
  # Profiles are composed by merging layers together.
  # ---------------------------------------------------------------------------

  baseLayer = {
    extensions = [
      themeExtension
      (mkPinnedExtension pins.vscodium-extensions.visualjj)
      spekExtension
    ];
    settings = {
      "editor.fontFamily" = "FiraCode Nerd Font Mono";
      "editor.fontLigatures" = true;
      "editor.inlineSuggest.enabled" = true;
      "excalidraw.theme" = "auto";
      "explorer.confirmDelete" = false;
      "explorer.confirmDragAndDrop" = false;
      "extensions.autoCheckUpdates" = false;
      "github.copilot.enable"."*" = false;
      "terminal.integrated.defaultProfile.linux" = "zsh";
      "update.mode" = "none";
      "window.menuBarVisibility" = "toggle";
      "window.titleBarStyle" = "custom";
      "workbench.colorTheme" = "hdwlinux";
      "workbench.editor.pinnedTabsOnSeparateRow" = true;
      "workbench.startupEditor" = "none";
    };
  };

  kdlExtension = mkOpenVsixExtension pins.vscodium-extensions.kdl;

  tlaplusExtension = mkOpenVsixExtension pins.vscodium-extensions.tlaplus;

  spekExtension = mkOpenVsixExtension pins.vscodium-extensions.spek-vscode;

  specLayer = {
    extensions = [
      tlaplusExtension
    ];
    settings = {
      # TLC and PlusCal run as local Java processes; pin the JVM (same package
      # modules/programs/java uses) so resolution never depends on PATH.
      "tlaplus.java.home" = "${pkgs.temurin-bin-21}";
    };
  };

  nixLayer = {
    extensions = [
      (mkPinnedExtension pins.vscodium-extensions.nix-ide)
      kdlExtension
    ];
    settings = {
      "[nix]"."editor.formatOnSave" = true;
      "nix.enableLanguageServer" = true;
      "nix.formatterPath" = [
        "nix"
        "fmt"
        "--"
        "--"
      ];
      "nix.hiddenLanguageServerErrors" = [
        "textDocument/definition"
        "textDocument/formatting"
      ];
      "nix.serverPath" = "${pkgs.nixd}/bin/nixd";
      "nix.serverSettings"."nixd" = {
        "diagnostic"."suppress" = [ ];
        "formatting"."command" = [
          "nix"
          "fmt"
          "--"
          "--"
        ];
        "nixpkgs"."expr" = ''import (builtins.getFlake "${flake}").inputs.nixpkgs { }'';
        "options" = {
          "enable" = true;
          "home-manager"."expr" =
            ''(builtins.getFlake "${flake}").homeConfigurations."${config.hdwlinux.user.name}@${host}".options'';
          "nixos"."expr" = ''(builtins.getFlake "${flake}").nixosConfigurations.${host}.options'';
        };
      };
    };
  };

  rustLayer = {
    extensions = [
      (mkPinnedExtension pins.vscodium-extensions.rust-analyzer)
      (mkPinnedExtension pins.vscodium-extensions.even-better-toml)
    ];
    settings = {
      "[rust]" = {
        "editor.formatOnSave" = true;
        "editor.inlayHints.enabled" = "off";
        "files.insertFinalNewline" = true;
        "files.trimFinalNewlines" = true;
      };
      "lldb.suppressUpdateNotifications" = true;
      # The marketplace VSIX ships no server binary and would otherwise
      # download one at runtime; point it at the nixpkgs binary the way the
      # nixpkgs-packaged extension patches its default.
      "rust-analyzer.server.path" = "${pkgs.rust-analyzer}/bin/rust-analyzer";
      "rust-analyzer.inlayHints.closingBraceHints.enable" = false;
      "rust-analyzer.inlayHints.parameterHints.enable" = false;
      "rust-analyzer.inlayHints.typeHints.enable" = false;
    };
  };

  goLayer = {
    extensions = [
      (mkPinnedExtension pins.vscodium-extensions.go)
    ];
    settings = {
      # GUI-launched codium doesn't inherit a dev-shell PATH; pin every tool
      # the extension needs so it never prompts to `go install` its own.
      "go.alternateTools" = {
        go = "${pkgs.go}/bin/go";
        gopls = "${pkgs.gopls}/bin/gopls";
        dlv = "${pkgs.delve}/bin/dlv";
        golangci-lint = "${pkgs.golangci-lint}/bin/golangci-lint";
      };
      "go.lintOnSave" = "package";
      "go.lintTool" = "golangci-lint";
      "go.vetOnSave" = "off";
    };
  };

  pythonLayer = {
    extensions = [
      (mkPinnedExtension pins.vscodium-extensions.python)
      (mkPinnedExtension pins.vscodium-extensions.ruff)
    ];
    settings = { };
  };

  javaLayer = {
    extensions = [
      (mkPinnedExtension pins.vscodium-extensions.java)
    ];
    settings = { };
  };

  bazelLayer = {
    extensions = [
      (mkPinnedExtension pins.vscodium-extensions.vscode-bazel)
    ];
    settings = {
      "protoc"."options" = [ "--proto_path=\${workspaceRoot}/proto" ];
      "bazel.buildifierExecutable" = lib.getExe' pkgs.bazel-buildtools "buildifier";
    };
  };

  terraformLayer = {
    extensions = [
      (mkPinnedExtension pins.vscodium-extensions.terraform)
    ];
    settings = { };
  };

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  # Merge a list of layers into combined { extensions, settings }.
  mergeLayers =
    layers:
    lib.foldl'
      (acc: layer: {
        extensions = acc.extensions ++ layer.extensions;
        settings = acc.settings // layer.settings;
      })
      {
        extensions = [ ];
        settings = { };
      }
      layers;

  # Generate canonical settings file and merge activation script.
  mkCanonicalSettings =
    profileName: settings:
    let
      settingsDir = if profileName == "default" then userDir else "${userDir}/profiles/${profileName}";
    in
    {
      home.file."${settingsDir}/settings.canonical.json".source =
        jsonFormat.generate "vscode-settings-${profileName}" settings;

      home.activation."vscodeSettings-${profileName}" = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        settings_dir="${settingsDir}"
        canonical="$settings_dir/settings.canonical.json"
        target="$settings_dir/settings.json"

        if [ -f "$target" ] && [ ! -L "$target" ]; then
          if run ${pkgs.jq}/bin/jq -s '.[0] * .[1]' "$target" "$canonical" > "$target.new"; then
            run mv "$target.new" "$target"
            verboseEcho "Merged VS Code settings for profile '${profileName}'"
          else
            errorEcho "Failed to merge VS Code settings for profile '${profileName}'"
          fi
        else
          run rm -f "$target"
          if run cp "$canonical" "$target" && run chmod 644 "$target"; then
            verboseEcho "Initialized VS Code settings for profile '${profileName}'"
          else
            errorEcho "Failed to initialize VS Code settings for profile '${profileName}'"
          fi
        fi
      '';
    };

  # Keybindings shared across all profiles.
  sharedKeybindings = [
    {
      key = "ctrl+alt+shift+p";
      command = "workbench.profiles.actions.switchProfile";
    }
    {
      key = "alt+left";
      command = "workbench.action.navigateBack";
      when = "canNavigateBack";
    }
    {
      key = "alt+right";
      command = "workbench.action.navigateForward";
      when = "canNavigateForward";
    }
  ];

  # Build a VSCodium profile from a list of layers.
  mkProfile =
    layers:
    let
      merged = mergeLayers ([ baseLayer ] ++ layers);
    in
    {
      enableMcpIntegration = true;
      inherit (merged) extensions;
      keybindings = sharedKeybindings;
      _settings = merged.settings;
    };

in
{
  layers = {
    inherit
      baseLayer
      bazelLayer
      goLayer
      javaLayer
      nixLayer
      pythonLayer
      rustLayer
      specLayer
      terraformLayer
      ;
  };
  inherit mkCanonicalSettings mkProfile;
}
