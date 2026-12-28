{
  substrate.packages.ge-proton-lor =
    { pkgs, ... }:
    let
      pins = import ../lib/pins.nix;
      tarball = pkgs.fetchurl {
        inherit (pins.ge-proton-lor) url hash;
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
