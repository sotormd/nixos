{
  config,
  pkgs,
  lib,
  ...
}:

let
  inherit (config.svcfg) bind9;
in
{
  services.bind = {
    enable = true;

    listenOn = lib.mkForce [ bind9.address ];
    listenOnIpv6 = lib.mkForce [ ];
    listenOnPort = bind9.port;
    ipv4Only = true;

    extraOptions = ''
      recursion no;
    '';
  };

  # start after appropriate indicators
  svcready = {
    interface.enable = true;
  };
  systemd.services.bind = {
    wants = config.svcready.units;
    after = config.svcready.units;
  };

  # ensure appropriate permissions on data directories
  systemd.services.fix-bind9-perms = {
    wantedBy = [ "multi-user.target" ];
    after = [ "var-lib-bind.mount" ];
    before = [ "bind.service" ];
    requiredBy = [ "bind.service" ];
    path = [
      pkgs.coreutils
      pkgs.findutils
    ];
    serviceConfig.Type = "oneshot";
    script = ''
      mkdir -p /var/lib/bind
      find /var/lib/bind -type d -exec chmod 700 {} +
      find /var/lib/bind -type f -exec chmod 600 {} +
      chown -R named:named /var/lib/bind
    '';
  };

  # ensure appropriate uid/gid
  users.users.named = {
    uid = lib.mkForce bind9.id;
    group = "named";
    isSystemUser = true;
  };
  users.groups.named.gid = lib.mkForce bind9.id;
}
