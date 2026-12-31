# One dev shell per folder in packaging/, e.g. `nix develop .#py`.
#
# Each shell reads the bundle's own module, so its packages and variables are listed once, in
# packaging/<name>/default.nix. A new folder there gets a shell without editing this file.
#
# Only packages and environment variables carry over. System settings a bundle turns on
# (nix-ld) still have to come from the machine.
{ inputs, ... }: {
  perSystem =
    { pkgs, lib, ... }:
    let
      bundles = lib.attrNames (
        lib.filterAttrs (_: type: type == "directory") (builtins.readDir ../packaging)
      );

      # The NixOS options the shells read. Anything else a bundle sets is accepted and ignored.
      shellOptions = {
        freeformType = lib.types.lazyAttrsOf lib.types.anything;
        options.environment = lib.mkOption {
          default = { };
          type = lib.types.submodule {
            freeformType = lib.types.lazyAttrsOf lib.types.anything;
            options.systemPackages = lib.mkOption {
              type = lib.types.listOf lib.types.package;
              default = [ ];
            };
            options.variables = lib.mkOption {
              type = lib.types.attrsOf lib.types.str;
              default = { };
            };
          };
        };
      };

      mkBundleShell =
        name:
        let
          bundle = lib.evalModules {
            specialArgs = { inherit pkgs; };
            modules = [
              shellOptions
              "${inputs.nixpkgs}/nixos/modules/programs/java.nix" # programs.java, used by packaging/java
              ../packaging/${name}
              { my.packaging.${name}.enable = true; }
            ];
          };
          inherit (bundle.config) environment;
        in
        pkgs.mkShell {
          inherit name;
          packages = lib.unique environment.systemPackages;
          env = environment.variables;

          # Nix adds the libraries behind httpie to PYTHONPATH, where they would
          # override a project's own versions. The tools do not need it.
          shellHook = "unset PYTHONPATH PYTHONHASHSEED PYTHONNOUSERSITE";
        };
    in
    {
      devShells = lib.genAttrs bundles mkBundleShell;
    };
}
