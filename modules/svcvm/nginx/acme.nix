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
      server = "https://${nginx.acme.ca}/acme/acme/directory";
      group = "nginx";
      dnsProvider = "dnsupdate";
      environmentFile = pkgs.writeText "dnsupdate.env" ''
        DNSUPDATE_NAMESERVER='${nginx.acme.ns}'
        DNSUPDATE_TSIG_ALGORITHM='hmac-sha256.'
        DNSUPDATE_TSIG_KEY='acme.'
      '';
      credentialFiles = {
        DNSUPDATE_TSIG_SECRET_FILE = "/run/credentials/@system/bind9";
      };
    };
  };
}
