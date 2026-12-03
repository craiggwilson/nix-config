{ inputs, ... }:
{
  config.substrate.modules.hardware.models.dell-pro-max-gb10 = {
    tags = [ "hardware:dell-pro-max-gb10" ];

    nixos =
      { ... }:
      {
        imports = [
          inputs.dgx-spark.nixosModules.dgx-spark
        ];

        hardware.dgx-spark = {
          enable = true;
          # Keep the NVIDIA kernel: it is the supported path for Ethernet and
          # full GB10 GPU support. Revisit this only after testing the box.
          useNvidiaKernel = true;
        };

        # The pinned NVIDIA kernel predates this upstream fix; current glibc
        # ARM64 headers need these types when the kernel builds resolve_btfids.
        boot.kernelPatches = [
          {
            name = "tools-add-128-bit-integer-types-for-aarch64";
            patch = ./tools-128bit-types.patch;
          }
        ];
      };
  };
}
