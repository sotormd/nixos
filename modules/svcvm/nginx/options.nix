{ lib, ... }:

with lib;
let
  locationOpts = {
    enable = mkOption { type = types.bool; };
    allow = mkOption { type = types.str; };
    address = mkOption { type = types.str; };
    port = mkOption { type = types.port; };
  };
in
{
  options.svcfg.nginx = {
    ids = {
      acme = mkOption { type = types.int; };
      qbt = mkOption { type = types.int; };
      jellyfin = mkOption { type = types.int; };
    };
    addr = mkOption { type = types.str; };
    port = mkOption { type = types.port; };
    domain = mkOption { type = types.str; };
    acme = {
      email = mkOption { type = types.str; };
      ca = mkOption { type = types.str; };
      ns = mkOption { type = types.str; };
    };
    locations = {
      searxng = locationOpts;
      vaultwarden = locationOpts;
      i2pd = locationOpts;
      qbt = locationOpts;
      jellyfin = locationOpts;
      step-ca = locationOpts;
    };
  };
}
