{
  config,
  pkgs,
  lib,
  ...
}:

let
  inherit (config.svcfg) jellyfin;
in
{
  services.jellyfin.enable = true;

  # we handle firewall separately
  services.jellyfin.openFirewall = false;

  # start after appropriate indicators
  svcready = {
    interface.enable = true;
    internet.enable = true;
    resolve.enable = true;
  };
  systemd.services.jellyfin = {
    wants = config.svcready.units;
    after = config.svcready.units;
  };

  # ensure appropriate permissions on data directories
  systemd.services.fix-jellyfin-perms = {
    wantedBy = [ "multi-user.target" ];
    after = [
      "var-lib-jellyfin.mount"
      "srv-media.mount"
    ];
    before = [ "jellyfin-setup.service" ];
    path = [
      pkgs.coreutils
      pkgs.findutils
    ];
    serviceConfig.Type = "oneshot";
    script = ''
      mkdir -p /var/lib/jellyfin
      find /var/lib/jellyfin -type d -exec chmod 700 {} +
      find /var/lib/jellyfin -type f -exec chmod 600 {} +
      chown -R jellyfin:jellyfin /var/lib/jellyfin

      mkdir -p /var/cache/jellyfin
      find /var/cache/jellyfin -type d -exec chmod 700 {} +
      find /var/cache/jellyfin -type f -exec chmod 600 {} +
      chown -R jellyfin:jellyfin /var/cache/jellyfin

      mkdir -p /srv/media
      find /srv/media -type d -exec chmod 750 {} +
      find /srv/media -type f -exec chmod 640 {} +
      chown -R jellyfin:jellyfin /srv/media
    '';
  };

  # ensure appropriate uid/gid
  users.users.jellyfin = {
    uid = lib.mkForce jellyfin.id;
    group = "jellyfin";
    extraGroups = [ "qbt-torrents" ];
    isSystemUser = true;
  };
  users.groups = {
    jellyfin.gid = lib.mkForce jellyfin.id;
    qbt-torrents.gid = lib.mkForce jellyfin.qbt-id;
  };

  # jellyfin configuration setup
  systemd.services.jellyfin-setup = {
    enable = true;
    before = [ "jellyfin.service" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = pkgs.writeShellScript "jellyfin-setup" ''
            mkdir -p "/var/lib/jellyfin/config"
            cat > '/var/lib/jellyfin/config/network.xml' <<EOF
        <?xml version="1.0" encoding="utf-8"?>
        <NetworkConfiguration xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xmlns:xsd="http://www.w3.org/2001/XMLSchema">
          <BaseUrl>/jellyfin</BaseUrl>
          <EnableHttps>false</EnableHttps>
          <RequireHttps>false</RequireHttps>
          <InternalHttpPort>${toString jellyfin.port}</InternalHttpPort>
          <InternalHttpsPort>8920</InternalHttpsPort>
          <PublicHttpPort>${toString jellyfin.port}</PublicHttpPort>
          <PublicHttpsPort>8920</PublicHttpsPort>
          <AutoDiscovery>false</AutoDiscovery>
          <EnableUPnP>false</EnableUPnP>
          <EnableIPv4>true</EnableIPv4>
          <EnableIPv6>false</EnableIPv6>
          <EnableRemoteAccess>false</EnableRemoteAccess>
          <LocalNetworkSubnets />
          <LocalNetworkAddresses>
            <string>${jellyfin.address}</string>
          </LocalNetworkAddresses>
          <KnownProxies />
          <IgnoreVirtualInterfaces>true</IgnoreVirtualInterfaces>
          <VirtualInterfaceNames>
            <string>veth</string>
          </VirtualInterfaceNames>
          <EnablePublishedServerUriByRequest>false</EnablePublishedServerUriByRequest>
          <PublishedServerUriBySubnet />
          <RemoteIPFilter />
          <IsRemoteIPFilterBlacklist>false</IsRemoteIPFilterBlacklist>
        </NetworkConfiguration>
        EOF

            chown jellyfin:jellyfin -R /var/lib/jellyfin
      '';
    };
  };
}
