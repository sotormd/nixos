{ config, lib, ... }:

let
  inherit (lib)
    ports
    gateways
    addresses
    domains
    ifaces
    ;

  inherit (config.vars.network)
    resolver
    wireless
    wireguard
    hostapd
    wired
    ;

  # default interface and address is wireless
  # eg, for the server svcvms
  inherit (config.vars.network.wireless) interface address;

  inherit (config.vars.services)
    ssh
    nginx
    searxng
    vaultwarden
    i2pd
    qbt
    jellyfin
    bind9
    step-ca
    ;

  o = lib.optionalString;

  mkRules = rules: lib.concatStringsSep "\n" (lib.filter (s: s != "") rules);

  # some useful conditionals
  usingLocalBind9 = resolver.home-arpa == addresses.bind9;
  dnscryptIsUsingLocalBind9 = usingLocalBind9;
  nginxIsUsingLocalStepCA = nginx.config.ca == domains.svcvm.step-ca;
  nginxIsUsingLocalBind9 = usingLocalBind9;
  qbtIsUsingLocalI2pd = qbt.config.i2p == domains.svcvm.i2pd;
  qbtIsUsingLocalBind9 = usingLocalBind9;
  stepCAIsUsingLocalBind9 = usingLocalBind9;

  ####################################################################################################################################################################
  #
  # BASIC INTERFACES
  #

  ifaces-input = mkRules [

    # gotta have loopback
    # we dont allow new loopback unless there is a service
    # so, only dnscrypt
    ''
      iifname "lo" ct state established,related accept
    ''

    # wireless (configured via vars.network.wireless)
    (o wireless.enable ''
      iifname "${interface}" ct state established,related accept
    '')

    # wireguard (configured via vars.network.wireguard)
    (o wireguard.enable ''
      iifname "${ifaces.wireguard}" ct state established,related accept
    '')

    # hostapd (configured via vars.network.hostapd)
    (o hostapd.enable ''
      iifname "${hostapd.interface}" ct state established,related accept
    '')

    # wired (configured via vars.network.wired)
    (o wired.enable ''
      iifname "${wired.interface}" ct state established,related accept
    '')

  ];

  ifaces-output = mkRules [

    # unrestricted outbound on loopback
    ''
      oifname "lo" accept
    ''

    # unrestricted outbound on wireless
    (o wireless.enable ''
      oifname "${interface}" accept
    '')

    # unrestricted outbound on wireguard
    (o wireguard.enable ''
      oifname "${ifaces.wireguard}" accept
    '')

    # unrestricted outbound on hostapd
    (o hostapd.enable ''
      oifname "${hostapd.interface}" accept
    '')

    # unrestricted outbound on wired
    (o wired.enable ''
      oifname "${wired.interface}" accept
    '')

  ];

  hostapd-input = mkRules [

    # from hostapd to dnscrypt-proxy resolver
    # dnscrypt-proxy runs on hostapd:53
    # this provides dns for hostapd clients
    (o hostapd.enable ''
      iifname "${hostapd.interface}" ip daddr ${hostapd.address} udp dport ${toString ports.dnscrypt.dns} ct state new accept
      iifname "${hostapd.interface}" ip daddr ${hostapd.address} tcp dport ${toString ports.dnscrypt.dns} ct state new accept
    '')

  ];

  hostapd-forward = mkRules [

    # [1/2] from hostapd to uplink (accept new)
    # this provides upstream connectivity for hostapd clients
    (o hostapd.enable ''
      iifname "${hostapd.interface}" oifname "${hostapd.uplink}" ct state new accept
    '')

  ];

  hostapd-nat-prerouting = mkRules [

  ];

  hostapd-nat-postrouting = mkRules [

    # [2/2] from hostapd to uplink (snat masquerade)
    # this provides upstream connectivity for hostapd clients
    (o hostapd.enable ''
      iifname "${hostapd.interface}" oifname "${hostapd.uplink}" masquerade
    '')

  ];

  ####################################################################################################################################################################
  #
  # LOOPBACK SERVICES
  #

  lo-services = mkRules [

    # dnscrypt-proxy resolver
    ''
      ip daddr 127.0.0.1 iifname "lo" udp dport ${toString ports.dnscrypt.dns} ct state new accept
      ip daddr 127.0.0.1 iifname "lo" tcp dport ${toString ports.dnscrypt.dns} ct state new accept
    ''

  ];

  ####################################################################################################################################################################
  #
  # LAN SERVICES
  #

  lan-services = mkRules [

    # act as a wireguard "server"
    # ie, allow other wireguard peers ("clients") to initiate connections to this host's wireguard port
    # otherwise, this host can initiate connections but others cannot initiate connections to this host
    (o wireguard.forwarding ''
      ip saddr ${wireguard.allow} ip daddr ${address} iifname "${interface}" udp dport ${toString wireguard.port} ct state new accept
    '')

    # openssh secure shell daemon
    (o ssh.enable ''
      ip saddr ${ssh.allow} ip daddr ${config.services.openssh.settings.ListenAddress} tcp dport ${toString ssh.port} ct state new accept
    '')

  ];

  ####################################################################################################################################################################
  #
  # LIBVIRT
  #

  libvirt-input = mkRules [

    # dns and dhcp
    (o config.virtualisation.libvirtd.enable ''
      iifname "virbr*" ct state established,related accept
      iifname "virbr*" tcp dport ${toString ports.generic.dns} ct state new accept
      iifname "virbr*" udp dport ${toString ports.generic.dns} ct state new accept
      iifname "virbr*" udp dport ${toString ports.generic.dhcp} ct state new accept
    '')

  ];

  libvirt-forward = mkRules [

    (o config.virtualisation.libvirtd.enable ''
      iifname "virbr*" ct state new accept
    '')

  ];

  libvirt-output = mkRules [

    (o config.virtualisation.libvirtd.enable ''
      oifname "virbr*" accept
    '')

  ];

  ####################################################################################################################################################################
  #
  # SVCVM SERVICES
  #

  svcvm-input = mkRules [

    (o nginx.enable ''
      iifname "${ifaces.nginx}" ct state established,related accept
    '')

    (o searxng.enable ''
      iifname "${ifaces.searxng}" ct state established,related accept
    '')

    (o vaultwarden.enable ''
      iifname "${ifaces.vaultwarden}" ct state established,related accept
    '')

    (o i2pd.enable ''
      iifname "${ifaces.i2pd}" ct state established,related accept
    '')

    (o qbt.enable ''
      iifname "${ifaces.qbt}" ct state established,related accept
    '')

    (o jellyfin.enable ''
      iifname "${ifaces.jellyfin}" ct state established,related accept
    '')

    (o bind9.enable ''
      iifname "${ifaces.bind9}" ct state established,related accept
    '')

    (o step-ca.enable ''
      iifname "${ifaces.step-ca}" ct state established,related accept
    '')

    # for dnscrypt resolver
    # only for svcvms that need dns resolution
    # dnscrypt-proxy runs on these svcvms' gateways

    # searxng requires dns resolution since it
    # needs internet access for search engines, etc
    (o searxng.enable ''
      iifname "${ifaces.searxng}" ip daddr ${gateways.searxng} udp dport ${toString ports.dnscrypt.dns} ct state new accept
      iifname "${ifaces.searxng}" ip daddr ${gateways.searxng} tcp dport ${toString ports.dnscrypt.dns} ct state new accept
    '')

    # jellyfin requires dns resolution since it
    # needs internet access for metadata, etc
    (o jellyfin.enable ''
      iifname "${ifaces.jellyfin}" ip daddr ${gateways.jellyfin} udp dport ${toString ports.dnscrypt.dns} ct state new accept
      iifname "${ifaces.jellyfin}" ip daddr ${gateways.jellyfin} tcp dport ${toString ports.dnscrypt.dns} ct state new accept
    '')

  ];

  # [1/2] forward packets arriving on wireguard to respective svcvms (accept new)
  svcvm-forwards-ingress = mkRules [

    # wireguard:https -> nginx:https
    (o nginx.enable ''
      ip saddr ${nginx.allow} iifname "${ifaces.wireguard}" oifname "${ifaces.nginx}" ip daddr ${addresses.nginx} tcp dport ${toString ports.nginx.https} ct state new accept
    '')

    # wireguard:sam -> i2pd:sam
    # wireguard:http-proxy -> i2pd:http-proxy
    (o i2pd.enable ''
      ip saddr ${i2pd.allow} iifname "${ifaces.wireguard}" oifname "${ifaces.i2pd}" ip daddr ${addresses.i2pd} tcp dport ${toString ports.i2pd.sam} ct state new accept
      ip saddr ${i2pd.allow} iifname "${ifaces.wireguard}" oifname "${ifaces.i2pd}" ip daddr ${addresses.i2pd} tcp dport ${toString ports.i2pd.http-proxy} ct state new accept
    '')

    # wireguard:dns -> bind9:dns
    (o bind9.enable ''
      ip saddr ${bind9.allow} iifname "${ifaces.wireguard}" oifname  "${ifaces.bind9}" ip daddr ${addresses.bind9} udp dport ${toString ports.bind9.dns} ct state new accept
      ip saddr ${bind9.allow} iifname "${ifaces.wireguard}" oifname  "${ifaces.bind9}" ip daddr ${addresses.bind9} tcp dport ${toString ports.bind9.dns} ct state new accept
    '')

  ];

  # [1/2] upstream connectivity outside wireguard for svcvms (accept new)
  # required for svcvms to access internet
  svcvm-forwards-internet = mkRules [

    # searxng requires upstream connectivity since it
    # needs internet access for search engines, etc
    (o searxng.enable ''
      ip saddr ${addresses.searxng} iifname "${ifaces.searxng}" oifname "${interface}" ct state new accept
    '')

    # i2pd requires upstream connectivity since it
    # needs internet access for i2p
    (o i2pd.enable ''
      ip saddr ${addresses.i2pd} iifname "${ifaces.i2pd}" oifname "${interface}" ct state new accept
    '')

    # jellyfin requires upstream connectivity since it
    # needs internet access for metadata, etc
    (o jellyfin.enable ''
      ip saddr ${addresses.jellyfin} iifname "${ifaces.jellyfin}" oifname "${interface}" ct state new accept
    '')

  ];

  # required for svcvms to access other svcvms
  svcvm-forwards-intervm = mkRules [

    # nginx vm -> searxng vm, for search engine
    (o (nginx.enable && searxng.enable) ''
      ip saddr ${addresses.nginx} iifname "${ifaces.nginx}" ip daddr ${addresses.searxng} oifname "${ifaces.searxng}" tcp dport ${toString ports.searxng.search-engine} ct state new accept
    '')

    # nginx vm -> vaultwarden vm, for webvault
    (o (nginx.enable && vaultwarden.enable) ''
      ip saddr ${addresses.nginx} iifname "${ifaces.nginx}" ip daddr ${addresses.vaultwarden} oifname "${ifaces.vaultwarden}" tcp dport ${toString ports.vaultwarden.web-vault} ct state new accept
    '')

    # nginx vm -> i2pd vm, for webconsole
    (o (nginx.enable && i2pd.enable) ''
      ip saddr ${addresses.nginx} iifname "${ifaces.nginx}" ip daddr ${addresses.i2pd} oifname "${ifaces.i2pd}" tcp dport ${toString ports.i2pd.web-console} ct state new accept
    '')

    # nginx vm -> qbt vm, for webui
    (o (nginx.enable && qbt.enable) ''
      ip saddr ${addresses.nginx} iifname "${ifaces.nginx}" ip daddr ${addresses.qbt} oifname "${ifaces.qbt}" tcp dport ${toString ports.qbt.web-ui} ct state new accept
    '')

    # nginx vm -> jellyfin vm, for web interface
    (o (nginx.enable && jellyfin.enable) ''
      ip saddr ${addresses.nginx} iifname "${ifaces.nginx}" ip daddr ${addresses.jellyfin} oifname "${ifaces.jellyfin}" tcp dport ${toString ports.jellyfin.web-interface} ct state new accept
    '')

    # nginx vm -> bind9, for acme and for resolving home.arpa
    # if nginx uses local bind9
    (o (nginx.enable && bind9.enable && nginxIsUsingLocalBind9) ''
      ip saddr ${addresses.nginx} iifname "${ifaces.nginx}" ip daddr ${addresses.bind9} oifname "${ifaces.bind9}" udp dport ${toString ports.bind9.dns} ct state new accept
      ip saddr ${addresses.nginx} iifname "${ifaces.nginx}" ip daddr ${addresses.bind9} oifname "${ifaces.bind9}" tcp dport ${toString ports.bind9.dns} ct state new accept
    '')

    # nginx vm -> step-ca vm, for acme
    # if nginx uses local step-ca
    (o (nginx.enable && step-ca.enable && nginxIsUsingLocalStepCA) ''
      ip saddr ${addresses.nginx} iifname "${ifaces.nginx}" ip daddr ${addresses.step-ca} oifname "${ifaces.step-ca}" tcp dport ${toString ports.step-ca.https} ct state new accept
    '')

    # qbt vm -> i2pd vm, for sam and http-proxy
    # if qbt uses local i2pd
    (o (qbt.enable && i2pd.enable && qbtIsUsingLocalI2pd) ''
      ip saddr ${addresses.qbt} iifname "${ifaces.qbt}" ip daddr ${addresses.i2pd} oifname "${ifaces.i2pd}" tcp dport ${toString ports.i2pd.sam} ct state new accept
      ip saddr ${addresses.qbt} iifname "${ifaces.qbt}" ip daddr ${addresses.i2pd} oifname "${ifaces.i2pd}" tcp dport ${toString ports.i2pd.http-proxy} ct state new accept
    '')

    # qbt vm -> bind9, for resolving home.arpa
    # if qbt uses local bind9
    (o (qbt.enable && bind9.enable && qbtIsUsingLocalBind9) ''
      ip saddr ${addresses.qbt} iifname "${ifaces.qbt}" ip daddr ${addresses.bind9} oifname "${ifaces.bind9}" udp dport ${toString ports.bind9.dns} ct state new accept
      ip saddr ${addresses.qbt} iifname "${ifaces.qbt}" ip daddr ${addresses.bind9} oifname "${ifaces.bind9}" tcp dport ${toString ports.bind9.dns} ct state new accept
    '')

    # step-ca vm -> bind9, for acme
    # if step-ca uses local bind9
    (o (step-ca.enable && bind9.enable && stepCAIsUsingLocalBind9) ''
      ip saddr ${addresses.step-ca} iifname "${ifaces.step-ca}" ip daddr ${addresses.bind9} oifname "${ifaces.bind9}" udp dport ${toString ports.bind9.dns} ct state new accept
      ip saddr ${addresses.step-ca} iifname "${ifaces.step-ca}" ip daddr ${addresses.bind9} oifname "${ifaces.bind9}" tcp dport ${toString ports.bind9.dns} ct state new accept
    '')

  ];

  # [1/2] wireguard peer connectivity for svcvms (accept new)
  # required for svcvms to access wireguard peers
  svcvm-forwards-wireguard = mkRules [

    # nginx vm -> bind9 vm, for acme and for resolving home.arpa
    # if nginx does not use local bind9
    (o (nginx.enable && !nginxIsUsingLocalBind9) ''
      ip saddr ${addresses.nginx} iifname "${ifaces.nginx}" ip daddr ${resolver.home-arpa} oifname "${ifaces.wireguard}" udp dport ${toString ports.bind9.dns} ct state new accept
      ip saddr ${addresses.nginx} iifname "${ifaces.nginx}" ip daddr ${resolver.home-arpa} oifname "${ifaces.wireguard}" tcp dport ${toString ports.bind9.dns} ct state new accept
    '')

    # nginx vm -> step-ca vm, for acme
    # if nginx does not use local step-ca
    #
    # since nginx.config.acme.ca is a domain
    # we do not know the ip of the peer that hosts step-ca
    # we allow connections to any daddr on the wireguard iface
    # as long as it targets the nginx https port (step-ca is proxied)
    #
    # this is not a real concern - the remote should
    # filter based on source address anyways
    (o (nginx.enable && !nginxIsUsingLocalStepCA) ''
      ip saddr ${addresses.nginx} iifname "${ifaces.nginx}" oifname "${ifaces.wireguard}" tcp dport ${toString ports.nginx.https} ct state new accept
    '')

    # qbt vm -> i2pd vm, for sam and http-proxy
    # if qbt does not use local i2pd
    #
    # since qbt.config.i2p is a domain
    # we do not know the ip of the peer that hosts i2pd
    # we allow connections to any daddr on the wireguard iface
    # as long as it targets the i2pd sam or http-proxy ports
    #
    # this is not a real concern - the remote should
    # filter based on source address anyways
    (o (qbt.enable && !qbtIsUsingLocalI2pd) ''
      ip saddr ${addresses.qbt} iifname "${ifaces.qbt}" oifname "${ifaces.wireguard}" tcp dport ${toString ports.i2pd.sam} ct state new accept
      ip saddr ${addresses.qbt} iifname "${ifaces.qbt}" oifname "${ifaces.wireguard}" tcp dport ${toString ports.i2pd.http-proxy} ct state new accept
    '')

    # qbt vm -> bind9 vm, for resolving home.arpa
    # if qbt does not use local bind9
    (o (qbt.enable && !qbtIsUsingLocalBind9) ''
      ip saddr ${addresses.qbt} iifname "${ifaces.qbt}" ip daddr ${resolver.home-arpa} oifname "${ifaces.wireguard}" udp dport ${toString ports.bind9.dns} ct state new accept
      ip saddr ${addresses.qbt} iifname "${ifaces.qbt}" ip daddr ${resolver.home-arpa} oifname "${ifaces.wireguard}" tcp dport ${toString ports.bind9.dns} ct state new accept
    '')

    # step-ca vm -> bind9 vm, for acme
    # if step-ca does not use local bind9
    (o (step-ca.enable && !stepCAIsUsingLocalBind9) ''
      ip saddr ${addresses.step-ca} iifname "${ifaces.step-ca}" ip daddr ${resolver.home-arpa} oifname "${ifaces.wireguard}" udp dport ${toString ports.bind9.dns} ct state new accept
      ip saddr ${addresses.step-ca} iifname "${ifaces.step-ca}" ip daddr ${resolver.home-arpa} oifname "${ifaces.wireguard}" tcp dport ${toString ports.bind9.dns} ct state new accept
    '')

  ];

  # required for host to access svcvms
  svcvm-output = mkRules [

    # dnscrypt-proxy needs to forward .home.arpa queries to bind9
    # if dnscrypt-proxy is local bind9 for home-arpa-forward
    (o (bind9.enable && dnscryptIsUsingLocalBind9) ''
      ip daddr ${addresses.bind9} udp dport ${toString ports.bind9.dns} ct state new accept
      ip daddr ${addresses.bind9} tcp dport ${toString ports.bind9.dns} ct state new accept
    '')

  ];

  # [2/2] forward packets arriving on wireguard to respective svcvms (dnat)
  svcvm-nat-prerouting = mkRules [

    # wireguard:https -> nginx:https
    (o nginx.enable ''
      ip saddr ${nginx.allow} iifname "${ifaces.wireguard}" tcp dport ${toString ports.nginx.https} dnat to ${addresses.nginx}
    '')

    # wireguard:sam -> i2pd:sam
    # wireguard:http-proxy -> i2pd:http-proxy
    (o i2pd.enable ''
      ip saddr ${i2pd.allow} iifname "${ifaces.wireguard}" tcp dport ${toString ports.i2pd.sam} dnat to ${addresses.i2pd}
      ip saddr ${i2pd.allow} iifname "${ifaces.wireguard}" tcp dport ${toString ports.i2pd.http-proxy} dnat to ${addresses.i2pd}
    '')

    # wireguard:dns -> bind9:dns
    (o bind9.enable ''
      ip saddr ${bind9.allow} iifname "${ifaces.wireguard}" udp dport ${toString ports.bind9.dns} dnat to ${addresses.bind9}
      ip saddr ${bind9.allow} iifname "${ifaces.wireguard}" tcp dport ${toString ports.bind9.dns} dnat to ${addresses.bind9}
    '')

  ];

  # [2/2] upstream connectivity outside wireguard for svcvms (snat masquerade)
  # required for svcvms to access internet
  svcvm-nat-postrouting-internet = mkRules [

    (o searxng.enable ''
      ip saddr ${addresses.searxng} iifname "${ifaces.searxng}" oifname "${interface}" masquerade
    '')

    (o i2pd.enable ''
      ip saddr ${addresses.i2pd} iifname "${ifaces.i2pd}" oifname "${interface}" masquerade
    '')

    (o jellyfin.enable ''
      ip saddr ${addresses.jellyfin} iifname "${ifaces.jellyfin}" oifname "${interface}" masquerade
    '')

  ];

  # [2/2] wireguard peer access for svcvms (snat masquerade)
  # required for svcvms to access wireguard peers
  svcvm-nat-postrouting-wireguard = mkRules [

    (o (nginx.enable && (!nginxIsUsingLocalBind9 || !nginxIsUsingLocalStepCA)) ''
      ip saddr ${addresses.nginx} iifname "${ifaces.nginx}" oifname "${ifaces.wireguard}" masquerade
    '')

    (o (qbt.enable && (!qbtIsUsingLocalI2pd || !qbtIsUsingLocalBind9)) ''
      ip saddr ${addresses.qbt} iifname "${ifaces.qbt}" oifname "${ifaces.wireguard}" masquerade
    '')

    (o (step-ca.enable && !stepCAIsUsingLocalBind9) ''
      ip saddr ${addresses.step-ca} iifname "${ifaces.step-ca}" oifname "${ifaces.wireguard}" masquerade
    '')

  ];

