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
    vcpu
    mem
    ;

  jellyfin = {
    svcvm = {
      network = {
        iface = ifaces.jellyfin;
        gateway = gateways.jellyfin;
        address = addresses.jellyfin;
        vsock = vsocks.jellyfin;
        resolver = gateways.jellyfin;
      };
      tmpfiles = [
        "d /var/lib/jellyfin 700 ${toString ids.jellyfin} ${toString ids.jellyfin} -"
        "d /var/cache/jellyfin 700 ${toString ids.jellyfin} ${toString ids.jellyfin} -"
        "d /srv/media 750 ${toString ids.jellyfin} ${toString ids.jellyfin} -"
      ];
      secrets = { };
      vm = {
        name = "jellyfin";
        modules = [
          ./options.nix
          ./settings.nix
        ];
        shares = lib.flatten [
          {
            tag = "jellyfin-data";
            source = "/var/lib/jellyfin";
            mountPoint = "/var/lib/jellyfin";
          }
          {
            tag = "jellyfin-cache";
            source = "/var/cache/jellyfin";
            mountPoint = "/var/cache/jellyfin";
          }
          {
            tag = "jellyfin-media";
            source = "/srv/media";
            mountPoint = "/srv/media";
          }
          (lib.optional config.vars.services.qbt.enable {
            tag = "qbt-torrents";
            source = "/srv/torrents";
            mountPoint = "/srv/torrents";
            readOnly = true;
          })
        ];
        creds = { };
        vcpu = vcpu.jellyfin;
        mem = mem.jellyfin;
      };
      debug = config.vars.services.jellyfin.debug;
    };
    svcfg.jellyfin = {
      id = ids.jellyfin;
      qbt-id = ids.qbt;
      address = addresses.jellyfin;
      port = ports.jellyfin.web-interface;
    };
  };

in
lib.mkIf config.vars.services.jellyfin.enable (
  lib.mksvcvm {
    inherit (jellyfin) svcvm svcfg;
    inherit
      inputs
      self
      pkgs
      lib
      ;
  }
)
