{ self, inputs, ... }: {
  perSystem = { config, self', inputs', pkgs, system, ... }: {
    checks = {
      # Example check - runs formatter on all Nix files
      formatting = pkgs.runCommand "check-formatting" {
        buildInputs = [ pkgs.nixfmt-rfc-style ];
      } ''
        echo "Checking Nix formatting..."
        # Add actual formatting checks here when ready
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
