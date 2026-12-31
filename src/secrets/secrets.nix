# agenix rules: which public keys can decrypt each secret.
# Edit a secret with: agenix -e <name>.age (run from this directory)
let
  # Dedicated agenix key (separate from the GitHub key)
  dustin = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBv0LBSVtxsZOcdU+Ejszu+kKX0WBZTSCIRp4rpa5I+e root@Dustin-Vivobook-Nix";
  system = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOj5fIObY1S4iI5v1nWk61r8ULunzlBMrJzU0joH912N omniladder@Dustin-Vivobook-Nix";
in
{
  "github_ssh.age".publicKeys = [
    dustin
    vivobook
  ];
}
