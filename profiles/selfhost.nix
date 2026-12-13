{ self, ... }:

let
  inherit (self.nixosModules.modules) svcvm;
in
{
  imports = [
    svcvm.i2pd
    svcvm.jellyfin
    svcvm.nginx
    svcvm.qbt
    svcvm.searxng
    svcvm.vaultwarden
  ];
}
