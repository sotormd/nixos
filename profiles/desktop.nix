{ self, ... }:

let
  inherit (self.nixosModules.modules)
    apps
    boot
    services
    sway
    ;
in
{
  imports = [
    apps.brave
    apps.dev
    apps.emacs
    apps.foot
    apps.git
    apps.i2p-browser
    apps.inkscape
    apps.mousepad
    apps.mpv
    apps.sandbox
    apps.thunar
    apps.zathura
    boot.bluetooth
    services.blueman
    services.distrobox
    services.libvirtd
    services.pipewire
    sway.cage
    sway.dunst
    sway.gtk
    sway.packages
    sway.rofi
    sway.scripts
    sway.swaylock
    sway.swaywm
    sway.waybar
  ];
}