in
{
  networking.nftables.ruleset = ''
    flush ruleset
    table inet filter {

        chain input {
            type filter hook input priority filter; policy drop;
            ct state invalid drop
            tcp flags & (fin|syn|rst|ack) != syn ct state new drop
            ${ifaces-input}
            ${hostapd-input}
            ${libvirt-input}
            ${svcvm-input}
            ${lo-services}
            ${lan-services}
        }

        chain forward {
          	type filter hook forward priority filter; policy drop;
            ct state invalid drop
        		ct state established,related accept
            ${hostapd-forward}
            ${libvirt-forward}
            ${svcvm-forwards-internet}
            ${svcvm-forwards-ingress}
            ${svcvm-forwards-intervm}
            ${svcvm-forwards-wireguard}
        }

        chain output {
         		type filter hook output priority filter; policy drop;
            ct state invalid drop
        		ct state established,related accept
            ${ifaces-output}
            ${libvirt-output}
            ${svcvm-output}
        }

    }

    table ip nat {

        chain prerouting {
        		type nat hook prerouting priority dstnat; policy accept;
            ${hostapd-nat-prerouting}
            ${svcvm-nat-prerouting}
      	}

      	chain postrouting {
        		type nat hook postrouting priority srcnat; policy accept;
            ${hostapd-nat-postrouting}
            ${svcvm-nat-postrouting-internet}
            ${svcvm-nat-postrouting-wireguard}
      	}

    }
  '';
}
