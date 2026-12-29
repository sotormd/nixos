{
  config,
  inputs,
  pkgs,
  ...
}:

let

  # brave preferences
  preferences = pkgs.callPackage ./preferences.nix { };

  # brave executable
  executable = pkgs.callPackage ./executable.nix { inherit preferences; };

  # start script
  start = pkgs.callPackage ./start.nix {
    inherit executable;
    inherit (config) vars;
  };

  # homepage
  homepage = pkgs.callPackage ./home.nix { inherit (config) vars; };

  # brave enterprise policies
  policies = pkgs.callPackage ./policies.nix {
    inherit homepage;
    inherit (config) vars;
  };

  # brave local state
  state = pkgs.callPackage ./state.nix { };

  # bubblewrap jail
  jail = pkgs.callPackage ./bubblewrap.nix {
    inherit
      inputs
      policies
      start
      state
      ;
    inherit (config) vars;
  };

  # logging
  logger = pkgs.callPackage ./logger.nix { inherit jail; };

  # final package
  package = pkgs.callPackage ./package.nix { inherit executable logger; };

in
{
  users.users.${config.vars.user.name}.packages = [ package ];
  nixpkgs.overlays = [ (_: _: { brave0 = package; }) ];
}
