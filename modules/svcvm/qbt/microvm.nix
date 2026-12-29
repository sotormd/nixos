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

  inherit (config.vars.services.qbt) enable;

  inherit (config.vars.services.qbt.config) i2p;

  inherit (config.vars.services.qbt.vm) debug vcpu mem;

  inherit (config.vars.network.resolver) home-arpa;

  qbt = {
    svcvm = {
      network = {
        iface = ifaces.qbt;
        gateway = gateways.qbt;
        address = addresses.qbt;
        vsock = vsocks.qbt;
        resolver = home-arpa;
        certificates = [ ];
      };
      tmpfiles = [
        "d /var/lib/qbt 700 ${toString ids.qbt} ${toString ids.qbt} -"
        "d /srv/torrents 750 ${toString ids.qbt} ${toString ids.qbt} -"
      ];
      secrets = { };
      vm = {
        name = "qbt";
        modules = [
          ./options.nix
          ./service.nix
        ];
        shares = [
          {
            tag = "qbt-data";
            source = "/var/lib/qbt";
            mountPoint = "/var/lib/qbt";
          }
          {
            tag = "qbt-torrents";
            source = "/srv/torrents";
            mountPoint = "/srv/torrents";
          }
        ];
        creds = { };
        inherit vcpu mem;
      };
      inherit debug;
    };
    svcfg.qbt = {
      id = ids.qbt;
      address = addresses.qbt;
      port = ports.qbt.web-ui;
      i2p = {
        address = i2p;
        sam-port = ports.i2pd.sam;
        http-proxy-port = ports.i2pd.http-proxy;
      };
    };
  };

in
lib.mkIf enable (
  lib.mksvcvm {
    inherit (qbt) svcvm svcfg;
    inherit
      inputs
      self
      pkgs
      lib
      ;
  }
)
