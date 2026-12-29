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
    ;

  inherit (config.vars.services.searxng) enable;

  inherit (config.vars.services.searxng.vm) debug vcpu mem;

  inherit (config.vars.device) hostName;

  searxng = {
    svcvm = {
      network = {
        iface = ifaces.searxng;
        gateway = gateways.searxng;
        address = addresses.searxng;
        vsock = vsocks.searxng;
        resolver = gateways.searxng;
        certificates = [ ];
      };
      tmpfiles = [ ];
      secrets = {
        searxng = {
          owner = "svcvm";
          group = "kvm";
        };
      };
      vm = {
        name = "searxng";
        modules = [
          ./engines.nix
          ./options.nix
          ./settings.nix
        ];
        shares = [ ];
        creds = {
          searxng = config.sops.secrets.searxng.path;
        };
        inherit vcpu mem;
      };
      inherit debug;
    };
    svcfg.searxng = {
      bind_address = addresses.searxng;
      port = ports.searxng.search-engine;
      domain = "${domains.prefixes.searxng}.${domains.mkNginxDomain hostName}";
    };
  };

in
lib.mkIf enable (
  lib.mksvcvm {
    inherit (searxng) svcvm svcfg;
    inherit
      inputs
      self
      pkgs
      lib
      ;
  }
)
