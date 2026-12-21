{
  config,
  host,
  lib,
  pkgs,
}:
let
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
  # Extension pinning: every extension is pinned to an exact VSIX artifact
  # (version + hash) here rather than referenced from nixpkgs, so upgrades are
  # deliberate edits to this file.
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
      (mkPinnedExtension {
        publisher = "visualjj";
        name = "visualjj";
        version = "0.36.3";
        hash = "sha256-ANvVWsFs2lyIc07qKS9HzBBeFBAv3JlHiD7mskjpM/M=";
        arch = "linux-x64";
      })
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

  kdlExtension = mkOpenVsixExtension {
    publisher = "v1hz";
    name = "kdl";
    version = "2.1.3";
    hash = "sha256-i5J4hXU3cOnFiPS+LZ0fIwwQo7hV0dueF0cPXUv25z0=";
  };

  tlaplusExtension = mkOpenVsixExtension {
    publisher = "tlaplus";
    name = "vscode-ide";
    version = "2026.12.60544";
    hash = "sha256-bN1dA5GU6bXKO/TZllKycb3bwV0/reArpTZBMlCbJjA=";
  };

  spekExtension = mkOpenVsixExtension {
    publisher = "kewang";
    name = "spek-vscode";
    version = "1.21.0";
    hash = "sha256-gDx8c5SH5jQ1WNcUqRFv7NMKZjwA3/tdA+srb1skGVM=";
  };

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
      (mkPinnedExtension {
        publisher = "jnoortheen";
        name = "nix-ide";
        version = "0.5.13";
        hash = "sha256-0pMMnYFX+Ghs42Tvfcv9QqwhrEhCjIa7+6xJ51Fa0Dk=";
      })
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
      (mkPinnedExtension {
        publisher = "rust-lang";
        name = "rust-analyzer";
        version = "0.3.2803";
        hash = "sha256-pzflh53PpXbNNNOlgzSuhOfnE1HBO0tEKZrhe8swDBw=";
      })
      (mkPinnedExtension {
        publisher = "tamasfe";
        name = "even-better-toml";
        version = "0.21.2";
        hash = "sha256-IbjWavQoXu4x4hpEkvkhqzbf/NhZpn8RFdKTAnRlCAg=";
      })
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
      (mkPinnedExtension {
        publisher = "golang";
        name = "go";
        version = "0.58.0";
        hash = "sha256-vGONEYBB/pHCtDfHvEeK2snhuVJUkKs5dw9L8Q9Yp40=";
      })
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
      (mkPinnedExtension {
        publisher = "ms-python";
        name = "python";
        version = "2026.10.0";
        hash = "sha256-moTecxtiLuRA4L2XmWX2p1d6+ki+psPUJX2IZe/HR4A=";
        arch = "linux-x64";
      })
      (mkPinnedExtension {
        publisher = "charliermarsh";
        name = "ruff";
        version = "2026.98.0";
        hash = "sha256-hSal8N1kuh1/a7huM7iecF/fe8oyMVCaRaf2DMBM3W0=";
        arch = "linux-x64";
      })
    ];
    settings = { };
  };

  javaLayer = {
    extensions = [
      (mkPinnedExtension {
        publisher = "redhat";
        name = "java";
        version = "1.58.0";
        hash = "sha256-0BGO8WfVmDQ4CLzPPqVOJI0qGrKX3ALgCybn6+ydDMQ=";
      })
    ];
    settings = { };
  };

  bazelLayer = {
    extensions = [
      (mkPinnedExtension {
        publisher = "bazelbuild";
        name = "vscode-bazel";
        version = "0.15.1";
        hash = "sha256-mV79c8jq8xU+Yesv7VH1xJQevORvLyYDYPPhTc6tmlI=";
      })
    ];
    settings = {
      "protoc"."options" = [ "--proto_path=\${workspaceRoot}/proto" ];
      "bazel.buildifierExecutable" = lib.getExe' pkgs.bazel-buildtools "buildifier";
    };
  };

  terraformLayer = {
    extensions = [
      (mkPinnedExtension {
        publisher = "hashicorp";
        name = "terraform";
        version = "2.40.0";
        hash = "sha256-PXcKAo8YgF3f5If0uNNMEm6nmFQ+7w0IKx6qBmyZA8w=";
      })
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
