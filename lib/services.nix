{
  # svcvm - service virtual machines
  # expands upon https://github.com/sotormd/svcvm
  # to declaratively create service virtual machines
  # - svcready readiness indicators
  # - svcfg service configuration
  mksvcvm =
    {
      svcvm, # not part of module system as options because im lazy and its internal
      svcfg, # part of module system as options because it is consumed by services
      inputs,
      self,
      pkgs,
      lib,
    }:
    let
      inherit (svcvm)
        network
        tmpfiles
        secrets
        vm
        debug
        ;
    in
    lib.mkMerge [

      # host options
      {
        # host networking options
        # nftables options are not here
        # modules.network.firewall should handle everything
        systemd.network.networks.${network.iface} = {
          matchConfig.Name = network.iface;
          address = [ "${network.gateway}/32" ];
          routes = [ { Destination = "${network.address}/32"; } ];
          networkConfig = {
            IPv4Forwarding = true;
            IPv6Forwarding = false;
          };
        };

        # host tmpfiles options
        # this can be used to create directories
        # that are later shared with the vm using svcvm.shares
        systemd.tmpfiles.rules = tmpfiles;

        # host sops options
        # this can be used to provision secrets
        # that are later shared with the vm using svcvm.creds
        sops.secrets = secrets;
      }

      # svcvm options
      {
        svcvm.vms.${vm.name} = {

          # required for other modules to work
          specialArgs = { inherit self inputs lib; };

          # individual modules
          modules = vm.modules ++ [

            # generic things every svcvm should have
            # eg, kernel params, graphene malloc, ...
            self.nixosModules.profiles.svcvm

            # base configuration for all svcvm guests
            {
              # svcfg configuration for modules.svcvm.*
              inherit svcfg;

              # disable the firewall since host handles everything
              networking.firewall.enable = false;

              svcvm = {

                # credentials - for sharing sops-nix stuff
                # additional shares - eg, service data... ownership should be set using tmpfiles
                # vcpus and memory
                inherit (vm)
                  creds
                  shares
                  vcpu
                  mem
                  ;

                # main interface
                interfaces = [
                  {
                    id = "${network.iface}";
                    mac = "00:00:00:00:00:01";
                  }
                ];

              };

              # main interface
              systemd.network.networks."10-eth" = {
                matchConfig.MACAddress = "00:00:00:00:00:01";
                address = [ "${network.address}/32" ];
                routes = [
                  {
                    Destination = "0.0.0.0/0";
                    Gateway = "${network.gateway}";
                    GatewayOnLink = true;
                  }
                ];
              };

              # dns - no need for resolved
              # we use resolv.conf with an explicit resolver instead
              services.resolved.enable = lib.mkForce false;
              networking.resolvconf.enable = false;
              environment.etc."resolv.conf".text = lib.mkForce "nameserver ${network.resolver}";

              # certificates
              security.pki.certificates = network.certificates;
            }

            # service readiness indicators
            (
              { config, lib, ... }:

              let
                o = lib.optional;
                inherit (config) svcready;
              in
              {

                # svcready - svcvm readiness indicators
                options.svcready = {
                  interface.enable = lib.mkOption {
                    type = lib.types.bool;
                    default = false;
                  };
                  internet.enable = lib.mkOption {
                    type = lib.types.bool;
                    default = false;
                  };
                  resolve.enable = lib.mkOption {
                    type = lib.types.bool;
                    default = false;
                  };
                  i2p = {
                    enable = lib.mkOption {
                      type = lib.types.bool;
                      default = false;
                    };
                    address = lib.mkOption { type = lib.types.str; };
                    port = lib.mkOption { type = lib.types.port; };
                  };
                  units = lib.mkOption { type = lib.types.listOf lib.types.str; };
                };

                # svcready-interface.service
                # svcready-internet.service
                # svcready-resolve.service
                # svcready-i2p.service
                #
                # services can hook config.svcready.units
                # in `wants` and `after` to start appropriately
                config.systemd.services = {
                  svcready-interface = lib.mkIf svcready.interface.enable {
                    description = "Wait for interface to be ready";
                    wantedBy = [ "multi-user.target" ];
                    wants = [ "network-online.target" ];
                    after = [ "network-online.target" ];
                    serviceConfig = {
                      Type = "oneshot";
                      ExecStart = pkgs.writeShellScript "svcready-interface" ''
                        until ${lib.getExe' pkgs.iproute2 "ip"} -4 addr show scope global | grep -q ${network.address}; do
                            sleep 2
                        done
                      '';
                    };
                  };
                  svcready-internet = lib.mkIf svcready.internet.enable {
                    description = "Wait for internet to be ready";
                    wantedBy = [ "multi-user.target" ];
                    wants = [
                      "network-online.target"
                    ]
                    ++ (o svcready.interface.enable "svcready-interface.service");
                    after = [
                      "network-online.target"
                    ]
                    ++ (o svcready.interface.enable "svcready-interface.service");
                    serviceConfig = {
                      Type = "oneshot";
                      ExecStart = pkgs.writeShellScript "svcready-internet" ''
                        until ${lib.getExe' pkgs.iputils "ping"} -c1 1.1.1.1 >/dev/null 2>&1; do
                          sleep 2
                        done
                      '';
                    };
                  };
                  svcready-resolve = lib.mkIf svcready.resolve.enable {
                    description = "Wait for resolver to be ready";
                    wantedBy = [ "multi-user.target" ];
                    wants = [
                      "network-online.target"
                    ]
                    ++ (o svcready.interface.enable "svcready-interface.service")
                    ++ (o svcready.internet.enable "svcready-internet.service");
                    after = [
                      "network-online.target"
                    ]
                    ++ (o svcready.interface.enable "svcready-interface.service")
                    ++ (o svcready.internet.enable "svcready-internet.service");
                    serviceConfig = {
                      Type = "oneshot";
                      ExecStart = pkgs.writeShellScript "svcready-resolve" ''
                        until ${lib.getExe' pkgs.iputils "ping"} -c1 nixos.org >/dev/null 2>&1; do
                          sleep 2
                        done
                      '';
                    };
                  };
                  svcready-i2p = lib.mkIf svcready.i2p.enable {
                    description = "Wait for i2p to be ready";
                    wantedBy = [ "multi-user.target" ];
                    wants = [
                      "network-online.target"
                    ]
                    ++ (o svcready.interface.enable "svcready-interface.service");
                    after = [
                      "network-online.target"
                    ]
                    ++ (o svcready.interface.enable "svcready-interface.service");
                    serviceConfig = {
                      Type = "oneshot";
                      ExecStart = pkgs.writeShellScript "svcready-i2p" ''
                        until ${lib.getExe pkgs.curl} --silent --fail --proxy http://${svcready.i2p.address}:${toString svcready.i2p.port} http://stats.i2p >/dev/null 2>&1; do
                          sleep 2
                        done
                      '';
                    };
                  };
                };

                config.svcready.units = [
                  "network-online.target"
                ]
                ++ (o svcready.interface.enable "svcready-interface.service")
                ++ (o svcready.internet.enable "svcready-internet.service")
                ++ (o svcready.resolve.enable "svcready-resolve.service")
                ++ (o svcready.i2p.enable "svcready-i2p.service");

              }
            )

            # debug options
            (lib.mkIf debug {
              svcvm.vsock-cid = network.vsock;
              services.openssh = {
                enable = true;
                startWhenNeeded = true;
                settings.PermitRootLogin = "yes";
              };
              users.users.root.password = "toor";
            })

          ];

        };
      }

    ];

  # misc. service constants

  ports = rec {
    generic = {
      dns = 53;
      dhcp = 67;
      https = 443;
    };
    dnscrypt.dns = generic.dns;
    nginx.https = generic.https;
    searxng.search-engine = 8888;
    vaultwarden.web-vault = 8222;
    i2pd = {
      sam = 7656;
      http-proxy = 4444;
      web-console = 7070;
    };
    qbt.web-ui = 8080;
    jellyfin.web-interface = 8096;
    bind9.dns = generic.dns;
    step-ca.https = generic.https;
  };

  addresses = {
    nginx = "10.204.4.2";
    searxng = "10.204.5.2";
    vaultwarden = "10.204.6.2";
    i2pd = "10.204.7.2";
    qbt = "10.204.8.2";
    jellyfin = "10.204.9.2";
    bind9 = "10.204.10.2";
    step-ca = "10.204.11.2";
  };

  domains = rec {
    suffix = "home.arpa";
    prefixes = {
      nginx = "nginx";
      searxng = "searxng";
      vaultwarden = "vaultwarden";
      i2pd = "i2pd";
      qbt = "qbt";
      jellyfin = "jellyfin";
      bind9 = "bind9";
      step-ca = "ca";
    };
    svcvm = {
      suffix = "svcvm.${suffix}";
      nginx = "${prefixes.nginx}.${svcvm.suffix}";
      searxng = "${prefixes.searxng}.${svcvm.suffix}";
      vaultwarden = "${prefixes.vaultwarden}.${svcvm.suffix}";
      i2pd = "${prefixes.i2pd}.${svcvm.suffix}";
      qbt = "${prefixes.qbt}.${svcvm.suffix}";
      jellyfin = "${prefixes.jellyfin}.${svcvm.suffix}";
      bind9 = "${prefixes.bind9}.${svcvm.suffix}";
      step-ca = "${prefixes.step-ca}.${svcvm.suffix}";
    };
    mkNginxDomain = hostName: "${hostName}.${suffix}";
  };

  gateways = {
    nginx = "10.204.4.1";
    searxng = "10.204.5.1";
    vaultwarden = "10.204.6.1";
    i2pd = "10.204.7.1";
    qbt = "10.204.8.1";
    jellyfin = "10.204.9.1";
    bind9 = "10.204.10.1";
    step-ca = "10.204.11.1";
  };

  ifaces = {
    wireguard = "wg0";
    nginx = "svcvm4";
    searxng = "svcvm5";
    vaultwarden = "svcvm6";
    i2pd = "svcvm7";
    qbt = "svcvm8";
    jellyfin = "svcvm9";
    bind9 = "svcvm10";
    step-ca = "svcvm11";
  };

  vsocks = {
    nginx = 4;
    searxng = 5;
    vaultwarden = 6;
    i2pd = 7;
    qbt = 8;
    jellyfin = 9;
    bind9 = 10;
    step-ca = 11;
  };

  ids = {
    acme = 50040;
    vaultwarden = 50060;
    i2pd = 50070;
    qbt = 50080;
    jellyfin = 50090;
    bind9 = 50100;
    step-ca = 50110;
  };
}
