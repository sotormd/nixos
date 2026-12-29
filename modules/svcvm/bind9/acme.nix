{ pkgs, ... }:

{
  systemd.services.bind-key-setup = {
    enable = true;
    wantedBy = [ "multi-user.target" ];
    after = [ "bind-zones-setup.service" ];
    before = [ "bind.service" ];
    path = [ pkgs.coreutils ];
    serviceConfig.Type = "oneshot";
    script = ''
      SECRET_FILE=/run/credentials/@system/bind9
      secret=$(cat "$SECRET_FILE")
      cat > /var/lib/bind/acme.key <<EOF
      key "acme." {
        algorithm hmac-sha256;
        secret "$secret";
      };
      EOF

      chown named:named /var/lib/bind/acme.key
      chmod 400 /var/lib/bind/acme.key
    '';
  };

  services.bind.extraConfig = ''
    include "/var/lib/bind/acme.key";
  '';

  # /var/lib/bind/acme.key
  # do not exist in the nix sandbox
  # so checks always fail
  services.bind.checkConfig = false;
}
