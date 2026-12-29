{ config, lib, ... }:

let
  inherit (config.vars.network) certificates;
  inherit (config.vars.services) step-ca;
in
{
  security.pki.certificates = certificates ++ lib.optional step-ca.enable step-ca.config.root;
}
