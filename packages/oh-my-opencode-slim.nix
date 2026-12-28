{
  substrate.packages.oh-my-opencode-slim =
    { lib, pkgs, ... }:
    let
      pins = import ../lib/pins.nix;
      pname = "oh-my-opencode-slim";
      version = pins.oh-my-opencode-slim.version;

      src = pkgs.fetchFromGitHub {
        inherit (pins.oh-my-opencode-slim)
          owner
          repo
          rev
          hash
          ;
      };

      # The herdr-app keep/place path can leave spawned subagent panes
      # without herdr.space/herdr.tab placement labels; upstream's close
      # gate then refuses to reclaim them forever ("changed ownership"
      # with every logged marker true), so hidden panes pile up for the
      # life of the orchestrator session. Treat pending placement labels
      # as closeable, same as the unkept path. Drop when upstream fixes
      # the gate (still unfixed on master as of 2026-12-12).
      patches = [ ./oh-my-opencode-slim-herdr-close.patch ];

      # Keep the network-dependent installs in a fixed-output derivation. The
      # build needs devDependencies; only production dependencies are shipped.
      deps = pkgs.stdenvNoCC.mkDerivation {
        pname = "${pname}-deps";
        inherit version src;

        nativeBuildInputs = [ pkgs.bun ];

        dontConfigure = true;
        dontFixup = true;

        buildPhase = ''
          runHook preBuild
          export HOME="$TMPDIR"
          export BUN_INSTALL_CACHE_DIR="$TMPDIR/bun-cache"
          bun install --frozen-lockfile --ignore-scripts --backend=copyfile
          mv node_modules "$TMPDIR/build-node_modules"
          bun install --frozen-lockfile --production --ignore-scripts --backend=copyfile
          runHook postBuild
        '';

        installPhase = ''
          runHook preInstall
          mkdir -p "$out"
          cp -R "$TMPDIR/build-node_modules" "$out/build-node_modules"
          cp -R node_modules "$out/node_modules"
          runHook postInstall
        '';

        outputHashMode = "recursive";
        outputHashAlgo = "sha256";
        # Re-pin when the nixpkgs Bun version changes its node_modules layout.
        outputHash = "sha256-JPN4NDPKqsXOaE8z5MuwGjSwhxSS8LDXa43JPVmIfvE=";
      };
    in
    pkgs.stdenvNoCC.mkDerivation {
      inherit
        pname
        version
        src
        patches
        ;

      nativeBuildInputs = [
        pkgs.bun
        pkgs.nodejs
      ];

      dontConfigure = true;
      dontFixup = true;

      buildPhase = ''
        runHook preBuild
        export HOME="$TMPDIR"
        cp -R ${deps}/build-node_modules node_modules
        chmod -R u+w node_modules
        substituteInPlace node_modules/.bin/tsc \
          --replace-fail "/usr/bin/env node" "${pkgs.nodejs}/bin/node"
        bun run build
        runHook postBuild
      '';

      installPhase = ''
        runHook preInstall
        pluginDir=$out/lib/node_modules/oh-my-opencode-slim
        mkdir -p "$pluginDir/src/companion"
        cp -R dist "$pluginDir/dist"
        cp -R src/skills "$pluginDir/src/skills"
        cp src/companion/companion-manifest.json "$pluginDir/src/companion/"
        cp package.json oh-my-opencode-slim.schema.json LICENSE \
          README.md README.zh-CN.md README.ja-JP.md README.ko-KR.md README.fa-IR.md \
          "$pluginDir/"
        cp -R ${deps}/node_modules "$pluginDir/node_modules"
        runHook postInstall
      '';

      passthru = {
        inherit deps;
      };

      meta = {
        description = "Lightweight agent orchestration plugin for OpenCode";
        homepage = "https://github.com/alvinunreal/oh-my-opencode-slim";
        license = lib.licenses.mit;
        platforms = lib.platforms.unix;
      };
    };
}
