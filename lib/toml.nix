# Renders the flat, scalar-only TOML tables the inference servers read.
#
# shortcut: nested tables would need a real TOML serializer; every table
# ninfer-serve takes here is one level of key/value, so this stays honest.
# Upgrade to a real serializer if a server ever needs nesting.
{ lib }:
rec {
  renderTomlValue =
    value:
    if builtins.isBool value then
      (if value then "true" else "false")
    else if builtins.isString value then
      "\"${value}\""
    else
      toString value;

  renderTomlTable =
    name: entries:
    "[${name}]\n"
    + lib.concatStringsSep "\n" (
      lib.mapAttrsToList (key: value: "${key} = ${renderTomlValue value}") entries
    );
}
