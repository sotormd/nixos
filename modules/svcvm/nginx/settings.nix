{
  config,
  pkgs,
  lib,
  ...
}:

let
  inherit (config.svcfg) nginx;
  inherit (config.svcfg.nginx.locations)
    searxng
    vaultwarden
    i2pd
    qbt
    jellyfin
    step-ca
    ;
  o = lib.optional;
in
{
  services.nginx = {

    # enable the nginx reverse proxy and web server
    enable = true;

    # recommended settings
    recommendedGzipSettings = true;
    recommendedOptimisation = true;
    recommendedTlsSettings = true;
    recommendedProxySettings = true;

    # logging
    appendHttpConfig = ''
      error_log syslog:server=unix:/dev/log;
      access_log syslog:server=unix:/dev/log combined;
    '';

    # address
    virtualHosts =
      lib.genAttrs
        (lib.flatten [
          nginx.domain
          (o searxng.enable "searxng.${nginx.domain}")
          (o vaultwarden.enable "vaultwarden.${nginx.domain}")
          (o i2pd.enable "i2pd.${nginx.domain}")
          (o qbt.enable "qbt.${nginx.domain}")
          (o qbt.enable "torrents.${nginx.domain}")
          (o jellyfin.enable "jellyfin.${nginx.domain}")
          (o jellyfin.enable "media.${nginx.domain}")
          (o step-ca.enable "ca.${nginx.domain}")
        ])
        (_: {
          useACMEHost = nginx.domain;
          onlySSL = true;
          listen = [
            {
              inherit (nginx) addr port;
              ssl = true;
            }
          ];
        });

  };

  # start after appropriate indicators
  systemd.services.nginx = {
    wants = config.svcready.units;
    after = config.svcready.units;
  };
  svcready = {
    interface.enable = true;
    internet.enable = true;
    resolve.enable = true;
  };

  # ensure appropriate permissions on data directories
  systemd.services.fix-nginx-perms = {
    wantedBy = [ "multi-user.target" ];
    after = [
      "var-lib-acme.mount"
      "srv-static.mount"
    ];
    before = [ "nginx.service" ];
    path = [
      pkgs.coreutils
      pkgs.findutils
    ];
    serviceConfig.Type = "oneshot";
    script = ''
      mkdir -p /var/lib/acme
      find /var/lib/acme -type d -exec chmod 750 {} +
      find /var/lib/acme -type f -exec chmod 640 {} +
      chown -R acme:acme /var/lib/acme
      mkdir -p /srv/static
      find /srv/static -type d -exec chmod 755 {} +
      find /srv/static -type f -exec chmod 644 {} +
      chown -R root:root /srv/static
    '';
  };

  # ensure appropriate uid/gid
  users = {
    users = {
      nginx.extraGroups = [
        "acme"
        "qbt-torrents"
        "jellyfin-media"
      ];
      acme = {
        uid = nginx.ids.acme;
        group = "acme";
      };
    };
    groups = {
      acme = {
        gid = nginx.ids.acme;
      };
      qbt-torrents = {
        gid = nginx.ids.qbt;
      };
      jellyfin-media = {
        gid = nginx.ids.jellyfin;
      };
    };
  };
}
