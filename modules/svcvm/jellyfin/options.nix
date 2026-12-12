{ lib, ... }:

with lib;
{
  options.svcfg.jellyfin = {
    id = mkOption { type = types.int; };
    qbt-id = mkOption { type = types.int; };
    address = mkOption { type = types.str; };
    port = mkOption { type = types.port; };
  };
}
