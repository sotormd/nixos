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

  inherit (config.vars.services.step-ca) enable;

  inherit (config.vars.services.step-ca.config) root;

  inherit (config.vars.services.step-ca.vm) debug vcpu mem;

  inherit (config.vars.services) nginx;

  step-ca = {
    svcvm = {
      network = {
        iface = ifaces.step-ca;
        gateway = gateways.step-ca;
        address = addresses.step-ca;
        vsock = vsocks.step-ca;
        resolver = gateways.step-ca;
        certificates = [ ];
      };
      tmpfiles = [
        "d /var/lib/step-ca 700 ${toString ids.step-ca} ${toString ids.step-ca} -"
      ];
      secrets = {
        step-ca-root-key = {
          owner = "svcvm";
          group = "kvm";
        };
        step-ca-intermediate-password = {
          owner = "svcvm";
          group = "kvm";
        };
      };
      vm = {
        name = "step-ca";
        modules = [
          ./options.nix
          ./settings.nix
        ];
        shares = lib.flatten [
          {
            tag = "step-ca-data";
            source = "/var/lib/step-ca";
            mountPoint = "/var/lib/step-ca";
          }
        ];
        creds = {
          step-ca-root-key = config.sops.secrets.step-ca-root-key.path;
          step-ca-intermediate-password = config.sops.secrets.step-ca-intermediate-password.path;
        };
        inherit vcpu mem;
      };
      inherit debug;
    };
    svcfg.step-ca = {
      id = ids.step-ca;
      name = "ca.${nginx.config.domain}";
      domain = "ca.${nginx.config.domain}";
      address = addresses.step-ca;
      port = ports.step-ca.https;
      root = pkgs.writeText "root_crt" root;
    };
  };

in
lib.mkIf enable (
  lib.mksvcvm {
    inherit (step-ca) svcvm svcfg;
    inherit
      inputs
      self
      pkgs
      lib
      ;
  }
)
