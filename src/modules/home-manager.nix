# home-manager: global settings (dotfiles, user packages, user services).
#
# This only sets up home-manager itself; it declares no users. Each user
# module (e.g. modules/omniladder.nix) adds itself to home-manager.users
# alongside its own account. sharedModules applies to every one of those
# users, so stateVersion only needs to be set once here instead of per user.
{ inputs, ... }: {
  imports = [ inputs.home-manager.nixosModules.home-manager ];

  home-manager.useGlobalPkgs = true;
  home-manager.useUserPackages = true;
  home-manager.backupFileExtension = "hm-bak";
  home-manager.extraSpecialArgs = { inherit inputs; };

  home-manager.sharedModules = [
    { home.stateVersion = "25.05"; }
  ];
}
