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
    domains
    gateways
    ifaces
    vsocks
    ids
    ;

  inherit (config.vars.services.i2pd) enable;

  inherit (config.vars.services.i2pd.vm) debug vcpu mem;

  inherit (config.vars.device) hostName;

  i2pd = {
    svcvm = {
      network = {
        iface = ifaces.i2pd;
        gateway = gateways.i2pd;
        address = addresses.i2pd;
        vsock = vsocks.i2pd;
        resolver = "127.0.0.1";
        certificates = [ ];
      };
      tmpfiles = [
        "d /var/lib/i2pd 700 ${toString ids.i2pd} ${toString ids.i2pd} -"
      ];
      secrets = { };
      vm = {
        name = "i2pd";
        modules = [
          ./options.nix
          ./service.nix
        ];
        shares = [
          {
            tag = "i2pd-data";
            source = "/var/lib/i2pd";
            mountPoint = "/var/lib/i2pd";
          }
        ];
        creds = { };
        inherit vcpu mem;
      };
      inherit debug;
    };
    svcfg.i2pd =
      let
        inherit (config.vars.services) nginx;
      in
      {
        id = ids.i2pd;
        sam = {
          address = addresses.i2pd;
          port = ports.i2pd.sam;
        };
        http-proxy = {
          address = addresses.i2pd;
          port = ports.i2pd.http-proxy;
        };
        web-console = {
          address = addresses.i2pd;
          port = ports.i2pd.web-console;
          hostname = "${domains.prefixes.i2pd}.${domains.mkNginxDomain hostName}";
        };
      };
  };

in
lib.mkIf enable (
  lib.mksvcvm {
    inherit (i2pd) svcvm svcfg;
    inherit
      inputs
      self
      pkgs
      lib
      ;
  }
)
