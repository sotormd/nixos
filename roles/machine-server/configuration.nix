{
  config,
  pkgs,
  lib,
  vars,
  ...
}:

let
  inherit (config.vars) network services;
  svcvmsNeeded =
    services.nginx.enable
    || services.searxng.enable
    || services.vaultwarden.enable
    || services.i2pd.enable
    || services.qbt.enable
    || services.jellyfin.enable
    || services.bind9.enable
    || services.step-ca.enable;
in
{
  # server needs to forward packets
  boot.kernel.sysctl."net.ipv4.ip_forward" = lib.mkForce "1";

  # do not suspend when lid is closed
  services.logind.settings.Login.HandleLidSwitch = "ignore";

  # start svcvms
  systemd.services.start-svcvms = {
    enable = svcvmsNeeded;
    description = "Start svcvm Service Virtual Machines";
    wantedBy = [ "svcvm.target" ];
    wants = [
      "network-online.target"
      "wpa_supplicant-${network.wireless.interface}.service"
    ];
    after = [
      "network-online.target"
      "wpa_supplicant-${network.wireless.interface}.service"
    ];
    serviceConfig =
      let
        inherit (services)
          nginx
          searxng
          vaultwarden
          i2pd
          qbt
          jellyfin
          bind9
          step-ca
          ;
        step = "10";
      in
      {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStartPre = pkgs.writeShellScript "start-svcvms-pre" ''
          until ${lib.getExe' pkgs.iputils "ping"} -c1 1.1.1.1 >/dev/null 2>&1; do
            sleep 2
          done
        '';
        ExecStart = pkgs.writeShellScript "start-svcvms" ''
          ${
            (lib.optionalString bind9.enable ''
              sleep ${step}
              echo "starting bind9"
              systemctl start svcvm@bind9
            '')
          }
          ${
            (lib.optionalString step-ca.enable ''
              sleep ${step}
              echo "starting step-ca"
              systemctl start svcvm@step-ca
            '')
          }
          ${
            (lib.optionalString searxng.enable ''
              sleep ${step}
              echo "starting searxng"
              systemctl start svcvm@searxng
            '')
          }
          ${
            (lib.optionalString vaultwarden.enable ''
              sleep ${step}
              echo "starting vaultwarden"
              systemctl start svcvm@vaultwarden
            '')
          }
          ${
            (lib.optionalString i2pd.enable ''
              sleep ${step}
              echo "starting i2pd"
              systemctl start svcvm@i2pd
            '')
          }
          ${
            (lib.optionalString qbt.enable ''
              sleep ${step}
              echo "starting qbt"
              systemctl start svcvm@qbt
            '')
          }
          ${
            (lib.optionalString jellyfin.enable ''
              sleep ${step}
              echo "starting jellyfin"
              systemctl start svcvm@jellyfin
            '')
          }
          ${
            (lib.optionalString nginx.enable ''
              sleep ${step}
              echo "starting nginx"
              systemctl start svcvm@nginx
            '')
          }
        '';
      };
  };

  # stop svcvms
  systemd.services.stop-svcvms = {
    enable = svcvmsNeeded;
    description = "Stop svcvm Service Virtual Machines";
    serviceConfig = {
      Type = "oneshot";
      ExecStart = pkgs.writeShellScript "stop-svcvms" ''
        systemctl stop svcvm@bind9 || true
        systemctl stop svcvm@step-ca || true
        systemctl stop svcvm@searxng || true
        systemctl stop svcvm@vaultwarden || true
        systemctl stop svcvm@i2pd || true
        systemctl stop svcvm@qbt || true
        systemctl stop svcvm@jellyfin || true
        systemctl stop svcvm@nginx || true
      '';
    };
  };

  # environment variables
  environment.sessionVariables = {
    NIXOS_ROLE = "server";
  };

  # populate variables and drop unnecessary variables
  vars = lib.recursiveUpdate vars {
    user = {
      git = lib.mkForce { };
      sshAliases = lib.mkForce { };
    };
    network = {
      wireless = {
        enable = lib.mkForce true;
      };
      wireguard = {
        enable = lib.mkForce true;
        forwarding = lib.mkForce true;
      };
      hostapd = {
        enable = lib.mkForce false;
      };
      wired = {
        enable = lib.mkForce false;
      };
    };
    modes = {
      roaming.enable = lib.mkForce false;
      gnome.enable = lib.mkForce false;
      pantheon.enable = lib.mkForce false;
    };
    selfhosted = {
      searxng.enable = lib.mkForce false;
      vaultwarden.enable = lib.mkForce false;
      i2pd.enable = lib.mkForce false;
      qbt.enable = lib.mkForce false;
      jellyfin.enable = lib.mkForce false;
    };
  };

  # ensure no tomfoolery
  assertions =
    let
      nginxRequired = [
        services.vaultwarden.enable
        services.searxng.enable
        services.i2pd.enable
        services.qbt.enable
        services.jellyfin.enable
        services.step-ca.enable
      ];
      selfhostedDisabled = [
        config.vars.selfhosted.searxng.enable
        config.vars.selfhosted.vaultwarden.enable
        config.vars.selfhosted.i2pd.enable
        config.vars.selfhosted.qbt.enable
        config.vars.selfhosted.jellyfin.enable
      ];
      modesDisabled = [
        config.vars.modes.roaming.enable
        config.vars.modes.gnome.enable
        config.vars.modes.pantheon.enable
      ];
      gitUndefined = [
        config.vars.user.git.name
        config.vars.user.git.email
        config.vars.user.git.signing-key
        config.vars.user.git.allowed-signers
      ];

      undefined = x: !(builtins.tryEval x).success;
    in
    [
      {
        assertion = !(builtins.any (x: x) nginxRequired) || services.nginx.enable;
        message = ''
          variables: nginx must be enabled if any dependent service is enabled
            - searxng
            - vaultwarden
            - i2pd
            - qbt
            - jellyfin
            - step-ca
        '';
      }
      {
        assertion =
          !((network.resolver.home-arpa-forward == lib.addresses.bind9) && (!services.bind9.enable));
        message = ''
          variables: vars.network.resolver.home-arpa-forward is set to bind9's svcvm address, but bind9 is not enabled on this host
        '';
      }
      {
        assertion = !((services.nginx.config.acme.ns == lib.addresses.bind9) && (!services.bind9.enable));
        message = ''
          variables: vars.services.nginx.config.acme.ns is set to bind9's svcvm address, but bind9 is not enabled on this host
        '';
      }
      {
        assertion =
          !((services.nginx.config.acme.ca == lib.addresses.step-ca) && (!services.step-ca.enable));
        message = ''
          variables: vars.services.nginx.config.acme.ca is set to step-ca's svcvm address, but step-ca is not enabled on this host
        '';
      }
      {
        assertion = !((services.qbt.config.i2p == lib.addresses.i2pd) && (!services.i2pd.enable));
        message = ''
          variables: vars.services.qbt.config.i2p is set to i2pd's svcvm address, but i2pd is not enabled on this host
        '';
      }
      {
        assertion = !((services.step-ca.config.ns == lib.addresses.bind9) && (!services.bind9.enable));
        message = ''
          variables: vars.services.step-ca.config.ns is set to bind9's svcvm address, but bind9 is not enabled on this host
        '';
      }
      {
        assertion = network.wireless.enable;
        message = ''
          variables: vars.network.wireless.enable needs to be true
        '';
      }
      {
        assertion = network.wireguard.enable;
        message = ''
          variables: vars.network.wireguard.enable needs to be true
        '';
      }
      {
        assertion = network.wireguard.forwarding;
        message = ''
          variables: vars.network.wireguard.forwarding needs to be true
        '';
      }
      {
        assertion = !network.hostapd.enable;
        message = ''
          variables: vars.network.hostapd is not supported
        '';
      }
      {
        assertion = !network.wired.enable;
        message = ''
          variables: vars.network.wired is not supported
        '';
      }
      {
        assertion = builtins.all (x: !x) selfhostedDisabled;
        message = ''
          variables: unsupported vars.selfhosted.* are enabled
        '';
      }
      {
        assertion = builtins.all (x: !x) modesDisabled;
        message = ''
          variables: unsupported vars.modes.* are enabled
        '';
      }
      {
        assertion = builtins.all undefined gitUndefined;
        message = ''
          variables: vars.user.git is not supported
        '';
      }
      {
        assertion = config.vars.user.sshAliases == { };
        message = ''
          variables: vars.user.sshAliases is not supported
        '';
      }
    ];
}
