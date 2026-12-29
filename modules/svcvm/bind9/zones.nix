{
  config,
  pkgs,
  lib,
  ...
}:

let
  inherit (config.svcfg) bind9;

  acmeChallengeNames = lib.unique (
    map (name: "_acme-challenge.${lib.removePrefix "*." name}.") (
      builtins.attrNames bind9.home-arpa-zones
    )
  );
  acmeUpdatePolicy = lib.concatMapStringsSep "\n" (
    name: "grant acme. name ${name} TXT;"
  ) acmeChallengeNames;

  mkZone =
    name: records:
    pkgs.writeText "${name}.zone" ''
      $TTL 3600
      @ IN SOA ns1.${name}. admin.${name}. (
        0
        3600
        900
        604800
        3600
      )
      @ IN NS ns1.${name}.
      ns1 IN A ${bind9.ns1}
      ${lib.concatStringsSep "\n" (
        lib.mapAttrsToList (hostname: address: "${hostname}. IN A ${address}") records
      )}
    '';

  home-arpa = mkZone "home.arpa" bind9.home-arpa-zones;
in
{
  services.bind.zones = {
    "home.arpa" = {
      master = true;
      file = "/var/lib/bind/home.arpa.zone";
      extraConfig = ''
        update-policy {
          ${acmeUpdatePolicy}
        };
      '';
    };
  };

  # we cannot use immutable files from the store
  # because bind9 needs to write to them during
  # ACME challenges
  systemd.services.bind-zones-setup = {
    enable = true;
    wantedBy = [ "multi-user.target" ];
    after = [ "fix-bind9-perms.service" ];
    before = [ "bind.service" ];
    path = [ pkgs.coreutils ];
    serviceConfig.Type = "oneshot";
    script = ''
      install -o named -g named -m 0600 ${home-arpa} /var/lib/bind/home.arpa.zone
      rm -f /var/lib/bind/*.jnl
    '';
  };

  # /var/lib/bind/home.arpa.zone
  # do not exist in the nix sandbox
  # so checks always fail
  services.bind.checkConfig = false;
}
