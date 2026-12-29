# Server Usage

This document covers using the Server role.

# Contents

1. [System Maintenance](#system-maintenance)
2. [Bind Mounts and External Disks](#bind-mounts-and-external-disks)
3. [Services](#services)
4. [Service Virtual Machines](#service-virtual-machines)
5. [Networking](#networking)
6. [Further Reading](#further-reading)

# System Maintenance

## Routine Tasks

Routine tasks such as updating the flake, switching configurations,
garbage-collecting, and editing variables & secrets are handled through the
bespoke unified `nixos(1)` wrapper CLI.

Manpage:

```bash
man nixos
```

See [CLI Documentation](../cli.md) for the full command reference and workflow
examples.

## Variables and Secrets

The flake uses variables for device-specific configuration.

For example, server services can be configured and external drives can be
mounted via the variables file. To edit the variables file:

```bash
nixos edit vars
```

The flake uses secrets (via `sops`) for sensitive information.

For example, the hashed user password, the network PSK, the DuckDNS API key,
etc. are configured via `sops`. To edit the sops file:

```bash
nixos edit sops
```

# Bind Mounts and External Disks

The variables file can be used to create bind mounts, which can be used to put
files in expected data directories from external disks.

See [Additional Disks and Mounts](../filesystems.md#additional-disks-and-mounts)
for more information.

# Services

The following services are available:

- [SSH Server](#ssh-server)
- [NGINX](#nginx)
- [SearXNG](#searxng)
- [Vaultwarden](#vaultwarden)
- [I2PD](#i2pd)
- [qBittorrent](#qbittorrent)
- [Jellyfin](#jellyfin)
- [Bind9](#bind9)
- [Step-CA](#step-ca)

## SSH Server

OpenSSH secure shell daemon with a hardened configuration. SSH is also required
for [seeding](../cli.md#build-remote-closures) the current machine.

OpenSSH runs on the Host.

### Enabling

Enabled using `vars.services.ssh.enable`.

### Ports

Open on LAN to the private CIDR defined by `vars.services.ssh.allow`:

1. `vars.services.ssh.port`

### Keys

Trusted public keys are defined in `vars.services.ssh.trusted-keys`.

Host keys are generated and stored under `/etc/ssh`.

### Access Control

Access control is enforced in the following places:

Clients must satisfy ALL of:

- in the private LAN CIDR defined by `vars.services.ssh.allow`, for nftables
  filtering on LAN
- public key in `vars.services.ssh.trusted-keys`, for OpenSSH authorization

### Example Variables Configuration

For `vars.services.ssh`

```nix
{
  enable = true;
  port = 2136; # nonstandard port
  trusted-keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIM4BfT6bp+fl83TyrSFAerXpAq6AVmVlfUnfnPU3jHHY example@example"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIH+iL2MFXNyxd3Hu6akfdOBeI6HYWE4R0LTBScTHCoyH example@example"
  ];
  allow = "10.0.0.4/31"; # allow 10.0.0.4 and 10.0.0.5
}
```

## NGINX

Web server and reverse proxy.

NGINX runs in a svcvm. See [Service Virtual Machines](#service-virtual-machines) for more information.

### Enabling

Enabled using `vars.services.nginx.enable`.

### Ports

Open on WireGuard to private CIDR defined by `vars.services.nginx.allow`:

1. `443` https

### Domain

The NGINX web server is hosted at `https://$HOSTNAME.home.arpa`.

Certificates are renewed using ACME (using lego and rfc2136 dnsupdate DNS-01), which stores them in `/var/lib/acme`.
The domain name of the certificate authority to contact is declared using `vars.services.nginx.config.ca`. This can be
set to `ca.svcvm.home.arpa` to use the local Step-CA instance (if enabled). Otherwise, it should be set to
`ca.$someOtherHost.home.arpa`. The NGINX svcvm resolves this domain name by contacting the Bind9 name server at
`vars.network.resolver.home-arpa`. This Bind9 instance is also used for the DNS-01 challenge. lego also requires a Bind9
TSIG key, which is stored using SOPS.

### Locations

`$domain` refers to the domain name, `$HOSTNAME.home.arpa`.

| Location              | Name                  | Description                 | Allowed private CIDR              | Available If                       |
| --------------------- | --------------------- | --------------------------- | --------------------------------- | ---------------------------------- |
| `static.$domain`      | Static serve          | `/srv/static`               | -                                 | always                             |
| `searxng.$domain`     | SearXNG               | Search engine               | `vars.services.searxng.allow`     | `vars.services.searxng.enable`     |
| `vaultwarden.$domain` | Vaultwarden web vault | Password manager            | `vars.services.vaultwarden.allow` | `vars.services.vaultwarden.enable` |
| `i2pd.$domain`        | I2PD web console      | Invisible Internet Protocol | `vars.services.i2pd.allow`        | `vars.services.i2pd.enable`        |
| `qbt.$domain`         | qBittorrent webui     | Bittorrent client           | `vars.services.qbt.allow`         | `vars.services.qbt.enable`         |
| `torrents.$domain`    | qBittorrent torrents  | Torrents in `/srv/torrents` | `vars.services.qbt.allow`         | `vars.services.qbt.enable`         |
| `jellyfin.$domain`    | Jellyfin web interfae | Media server                | `vars.services.jellyfin.allow`    | `vars.services.jellyfin.enable`    |
| `media.$domain`       | Jellyfin media        | Media in `/srv/media`       | `vars.services.jellyfin.allow`    | `vars.services.jellyfin.enable`    |
| `ca.$domain`          | Step-CA               | Certificate Authority       | `vars.services.step-ca.allow`     | `vars.services.step-ca.enable`     |

`torrents.$domain` and `media.$domain` are pages with `autoindex on`.

Note that NGINX itself is open to `vars.services.nginx.allow` only.

### Access Control

Access control is enforced in the following places:

Clients must satisfy ALL of:

- in the private LAN CIDR defined by `vars.network.wireguard.allow`, for
  nftables filtering on LAN
- declared as a peer with public key in `vars.network.wireguard.peers`, for
  WireGuard tunnelling
- in the private WireGuard CIDR defined by `vars.services.nginx.allow`, for
  nftables filtering on WireGuard
- in the private WireGuard CIDR defined by `vars.services.<name>.allow` for
  specific [locations](#locations), for NGINX allow rules

## SearXNG

Fast, private metasearch engine.

SearXNG runs in a svcvm. See [Service Virtual Machines](#service-virtual-machines) for more information.

### Enabling

Enabled using `vars.services.searxng.enable`.

### Search Engines

The following search engines are enabled by default on the general tab:

1. DuckDuckGo
2. Google
3. Startpage
4. Wikipedia

The following search engines are enabled by default on the images tab:

1. DuckDuckGo
2. Google
3. Startpage

### Key

Requires a secret key which is stored using SOPS.

### Access Control

Access control is enforced in the following places:

Clients must satisfy ALL of:

- in the private LAN CIDR defined by `vars.network.wireguard.allow`, for
  nftables filtering on LAN
- declared as a peer with public key in `vars.network.wireguard.peers`, for
  WireGuard tunnelling
- in the private WireGuard CIDR defined by `vars.services.nginx.allow`, for
  nftables filtering on WireGuard
- in the private WireGuard CIDR defined by `vars.services.searxng.allow`, for
  NGINX allow rules

## Vaultwarden

Password manager.

Vaultwarden runs in a svcvm. See [Service Virtual Machines](#service-virtual-machines) for more information.

### Enabling

Enabled using `vars.services.vaultwarden.enable`.

### Vault

The vault is stored at `/var/lib/bitwarden_rs`.

### Access Control

Access control is enforced in the following places:

Clients must satisfy ALL of:

- in the private LAN CIDR defined by `vars.network.wireguard.allow`, for
  nftables filtering on LAN
- declared as a peer with public key in `vars.network.wireguard.peers`, for
  WireGuard tunnelling
- in the private WireGuard CIDR defined by `vars.services.nginx.allow`, for
  nftables filtering on WireGuard
- in the private WireGuard CIDR defined by `vars.services.vaultwarden.allow`,
  for NGINX allow rules

## I2PD

Router for the I2P network.

I2PD runs in a svcvm. See [Service Virtual Machines](#service-virtual-machines) for more information.

### Enabling

Enabled using `vars.services.i2pd.enable`.

### Ports

Open on WireGuard to the private CIDR defined by `vars.services.i2pd.allow`:

1. `7656` SAM

2. `4444` HTTP proxy

### Data

Data is stored under `/var/lib/i2pd`.

### Access Control

Access control is enforced in the following places:

For webconsole:

Clients must satisfy ALL of:

- in the private LAN CIDR defined by `vars.network.wireguard.allow`, for
  nftables filtering on LAN
- declared as a peer with public key in `vars.network.wireguard.peers`, for
  WireGuard tunnelling
- in the private WireGuard CIDR defined by `vars.services.nginx.allow`, for
  nftables filtering on WireGuard
- in the private WireGuard CIDR defined by `vars.services.i2pd.allow`, for NGINX
  allow rules

For SAM & HTTP proxy:

Clients must satisfy ALL of:

- in the private LAN CIDR defined by `vars.network.wireguard.allow`, for
  nftables filtering on LAN
- declared as a peer with public key in `vars.network.wireguard.peers`, for
  WireGuard tunnelling
- in the private WireGuard CIDR defined by `vars.services.i2pd.allow`, for
  nftables filtering on WireGuard

## qBittorrent

Web interface for the qBittorrent bittorrent client.

qBittorrent runs in a svcvm. See [Service Virtual Machines](#service-virtual-machines) for more information.

### Enabling

Enabled using `vars.services.qbt.enable`.

### I2P

The I2PD router to use is declared using `vars.services.qbt.config.i2p`. This can be set to
`i2pd.svcvm.home.arpa` to use the local I2PD instance (if enabled). Otherwise, this should be set to
`i2pd.someotherhost.home.arpa`.

qBittorrent exclusively utilizes I2P for networking, using both SAM and HTTP proxy.

### Data

Data is stored under `/var/lib/qbt`.

### Torrents

Default torrent download directory is `/srv/torrents/downloads`.

Additionally, two categories are created: Movies and TV.

Default download directory for Movies is: `/srv/torrents/movies`.

Default download directory for TV is: `/srv/torrents/tv`.

The entirety of `/srv/torrents` can be viewed at the NGINX location
`https://torrents.$HOSTNAME.home.arpa`.

### Initial Setup

qBittorrent will initially start with username `admin` and a random password.
Check the service status for the password. Since qBittorrent runs in a svcvm, ssh into
the svcvm first.

```bash
svcvm ssh qbt
systemctl status qbt
```

Then, in the web ui under `Tools > Options > WebUI > Authentication` set a username
and password.

### Access Control

Access control is enforced in the following places:

Clients must satisfy ALL of:

- in the private LAN CIDR defined by `vars.network.wireguard.allow`, for
  nftables filtering on LAN
- declared as a peer with public key in `vars.network.wireguard.peers`, for
  WireGuard tunnelling
- in the private WireGuard CIDR defined by `vars.services.nginx.allow`, for
  nftables filtering on WireGuard
- in the private WireGuard CIDR defined by `vars.services.qbt.allow`, for NGINX
  allow rules

## Jellyfin

Jellyfin media server.

Jellyfin runs in a svcvm. See [Service Virtual Machines](#service-virtual-machines) for more information.

### Enabling

Enabled using `vars.services.jellyfin.enable`.

### Data

Data is stored under `/var/lib/jellyfin`. Cache is stored under `/var/cache/jellyfin`.

### Media

By default, the `/srv/media` volume is always shared. If [qBittorrent](#qbittorrent) is enabled,
then `/srv/torrents` is also shared (read-only).

The entirety of `/srv/media` can be viewed at NGINX location `https://media.$HOSTNAME.home.arpa`.

### Access Control

Access control is enforced in the following places:

Clients must satisfy ALL of:

- in the private LAN CIDR defined by `vars.network.wireguard.allow`, for
  nftables filtering on LAN
- declared as a peer with public key in `vars.network.wireguard.peers`, for
  WireGuard tunnelling
- in the private WireGuard CIDR defined by `vars.services.nginx.allow`, for
  nftables filtering on WireGuard
- in the private WireGuard CIDR defined by `vars.services.jellyfin.allow`, for NGINX
  allow rules

## Bind9

Bind9 is an authoritative name server.

Bind9 runs in a svcvm, see [Service Virutal Machines](#service-virtual-machines) for more information.

### Enabling

Enabled using `vars.services.bind9.enable`.

### home.arpa Zone Entries

The following A entries are created by default:

| Domain                        | Address                          |
| ----------------------------- | -------------------------------- |
| `loopback.home.arpa`          | `127.0.0.1`                      |
| `$HOSTNAME.home.arpa`         | `vars.network.wireguard.address` |
| `*.$HOSTNAME.home.arpa`       | `vars.network.wireguard.address` |
| `nginx.svcvm.home.arpa`       | `10.204.4.2`                     |
| `searxng.svcvm.home.arpa`     | `10.204.5.2`                     |
| `vaultwarden.svcvm.home.arpa` | `10.204.6.2`                     |
| `i2pd.svcvm.home.arpa`        | `10.204.7.2`                     |
| `qbt.svcvm.home.arpa`         | `10.204.8.2`                     |
| `jellyfin.svcvm.home.arpa`    | `10.204.9.2`                     |
| `bind9.svcvm.home.arpa`       | `10.204.10.2`                    |
| `ca.svcvm.home.arpa`          | `10.204.11.2`                    |

Additional entries can be added using `vars.services.bind9.config.home-arpa-zones`.
This attrset is combined with the default entries using the `//` operator, so default entries
can be overriden here.

### Access Control

Access control is enforced in the following places:

Clients must satisfy ALL of:

- in the private LAN CIDR defined by `vars.network.wireguard.allow`, for
  nftables filtering on LAN
- declared as a peer with public key in `vars.network.wireguard.peers`, for
  WireGuard tunnelling
- in the private WireGuard CIDR defined by `vars.services.bind9.allow`, for
  nftables filtering on WireGuard

## Step-CA

Step-CA is a certificate authority.

Step-CA runs in a svcvm, see [Service Virtual Machines](#service-virtual-machines) for more information.

### Enabling

Enabled using `vars.services.step-ca.enable`.

### Certificates

The root public certificate is declared using `vars.services.step-ca.config.root`.

The root key and password are stored using SOPS.

On clients, to fetch the roots:

```
curl -k https://ca.$server-hostname.home.arpa/roots.pem
```

> `-k` because this certificate is not trusted yet.

### Access Control

Access control is enforced in the following places:

Clients must satisfy ALL of:

- in the private LAN CIDR defined by `vars.network.wireguard.allow`, for
  nftables filtering on LAN
- declared as a peer with public key in `vars.network.wireguard.peers`, for
  WireGuard tunnelling
- in the private WireGuard CIDR defined by `vars.services.nginx.allow`, for
  nftables filtering on WireGuard
- in the private WireGuard CIDR defined by `vars.services.step-ca.allow`, for NGINX
  allow rules

# Service Virtual Machines

Several services run in [svcvm](https://github.com/sotormd/svcvm) QEMU `microvm`
machines. Each svcvm guest uses its own interface and runs behind NAT. Rather
than being bridged, the VMs use a
[routed network model](https://microvm-nix.github.io/microvm.nix/routed-network.html)
with TAP interfaces and nftables for NAT.

The nftables firewall is used to allow restricted access to required regions.
See [Firewall](../security.md#firewall) for more information.

| svcvm Guest   | (internal) IP Address | Interface | Gateway       |
| ------------- | --------------------- | --------- | ------------- |
| `nginx`       | `10.204.4.2`          | `svcvm4`  | `10.204.4.1`  |
| `searxng`     | `10.204.5.2`          | `svcvm5`  | `10.204.5.1`  |
| `vaultwarden` | `10.204.6.2`          | `svcvm6`  | `10.204.6.1`  |
| `i2pd`        | `10.204.7.2`          | `svcvm7`  | `10.204.7.1`  |
| `qbt`         | `10.204.8.2`          | `svcvm8`  | `10.204.8.1`  |
| `jellyfin`    | `10.204.9.2`          | `svcvm9`  | `10.204.9.1`  |
| `bind9`       | `10.204.10.2`         | `svcvm10` | `10.204.10.1` |
| `step-ca`     | `10.204.11.2`         | `svcvm11` | `10.204.11.1` |

Each svcvm guest can be manually started/stopped/restarted using the `svcvm`
CLI. For example:

```bash
svcvm start i2pd
svcvm stop qbt
svcvm restart searxng
```

It is possible to SSH into the svcvm guests using VSOCK from the host with the
root password `toor` if the corresponding `vars.services.<name>.vm.debug` is set to
`true`. For example, if `vars.services.nginx.debug` is set to `true`:

```bash
svcvm ssh nginx
```

The svcvm resources can be set using `vars.services.<name>.vm.{vcpu,mem}`.

# Networking

Networking is configured using `vars.network`.

1. [DNS](#dns)
1. [Wireless](#wireless)
1. [WireGuard](#wireguard)

## DNS

dnscrypt-proxy is used for DoH, along with an additional
[StevenBlack](https://github.com/stevenblack/hosts) blocklist.

Queries for `*.home.arpa` are forwarded to the
`vars.network.resolver.home-arpa` address.

Listens on loopback `127.0.0.1`:

1. `53/tcp` dns
2. `53/udp` dns

These ports are also opened on:

1. svcvm gateways for SearXNG and Jellyfin, if enabled

## Wireless

Wireless networking is configured using `vars.network.wireless`, this is always
enabled and is the default interface used for all purposes, including serving
services.

Static addresses are used instead of DHCP. This is configured using
`vars.network.wireless.{gateway,address}`.

The SSID is configured using `vars.network.wireless.ssid` and the PSK is stored
using SOPS.

```nix
{
  # wpa_supplicant wireless networking
  wireless = {

    # wireless NIC identifier
    interface = "wlp1s0";

    # wireless network ssid
    # password is stored using sops-nix
    ssid = "example";

    # wireless network authentication protocols
    authentication = [ "SAE" ];

    # wireless network gateway
    gateway = "10.0.0.1";

    # static IP address
    address = "10.0.0.2";

  };
}
```

This `interface` and `address` is also used by nftables to control access to
services.

## WireGuard

Services are exposed using WireGuard over LAN. WireGuard is configured in the
variables file under `vars.network.wireguard`.

Example configuration for Server (`10.20.0.1` on wireguard) with a single peer
Workstation (`10.20.0.2` on wireguard, `10.0.0.2` on LAN):

```nix
{
  # wireguard vpn
  wireguard = {

    # wireguard address
    address = "10.20.0.1";

    # wireguard port
    port = 51820;

    # wireguard peers
    peers = [
      {
        PublicKey = "F3625gAtaFYmIl8Od3DaR+FWZYukzlkHNHZCuNAR0A4=";
        AllowedIPs = "10.20.0.2/32";
        PersistentKeepalive = 25;
      }
    ];

    # private CIDR (LAN) to allow
    # used by nftables only
    allow = "10.0.0.2/32";

  };
}
```

Multiple peers can be added like this. The individual
`vars.services.<name>.allow` CIDRs can then be set to WireGuard peer CIDRs.

The Server has to be declared as a peer on the Workstation as well.

# Further Reading

- [Security Features](../security.md)
- [Filesystem and Impermanence Documentation](../filesystems.md)
- [CLI Documentation](../cli.md)
