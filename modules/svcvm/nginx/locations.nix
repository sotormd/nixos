{ config, lib, ... }:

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
in
{
  services.nginx.virtualHosts = {

    "static.${nginx.domain}".locations."/" = {
      alias = "/srv/static/";
    };

    "searxng.${nginx.domain}".locations."/" = lib.mkIf searxng.enable {
      proxyPass = "http://${searxng.address}:${toString searxng.port}";
      extraConfig = ''
        allow ${searxng.allow};
        deny all;
      '';
    };

    "vaultwarden.${nginx.domain}".locations."/" = lib.mkIf vaultwarden.enable {
      proxyPass = "http://${vaultwarden.address}:${toString vaultwarden.port}";
      extraConfig = ''
        allow ${vaultwarden.allow};
        deny all;

        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
      '';
    };

    "i2pd.${nginx.domain}".locations."/" = lib.mkIf i2pd.enable {
      proxyPass = "http://${i2pd.address}:${toString i2pd.port}";
      extraConfig = ''
        allow ${i2pd.allow};
        deny all;

        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
      '';
    };

    "qbt.${nginx.domain}".locations."/" = lib.mkIf qbt.enable {
      proxyPass = "http://${qbt.address}:${toString qbt.port}";
      extraConfig = ''
        allow ${qbt.allow};
        deny all;

        proxy_set_header Host $proxy_host;
        proxy_set_header X-Forwarded-Host $http_host;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_redirect off;
      '';
    };

    "torrents.${nginx.domain}".locations."/" = lib.mkIf qbt.enable {
      alias = "/srv/torrents/";
      extraConfig = ''
        allow ${qbt.allow};
        deny all;
        autoindex on;
      '';
    };

    "jellyfin.${nginx.domain}".locations."/" = lib.mkIf jellyfin.enable {
      proxyPass = "http://${jellyfin.address}:${toString jellyfin.port}";
      extraConfig = ''
        allow ${jellyfin.allow};
        deny all;
      '';
    };

    "media.${nginx.domain}".locations."/" = lib.mkIf jellyfin.enable {
      alias = "/srv/media/";
      extraConfig = ''
        allow ${jellyfin.allow};
        deny all;
        autoindex on;
      '';
    };

    "ca.${nginx.domain}".locations."/" = lib.mkIf step-ca.enable {
      proxyPass = "https://${step-ca.address}:${toString step-ca.port}";
      extraConfig = ''
        allow ${step-ca.allow};
        deny all;
      '';
    };

  };
}
