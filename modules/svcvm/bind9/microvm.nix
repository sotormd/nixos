{
  inputs,
  self,
  config,
  pkgs,
  lib,
  ...
}:

let
  inherit (lib)
    ports
    addresses
    gateways
    ifaces
    vsocks
    ids
    ;

  inherit (config.vars.services.bind9) enable;

  inherit (config.vars.services.bind9.config) home-arpa-zones;

  inherit (config.vars.services.bind9.vm) debug vcpu mem;

  inherit (config.vars.network) wireguard;

  bind9 = {
    svcvm = {
      network = {
        iface = ifaces.bind9;
        gateway = gateways.bind9;
        address = addresses.bind9;
        vsock = vsocks.bind9;
        resolver = "127.0.0.1";
        certificates = [ ];
      };
      tmpfiles = [ ];
      secrets = { };
      vm = {
        name = "bind9";
        modules = [
          ./acme.nix
          ./options.nix
          ./settings.nix
          ./zones.nix
        ];
        shares = [ ];
        creds = {
          bind9 = config.sops.secrets.bind9.path;
        };
        inherit vcpu mem;
      };
      inherit debug;
    };
    svcfg.bind9 = {
      id = ids.bind9;
      address = addresses.bind9;
      port = ports.bind9.dns;
      ns1 = wireguard.address;
      inherit home-arpa-zones;
    };
  };

in
lib.mkIf enable (
  lib.mksvcvm {
    inherit (bind9) svcvm svcfg;
    inherit
      inputs
      self
      pkgs
      lib
      ;
  }
)
