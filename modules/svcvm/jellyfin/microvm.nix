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

  inherit (config.vars.services.jellyfin) enable;

  inherit (config.vars.services.jellyfin.vm) debug vcpu mem;

  inherit (config.vars.services) qbt;

  jellyfin = {
    svcvm = {
      network = {
        iface = ifaces.jellyfin;
        gateway = gateways.jellyfin;
        address = addresses.jellyfin;
        vsock = vsocks.jellyfin;
        resolver = gateways.jellyfin;
        certificates = [ ];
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
          (lib.optional qbt.enable {
            tag = "qbt-torrents";
            source = "/srv/torrents";
            mountPoint = "/srv/torrents";
            readOnly = true;
          })
        ];
        creds = { };
        inherit vcpu mem;
      };
      inherit debug;
    };
    svcfg.jellyfin = {
      id = ids.jellyfin;
      qbt-id = ids.qbt;
      address = addresses.jellyfin;
      port = ports.jellyfin.web-interface;
    };
  };

in
lib.mkIf enable (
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
