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

        # Materialize credentials at execution time rather than persisting them.
        gws = wrap.package {
          package = gwsSrc.packages.${pkgs.stdenv.hostPlatform.system}.gws;
          secrets.scope = "gws";
        };

        # gdmd shells out to `gws` for every Google API call, so reuse the
        # credentials-materializing wrapper above instead of the plain nixpkgs
        # gws its own package would bundle by default.
        gdmd = inputs.gdmd.packages.${pkgs.stdenv.hostPlatform.system}.gdmd.override {
          inherit gws;
        };
      in
      {
        home.packages = [
          gws
          gdmd
        ];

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
          gdmd = "${inputs.gdmd}/skills/gdmd";
        };
      };
  };
}
