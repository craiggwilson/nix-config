{
  substrate.packages.cast-helper =
    { lib, pkgs, ... }:
    let
      pins = import ../lib/pins.nix;
    in
    pkgs.buildGoModule {
      pname = "cast-helper";
      version = pins.cast-helper.version;

      src = pkgs.fetchFromGitHub {
        inherit (pins.cast-helper)
          owner
          repo
          rev
          hash
          ;
      };

      vendorHash = "sha256-JdnJBwV2DHo/1EZ5v6bxC1JK/5PUIZeRmjroMnZrQoQ=";

      patches = [ ./cast-helper-airplay-audio.patch ];

      nativeBuildInputs = [ pkgs.makeWrapper ];

      buildPhase = ''
        runHook preBuild
        CGO_ENABLED=0 go build -o cast-helper .
        runHook postBuild
      '';

      installPhase = ''
        runHook preInstall
        install -Dm755 cast-helper $out/bin/cast-helper
        runHook postInstall
      '';

      postInstall = ''
        wrapProgram $out/bin/cast-helper \
          --prefix LD_LIBRARY_PATH : ${
            lib.makeLibraryPath [
              pkgs.gst_all_1.gstreamer.out
              pkgs.gst_all_1.gst-plugins-base
              pkgs.gst_all_1.gst-plugins-good
              pkgs.gst_all_1.gst-plugins-bad
              pkgs.gst_all_1.gst-libav
              pkgs.pipewire
            ]
          } \
          --set GST_PLUGIN_SYSTEM_PATH_1_0 ${
            lib.makeSearchPath "lib/gstreamer-1.0" [
              pkgs.gst_all_1.gstreamer.out
              pkgs.gst_all_1.gst-plugins-base
              pkgs.gst_all_1.gst-plugins-good
              pkgs.gst_all_1.gst-plugins-bad
              pkgs.gst_all_1.gst-libav
              pkgs.pipewire
            ]
          }
      '';

      meta = {
        description = "Standalone Cast helper for Dux Shell and other applications";
        homepage = "https://github.com/Conava/dux-cast";
        license = pkgs.lib.licenses.mit;
        mainProgram = "cast-helper";
        platforms = pkgs.lib.platforms.linux;
      };
    };
}
