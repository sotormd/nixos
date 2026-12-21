{ self, ... }:

let
  inherit (self.nixosModules.modules) svcvm;
in
{
  imports = [
    svcvm.bind9
    svcvm.i2pd
    svcvm.jellyfin
    svcvm.nginx
    svcvm.qbt
    svcvm.searxng
    svcvm.step-ca
    svcvm.vaultwarden
  ];
}
