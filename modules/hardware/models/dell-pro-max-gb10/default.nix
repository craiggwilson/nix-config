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
          # Sustained GPU loads can overheat the box until the EC cuts power
          # with no warning, below the kernel's thermal trip (crash loop
          # observed 2026-12-04/05). The GB10 has no power-limit lever, so
          # the clock cap is the only heat management there is; a heat-soaked
          # GPU throttles to about this clock anyway. Drop to 2200 if a cut
          # ever recurs.
          gpuClockCap = 2300;
        };

        # The __u128 tools patch needed for aarch64 kernel builds is carried
        # by the dgx-spark module itself (fetchpatch of torvalds/linux@10a47fb6).
      };
  };
}
