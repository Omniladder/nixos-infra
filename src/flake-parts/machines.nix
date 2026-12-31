# Machines this flake builds: one nixosConfiguration per machine.
{ self, inputs, ... }: {
  flake.nixosConfigurations = {
    # Main admin computer: laptop-station role on the ASUS Vivobook hardware
    Vivobook = inputs.nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = { inherit inputs self; };
      modules = [
        # Enable Flakes and such per system
        {
          nix.settings.experimental-features = [
            "nix-command"
            "flakes"
          ];
        }

        # Per-system modules (flake inputs)
        inputs.agenix.nixosModules.default
        inputs.disko.nixosModules.disko # declares disko.devices
        inputs.nixos-facter-modules.nixosModules.facter # declares facter.reportPath
        inputs.nix-index-database.nixosModules.default # declares programs.nix-index-database
        ../modules/home-manager.nix # per-user config (home-manager)

        # This machine and its role (the role imports the shared modules)
        ../hosts/vivobook/hardware.nix # this machine's values
        ../hosts/vivobook/disk-vivobook.nix # this machine's disk layout
        ../roles/laptop-station
        {
          networking.hostName = "Dustin-Vivobook-Nix";
          time.timeZone = "America/New_York";
        }
      ];
    };
  };
}
