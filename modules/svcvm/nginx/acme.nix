{ config, pkgs, ... }:

let
  inherit (config.svcfg) nginx;
in
{
  # use ACME for Let's Encrypt certificates
  security.acme = {
    acceptTerms = true;
    defaults.email = nginx.acme.email;
    defaults.dnsAuthoritativePropagationCheck = false;
    defaults.dnsRecursivePropagationCheck = false;
    certs."${nginx.domain}" = {
      inherit (nginx) domain;
      extraDomainNames = [ "*.${nginx.domain}" ];
      server = nginx.acme.ca;
      group = "nginx";
      dnsProvider = "rfc2136";
      environmentFile = pkgs.writeText "rfc2136.env" ''
        RFC2136_NAMESERVER='${nginx.acme.ns}'
        RFC2136_TSIG_ALGORITHM='hmac-sha256.'
        RFC2136_TSIG_KEY='acme.'
      '';
      credentialFiles = {
        RFC2136_TSIG_SECRET_FILE = "/run/credentials/@system/bind9";
      };
    };
  };
}
