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
    domains
    gateways
    ifaces
    vsocks
    ids
    ;

  inherit (config.vars.services.step-ca) enable;

  inherit (config.vars.services.step-ca.config) root;

  inherit (config.vars.services.step-ca.vm) debug vcpu mem;

  inherit (config.vars.network.resolver) home-arpa;

  inherit (config.vars.device) hostName;

  step-ca = {
    svcvm = {
      network = {
        iface = ifaces.step-ca;
        gateway = gateways.step-ca;
        address = addresses.step-ca;
        vsock = vsocks.step-ca;
        resolver = home-arpa;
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
        step-ca-password = {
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
          step-ca-password = config.sops.secrets.step-ca-password.path;
        };
        inherit vcpu mem;
      };
      inherit debug;
    };
    svcfg.step-ca = {
      id = ids.step-ca;
      name = "${domains.prefixes.step-ca}.${domains.mkNginxDomain hostName}";
      domain = "${domains.prefixes.step-ca}.${domains.mkNginxDomain hostName}";
      svcvm-domain = domains.svcvm.step-ca;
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
