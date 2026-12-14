# agenix rules: which public keys can decrypt each secret.
# Edit a secret with: agenix -e <name>.age (run from this directory)
let
  # Dedicated agenix key (separate from the GitHub key)
  dustin = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPtEHklOUALbbkG8pKkKiRI7RDSC+ud+UJGBe/Aqdbaj";
  system = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMVQkIYur5fASZUbLhPXl+oOllhdKuURkkxjJGukVTo+";
in {
  # Hashed password for the omniladder user (agenix decrypts it at activation).
  # Host keys go in this list after the machine is installed with NixOS.
  "omniladder-password.age".publicKeys = [ dustin system ];
}
