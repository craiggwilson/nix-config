{
  config.substrate.modules.programs.steam = {
    tags = [
      "desktop"
      "profile:gaming"
    ];

    nixos = {
      programs.steam = {
        enable = true;
        remotePlay.openFirewall = true;
        dedicatedServer.openFirewall = true;
      };
    };

    homeManager =
      { pkgs, ... }:
      {
        # Legends of Runeterra needs the LoR2-patched GE-Proton runner; Steam only
        # sees tools dropped into compatibilitytools.d, so link the package there.
        home.file.".local/share/Steam/compatibilitytools.d/GE-Proton9-27-LoR2".source =
          pkgs.hdwlinux.ge-proton-lor;
      };
  };
}
