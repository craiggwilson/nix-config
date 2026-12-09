{
  config.substrate.modules.programs.gws = {
    tags = [ "profile:ai" ];

    homeManager =
      {
        pkgs,
        inputs,
        wrap,
        ...
      }:
      let
        gwsSrc = inputs.googleworkspace-cli;
        python = pkgs.python3.withPackages (ps: [
          ps.markdown-it-py
          ps.mdit-py-plugins
          ps.pyyaml
        ]);

        # Materialize credentials at execution time rather than persisting them.
        gws = wrap.package {
          package = gwsSrc.packages.${pkgs.stdenv.hostPlatform.system}.gws;
          secrets.scope = "gws";
        };
      in
      {
        home.packages = [ gws ];

        secretspec.entries.GOOGLE_WORKSPACE_CLI_CREDENTIALS_FILE = {
          description = "Google Workspace CLI OAuth user credentials (JSON with refresh token).";
          asPath = true;
          ref = {
            vault = "Work";
            item = "Google - Work";
            field = "gws_credentials";
          };
        };

        secretspec.scopes.gws.secrets = [ "GOOGLE_WORKSPACE_CLI_CREDENTIALS_FILE" ];

        hdwlinux.ai.clients.skills = {
          gws-shared = "${gwsSrc}/skills/gws-shared";
          gws-drive = "${gwsSrc}/skills/gws-drive";
          gws-drive-upload = "${gwsSrc}/skills/gws-drive-upload";
          gws-docs = "${gwsSrc}/skills/gws-docs";
          gws-docs-write = "${gwsSrc}/skills/gws-docs-write";
          gws-sheets = "${gwsSrc}/skills/gws-sheets";
          gws-sheets-read = "${gwsSrc}/skills/gws-sheets-read";
          gws-sheets-append = "${gwsSrc}/skills/gws-sheets-append";
          gws-docs-markdown = toString (
            pkgs.runCommand "gws-docs-markdown-skill" { } ''
              mkdir -p $out/bin
              cp -r ${./skill-gws-docs-markdown}/* $out/

              cat > $out/bin/md2gdoc <<WRAPPER
              #!${pkgs.bash}/bin/bash
              exec ${python}/bin/python3 $out/md2gdoc.py "\$@"
              WRAPPER
              chmod +x $out/bin/md2gdoc
              ${pkgs.gnused}/bin/sed -i "s|\$MD2GDOC|$out/bin/md2gdoc|g" $out/SKILL.md
            ''
          );
        };
      };
  };
}
