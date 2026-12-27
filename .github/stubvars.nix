{
  device = {
    hostName = "stub";
    machineId = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa";
    hostId = "aaaaaaaa";
  };

  partitions = {
    boot = "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa";
    swap = "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb";
    root = "cccccccc-cccc-cccc-cccc-cccccccccccc";
  };

  filesystem = {
    luks = {
      stub = {
        uuid = "dddddddd-dddd-dddd-dddd-dddddddddddd";
        keyfile = "/persist/keys/stub";
      };
    };
    mount = {
      raw = { };
      harden = { };
      data = {
        "/mnt/stub" = {
          device = "/dev/mapper/stub";
          fsType = "xfs";
          options = [ "defaults" ];
        };
        "/persist/root/srv/torrents" = {
          device = "/mnt/stub/server/srv/torrents";
          fsType = "none";
          options = [ "bind" ];
        };
      };
      immutable = { };
      static = { };
    };
  };

  usbs = [
    ''id aaaa:aaaa serial "" name "STUB" hash "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa" parent-hash "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa" via-port "1-2" with-interface { 03:01:01 03:01:02 } with-connect-type "hotplug"''
  ];

  user = {
    name = "stub";
    git = {
      name = "stub";
      email = "stub@stub";
      signing-key = "/home/stub/.ssh/id_ed25519_STUB.pub";
      allowed-signers = "/home/stub/.ssh/git_allowed_signers";
    };
    sshAliases = {
      github = {
        user = "git";
        host = "github.com";
        port = 22;
        keyfile = "/home/stub/.ssh/id_ed25519_STUB";
      };
    };
  };

  localization = {
    timeZone = "UTC";
    keyboard = "us";
    locale = "en_US.UTF-8";
  };

  network = {
    resolver = {
      stamp = "sdns://AgMAAAAAAAAABzEuMC4wLjIABzEuMC4wLjIKL2Rucy1xdWVyeQ";
      home-arpa-forward = "10.0.0.3";
    };
    certificates = [ ];
    wireless = {
      enable = true;
      interface = "wlp1s0";
      ssid = "net";
      authentication = [ "SAE" ];
      gateway = "10.0.0.1";
      address = "10.0.0.2";
    };
    wireguard = {
      enable = true;
      address = "10.20.0.1";
      port = 51820;
      peers = [ ];
      allow = "10.0.0.2/32";
    };
    hostapd = {
      enable = true;
      interface = "wlp1s1";
      uplink = "eth0";
      domain = "US";
      ssid = "stub-hostapd";
      authentication = "wpa3-sae";
      address = "192.168.20.1";
    };
    wired = {
      enable = true;
      interface = "eth0";
    };
  };

  displays = {
    outputs = {
      laptop = {
        identifier = "eDP-1";
        resolution = "1920x1200";
        refresh = "60Hz";
        position = "0 0";
      };
      monitor = {
        identifier = "HDMI-A-1";
        resolution = "1920x1080";
        refresh = "60Hz";
        position = "1920 0";
      };
    };
    primary = "monitor";
  };

  features = {
    secureboot.enable = true;
    impermanence.enable = true;
  };

  modes = {
    roaming.enable = true;
    gnome.enable = true;
    pantheon.enable = true;
  };

  selfhosted = {
    searxng = {
      enable = true;
      domain = "stub.home.arpa";
    };
    vaultwarden = {
      enable = true;
      domain = "stub.home.arpa";
    };
    i2pd = {
      enable = true;
      address = "10.0.0.3";
      domain = "stub.home.arpa";
    };
    qbt = {
      enable = true;
      domain = "stub.home.arpa";
    };
    jellyfin = {
      enable = true;
      domain = "stub.home.arpa";
    };
  };

  services = {
    ssh = {
      enable = true;
      allow = "10.0.0.2/32";
      port = 22;
      trusted-keys = [
        "ssh-ed25519 AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA stub@stub"
      ];
    };
    nginx = {
      enable = true;
      allow = "10.0.0.2/32";
      config = {
        domain = "stub.home.arpa";
        acme = {
          email = "stub@stub.tld";
          ca = "10.204.11.1";
          ns = "10.204.10.1";
        };
      };
      vm = {
        debug = true;
        vcpu = 1;
        mem = 512;
      };
    };
    searxng = {
      enable = true;
      allow = "10.0.0.2/32";
      vm = {
        debug = true;
        vcpu = 1;
        mem = 512;
      };
    };
    vaultwarden = {
      enable = true;
      config.signups = true;
      allow = "10.0.0.2/32";
      vm = {
        debug = true;
        vcpu = 1;
        mem = 512;
      };
    };
    i2pd = {
      enable = true;
      allow = "10.0.0.2/32";
      vm = {
        debug = true;
        vcpu = 1;
        mem = 512;
      };
    };
    qbt = {
      enable = true;
      allow = "10.0.0.2/32";
      config.i2p = "10.204.7.2";
      vm = {
        debug = true;
        vcpu = 1;
        mem = 512;
      };
    };
    jellyfin = {
      enable = true;
      allow = "10.0.0.2/32";
      vm = {
        debug = true;
        vcpu = 2;
        mem = 2049;
      };
    };
    bind9 = {
      enable = true;
      allow = "10.0.0.2/32";
      config.home-arpa-zones = {
        "loopback.home.arpa" = "127.0.0.1";
      };
      vm = {
        debug = true;
        vcpu = 1;
        mem = 512;
      };
    };
    step-ca = {
      enable = true;
      allow = "10.0.0.2/32";
      config = {
        root = "";
        ns = "10.204.10.2";
      };
      vm = {
        debug = true;
        vcpu = 1;
        mem = 512;
      };
    };
  };

  seed = {
    enable = true;
    trusted-keys = [ "stub:AUhj6iuXNZepgij+Rsuw7w6wzx8nFNJnmkv1JaMUL9o=" ];
  };
}
