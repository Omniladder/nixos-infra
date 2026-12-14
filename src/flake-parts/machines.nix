# Machines this flake builds: one nixosConfiguration per machine.
{ self, inputs, ... }: {
  flake.nixosConfigurations = {
    # Main admin computer: laptop-station role on the ASUS Vivobook hardware
    Dustin-Vivobook-Nix = inputs.nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = { inherit inputs self; };
      modules = [
        # Per-system modules (flake inputs)
        inputs.agenix.nixosModules.default
        inputs.disko.nixosModules.disko                  # declares disko.devices
        inputs.nixos-facter-modules.nixosModules.facter  # declares facter.reportPath

        # This machine and its role (the role imports the shared modules)
        ../hosts/vivobook/hardware.nix         # this machine's values
        ../hosts/vivobook/disk-vivobook.nix    # this machine's disk layout
        ../roles/laptop-station
        { networking.hostName = "Dustin-Vivobook-Nix"; }
      ];
    };
  };
}
