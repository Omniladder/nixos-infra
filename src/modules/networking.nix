# Shared networking configuration for all workstations
# Enables WiFi and basic connectivity
{ config, lib, ... }: {
  options.my.networking.users = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [ ];
    description = "List of users who can manage NetworkManager connections";
    example = [
      "omniladder"
      "alice"
    ];
  };

  config = {
    # Enable NetworkManager for WiFi and connection management
    networking.networkmanager.enable = true;

    # Use systemd-resolved for DNS
    services.resolved.enable = true;

    # Fallback DNS servers (Cloudflare and Google)
    networking.nameservers = [
      "1.1.1.1"
      "8.8.8.8"
    ];

    # Allow specified users to manage connections via NetworkManager
    users.users = lib.attrsets.genAttrs config.my.networking.users (user: {
      extraGroups = [ "networkmanager" ];
    });
  };
}
