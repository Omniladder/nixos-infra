# laptop-station: the main admin computer.
#
# Sets the features in my.features (catp-grub is the boot loader, private-ssh provides
# the host key agenix needs), the default apps, and autologin. set-default-apps.nix comes first
# in the imports, then the shared modules.
{ config, ... }: {
  imports = [
    ./set-default-apps.nix                     # sets my.default-apps (commands) and imports its schema
    ../../features/features.nix            # declares my.features
    ../../features/catp-grub               # GRUB boot loader + catp theme
    ../../features/catp-niri              # niri desktop with the catp config
    ../../features/private-ssh            # OpenSSH host key for agenix
    ../../features/git                    # git version control system
    ../../features/catp-firefox    # web browser
    ../../features/catp-alacritty  # terminal
    ../../features/omniladder-vscode     # editor (VS Code; unfree, so allowUnfree is set here)
    ../../features/catp-chromium   # web browser (secondary)
    ../../features/catp-wezterm    # terminal (secondary)
    ../../features/catp-yazi       # file explorer (secondary)
    ../../features/omniladder-nvim     # editor (secondary)
    ../../features/catp-wofi         # app launcher (Super+Space)
    ../../features/claude-code       # Claude Code CLI (unfree)
    ../../hosts/options.nix               # schema for my.hardware.*
    ../../modules/omniladder.nix          # the omniladder user
    ../../modules/autologin.nix           # greetd autologin module
    ../../modules/networking.nix          # NetworkManager for WiFi
  ];

  system.stateVersion = "25.05";

  # Modules turned on by name (see features/features.nix).
  my.features = [
    "catp-grub"
    "catp-niri"
    "private-ssh"
    "git-omniladder"
    "catp-firefox"
    "catp-alacritty"
    "omniladder-vscode"
    "catp-chromium"
    "catp-wezterm"
    "catp-yazi"
    "omniladder-nvim"
    "catp-wofi"
    "claude-code"
  ];

  # The omniladder password hash, decrypted by agenix at activation.
  #age.secrets.omniladder-password.file = ../../secrets/omniladder-password.age;

  my.omniladder = {
    enable = true;
    #passwordFile = config.age.secrets.omniladder-password.path;
  };

  my.autologin = {
    enable = true;
    user = "omniladder";
    session = "niri-session";
    # After logout, reopen niri instead of a login prompt. Change this later.
    logout = {
      command = "niri-session";
      user = "omniladder";
    };
  };

  # Grant NetworkManager permissions to omniladder
  my.networking.users = [ "omniladder" ];
}
