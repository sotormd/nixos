{ lib, ... }:

with lib;
{
  options.svcfg.step-ca = {
    id = mkOption { type = types.int; };
    name = mkOption { type = types.str; };
    domain = mkOption { type = types.str; };
    svcvm-domain = mkOption { type = types.str; };
    address = mkOption { type = types.str; };
    port = mkOption { type = types.port; };
    root = mkOption { type = types.path; };
  };
}
