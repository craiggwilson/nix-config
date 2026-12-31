# Options for the opencode-keycloak-auth plugin: the Linux Home Manager
# module (modules/programs/opencode/default.nix) and the Windows bundle
# (packages/opencode-windows.nix) both read this, so a realm, client, or
# port change reaches both.
{
  callbackPort = 52818;
  clientId = "opencode";
  issuer = "https://auth.wilsonfamilyhq.com/realms/wilsonfamilyhq.com";
  offlineAccess = true;
  providerId = "wilsonfamilyhq";
  redirectPath = "/callback";
  scopes = "openid profile email offline_access";
}
