{
  substrate.packages.doubletake =
    { pkgs, ... }:
    let
      pins = import ../lib/pins.nix;
    in
    pkgs.buildGoModule {
      pname = "doubletake";
      version = pins.doubletake.version;

      src = pkgs.fetchFromGitHub {
        inherit (pins.doubletake)
          owner
          repo
          rev
          hash
          ;
      };

      nativeBuildInputs = [
        pkgs.gnumake
        pkgs.pkg-config
        pkgs.fdk_aac.dev
        pkgs.gst_all_1.gstreamer.dev
        pkgs.gst_all_1.gst-plugins-base.dev
      ];

      buildInputs = [
        pkgs.gst_all_1.gstreamer
        pkgs.gst_all_1.gst-plugins-base
        pkgs.fdk_aac
      ];

      vendorHash = "sha256-XOUpy/2uNOSMgAmxc7ZcjXWKn90Owswm+buAoZSaE54=";

      buildPhase = "make";

      installPhase = ''
        install -Dm755 bin/doubletake $out/bin/doubletake
      '';

      postInstall = ''
        wrapProgram $out/bin/doubletake \
          --prefix LD_LIBRARY_PATH : ${
            pkgs.lib.makeLibraryPath [
              pkgs.gst_all_1.gstreamer.out
              pkgs.gst_all_1.gst-plugins-base
              pkgs.fdk_aac
            ]
          } \
          --set GST_PLUGIN_SYSTEM_PATH_1_0 ${
            pkgs.lib.makeSearchPath "lib/gstreamer-1.0" [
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
        description = "AirPlay screen mirroring sender for Linux";
        homepage = "https://github.com/omarroth/doubletake";
        license = pkgs.lib.licenses.lgpl3Only;
        mainProgram = "doubletake";
        platforms = pkgs.lib.platforms.linux;
      };
    };
}
