{ self, inputs, ... }: {
  perSystem =
    {
      config,
      self',
      inputs',
      pkgs,
      system,
      ...
    }:
    {
      checks = {
        # Fails if any .nix file differs from what `nix fmt` would write.
        formatting = pkgs.runCommand "check-formatting" { } ''
          cp -r --no-preserve=mode ${self} src
          if ! ${pkgs.lib.getExe config.formatter} --ci --tree-root src; then
            echo "Nix files are not formatted. Run: nix fmt" >&2
            exit 1
          fi
          touch $out
        '';

        # Example nixosTest - uncomment when you have hosts configured
        # router-test = inputs.nixpkgs.lib.nixosTest {
        #   name = "router-basic";
        #   nodes = {
        #     router = { ... }: {
        #       imports = [ ../hosts/router ];
        #     };
        #   };
        #   testScript = ''
        #     router.wait_for_unit("multi-user.target")
        #     router.succeed("systemctl is-active nftables")
        #   '';
        # };
      };
    };
}
