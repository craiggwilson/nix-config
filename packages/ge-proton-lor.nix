{
  substrate.packages.ge-proton-lor =
    { pkgs, ... }:
    let
      tarball = pkgs.fetchurl {
        url = "https://github.com/Maksim-Nikolaev/legends-of-runeterra-linux/releases/download/GE-Proton9-27-LoR2/GE-Proton9-27-LoR2.tar.gz";
        # Community runner that fixes Legends of Runeterra under Riot Client v142+;
        # stock Proton breaks after the Oct 2026 client update.
        hash = "sha256-QKcp+QIgQ9FJaiAuCTR+KT034XbfSADKNkKXkq/8Z8Y=";
      };
    in
    # Use runCommand, not mkDerivation: the standard fixup phases would
    # patchelf/strip the prebuilt Wine binaries and DLLs and break the runner.
    pkgs.runCommand "ge-proton9-27-lor"
      {
        nativeBuildInputs = [
          pkgs.coreutils
          pkgs.gnutar
          pkgs.gzip
        ];
      }
      ''
        mkdir -p "$out"
        # Strip the single top-level dir so compatibilitytool.vdf sits at the tool
        # root, the layout Steam scans for under compatibilitytools.d.
        tar -xzf "${tarball}" --strip-components=1 -C "$out"
      '';
}
