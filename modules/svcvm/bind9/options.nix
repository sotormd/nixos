{ lib, ... }:

with lib;
{
  options.svcfg.bind9 = {
    id = mkOption { type = types.int; };
    address = mkOption { type = types.str; };
    port = mkOption { type = types.port; };
    ns1 = mkOption { type = types.str; };
    home-arpa-zones = mkOption { type = types.attrs; };
  };
}
