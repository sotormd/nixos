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

  inherit (config.vars.services.nginx) enable;

  inherit (config.vars.services.nginx.config) domain;

  inherit (config.vars.services.nginx.config.acme) email ca ns;

  inherit (config.vars.services.nginx.vm) debug vcpu mem;

  inherit (config.vars.services)
    searxng
    vaultwarden
    i2pd
    qbt
    jellyfin
    step-ca
    ;

  inherit (config.vars.network) certificates;

  nginx = {
    svcvm = {
      network = {
        iface = ifaces.nginx;
        gateway = gateways.nginx;
        address = addresses.nginx;
        vsock = vsocks.nginx;
        resolver = gateways.nginx;
        certificates = certificates ++ lib.optional step-ca.enable step-ca.config.root;
      };
      tmpfiles = [
        "d /var/lib/acme 750 ${toString ids.acme} ${toString ids.acme} -"
        "d /srv/static 755 root root -"
      ];
      secrets = {
        bind9 = {
          owner = "svcvm";
          group = "kvm";
        };
      };
      vm = {
        name = "nginx";
        modules = [
          ./acme.nix
          ./home.nix
          ./locations.nix
          ./options.nix
          ./settings.nix
        ];
        shares = lib.flatten [
          {
            tag = "acme-data";
            source = "/var/lib/acme";
            mountPoint = "/var/lib/acme";
          }
          {
            tag = "static-data";
            source = "/srv/static";
            mountPoint = "/srv/static";
          }
          (lib.optional qbt.enable {
            tag = "qbt-torrents";
            source = "/srv/torrents";
            mountPoint = "/srv/torrents";
            readOnly = true;
          })
          (lib.optional jellyfin.enable {
            tag = "jellyfin-media";
            source = "/srv/media";
            mountPoint = "/srv/media";
            readOnly = true;
          })
        ];
        creds = {
          bind9 = config.sops.secrets.bind9.path;
        };
        inherit vcpu mem;
      };
      inherit debug;
    };
    svcfg.nginx = {
      inherit domain;
      ids = { inherit (ids) acme qbt jellyfin; };
      addr = addresses.nginx;
      port = ports.nginx.https;
      acme = { inherit email ca ns; };
      locations = {
        searxng = {
          inherit (searxng) enable allow;
          address = addresses.searxng;
          port = ports.searxng.search-engine;
        };
        vaultwarden = {
          inherit (vaultwarden) enable allow;
          address = addresses.vaultwarden;
          port = ports.vaultwarden.web-vault;
        };
        i2pd = {
          inherit (i2pd) enable allow;
          address = addresses.i2pd;
          port = ports.i2pd.web-console;
        };
        qbt = {
          inherit (qbt) enable allow;
          address = addresses.qbt;
          port = ports.qbt.web-ui;
        };
        jellyfin = {
          inherit (jellyfin) enable allow;
          address = addresses.jellyfin;
          port = ports.jellyfin.web-interface;
        };
        step-ca = {
          inherit (step-ca) enable allow;
          address = addresses.step-ca;
          port = ports.step-ca.https;
        };
      };
    };
  };

in
lib.mkIf enable (
  lib.mksvcvm {
    inherit (nginx) svcvm svcfg;
    inherit
      inputs
      self
      pkgs
      lib
      ;
  }
)
