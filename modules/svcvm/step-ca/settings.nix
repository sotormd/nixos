{
  config,
  pkgs,
  lib,
  ...
}:

let
  inherit (config.svcfg) step-ca;
in
{
  services.step-ca = {
    enable = true;

    inherit (step-ca) address port;
    intermediatePasswordFile = "/run/credentials/@system/step-ca-password";

    settings = {
      inherit (step-ca) root;
      crt = "/var/lib/step-ca/certs/intermediate_ca.crt";
      key = "/var/lib/step-ca/secrets/intermediate_ca_key";

      dnsNames = [
        step-ca.domain
        step-ca.address
        step-ca.svcvm-domain
      ];

      db = {
        type = "badger";
        dataSource = "/var/lib/step-ca/db";
      };

      authority.provisioners = [
        {
          type = "ACME";
          name = "acme";
        }
      ];
    };

    # we handle firewall separately
    openFirewall = false;
  };

  # start after appropriate indicators
  svcready = {
    interface.enable = true;
  };
  systemd.services.step-ca = {
    wants = config.svcready.units;
    after = config.svcready.units;
  };

  # ensure appropriate permissions on data directories
  systemd.services.fix-step-ca-perms = {
    wantedBy = [ "multi-user.target" ];
    after = [ "step-ca-setup.service" ];
    before = [ "step-ca.service" ];
    path = [
      pkgs.coreutils
      pkgs.findutils
    ];
    serviceConfig.Type = "oneshot";
    script = ''
      mkdir -p /var/lib/step-ca
      find /var/lib/step-ca -type d -exec chmod 700 {} +
      find /var/lib/step-ca -type f -exec chmod 600 {} +
      chown -R step-ca:step-ca /var/lib/step-ca
    '';
  };

  # ensure appropriate uid/gid
  users.users.step-ca = {
    uid = lib.mkForce step-ca.id;
    group = "step-ca";
    isSystemUser = true;
  };
  users.groups.step-ca.gid = lib.mkForce step-ca.id;

  # use the step-ca user and group
  systemd.services.step-ca.serviceConfig = {
    DynamicUser = lib.mkForce false;
    User = "step-ca";
    Group = "step-ca";
  };

  # step-ca setup
  systemd.services.step-ca-setup = {
    enable = true;
    wantedBy = [ "multi-user.target" ];
    after = [ "var-lib-step-ca.mount" ];
    before = [ "fix-step-ca-perms.service" ];
    path = [ pkgs.step-cli ];
    serviceConfig.Type = "oneshot";
    script = ''
      export STEPPATH=/var/lib/step-ca
      mkdir -p "$STEPPATH"

      if [ -f ${config.services.step-ca.settings.crt} ]; then
        exit 0
      fi

      step ca init \
        --name="${step-ca.name}" \
        --dns="${step-ca.domain}" \
        --dns="${step-ca.address}" \
        --address="${step-ca.address}:${toString step-ca.port}" \
        --root="${step-ca.root}" \
        --key="/run/credentials/@system/step-ca-root-key" \
        --provisioner="admin" \
        --password-file="/run/credentials/@system/step-ca-password" \
        --provisioner-password-file="/run/credentials/@system/step-ca-password" \
        --acme
    '';
  };
}
