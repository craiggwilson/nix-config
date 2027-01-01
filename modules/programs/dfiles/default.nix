{
  config.substrate.modules.programs.dfiles = {
    tags = [ "desktop" ];

    # Dux Files, the Dux Labs file manager, as the global file manager.
    # Replaces Nautilus for every compositor and shell; the upstream
    # home-manager module installs the app, its desktop entry, and the
    # FileManager1 D-Bus activation.
    homeManager =
      { config, lib, ... }:
      {
        programs.dux-files = {
          enable = true;
          # Register the dfiles backend with xdg-desktop-portal. The
          # FileChooser preference itself is set per compositor in
          # xdg.portal.config, where the other backends are pinned.
          portal.enable = true;
        };

        hdwlinux.desktop.apps.fileManager = lib.mkDefault {
          package = config.programs.dux-files.package;
          desktopName = "dev.duxlabs.files.desktop";
        };
      };
  };
}
