# private-ssh feature: OpenSSH for private access. Turns on when "private-ssh" is in my.features.
#
# The host key it generates (/etc/ssh/ssh_host_ed25519_key) is what agenix decrypts secrets with,
# so machines that use agenix need this feature. The firewall stays closed: open it only when
# remote access is needed.
{ config, lib, ... }:
let
  enabled = lib.elem "private-ssh" config.my.features;
in
{
  config = lib.mkIf enabled {
    services.openssh = {
      enable = true;
      openFirewall = false;
    };
  };
}
