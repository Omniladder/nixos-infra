# laptop-station: the main admin computer.
#
# Sets the features in my.features (catp-grub is the boot loader, private-ssh provides
# the host key agenix needs), the default apps, and autologin. set-default-apps.nix comes first
# in the imports, then the shared modules.
{ config, pkgs, ... }: {
  imports = [
    ./set-default-apps.nix                     # sets my.default-apps (commands) and imports its schema
    ../../features/features.nix            # declares my.features
    ../../features/catp-grub               # GRUB boot loader + catp theme
    ../../features/sunset-niri             # niri desktop, sunset-wallpaper theme
    ../../features/private-ssh            # OpenSSH host key for agenix
    ../../features/omniladder-git         # git version control system
    ../../features/catp-firefox    # web browser
    ../../features/catp-alacritty  # terminal (secondary)
    ../../features/omniladder-vscode     # editor (VS Code; unfree, so allowUnfree is set here)
    ../../features/catp-chromium   # web browser (secondary)
    ../../features/catp-wezterm    # terminal
    ../../features/catp-tmux       # terminal multiplexer
    ../../features/catp-yazi       # file explorer (secondary)
    ../../features/omniladder-nvim     # editor (secondary)
    ../../features/omniladder-zsh      # login shell
    ../../features/sunset-wofi       # app launcher (Super+Space)
    ../../features/omniladder-claude  # Claude Code CLI (via claude-code-nix, not nixpkgs) + TUI preference (fullscreen)
    ../../features/catp-eww           # eww desktop widget (stats panel + power buttons)
    ../../hosts/options.nix               # schema for my.hardware.*
    ../../modules/omniladder.nix          # the omniladder user
    ../../modules/autologin.nix           # greetd autologin module
    ../../modules/networking.nix          # NetworkManager for WiFi
    ../../modules/power-management.nix    # TLP + thermald battery/thermal tuning
    ../../modules/maintenance.nix         # Nix GC, store optimise, boot menu limit, fwupd
  ];

  system.stateVersion = "25.05";

  # wl-copy/wl-paste for the Wayland clipboard (niri session); terminal apps
  # (e.g. Claude Code's TUI) can't paste without it.
  #
  # The rest here are raw installs (no feature, just the package) carried over
  # from the old CatP packages.nix: spotify-player and bluetuith are TUIs,
  # vesktop is a Discord client, fastfetch is a system-info fetcher. spotify is
  # the official GUI client (unfree; allowUnfree already set by the vscode
  # feature above).
  environment.systemPackages = [
    pkgs.wl-clipboard
    pkgs.spotify
    pkgs.spotify-player
    pkgs.bluetuith
    pkgs.vesktop
    pkgs.fastfetch
    # wpctl and brightnessctl are also used by the niri volume/brightness binds.
    # The catp-eww widget brings its own tools (see features/catp-eww).
    pkgs.brightnessctl
    pkgs.wireplumber      # wpctl
  ];

  # Modules turned on by name (see features/features.nix).
  my.features = [
    "catp-grub"
    "sunset-niri"
    "private-ssh"
    "omniladder-git"
    "catp-firefox"
    "catp-alacritty"
    "omniladder-vscode"
    "catp-chromium"
    "catp-wezterm"
    "catp-tmux"
    "catp-yazi"
    "omniladder-nvim"
    "omniladder-zsh"
    "sunset-wofi"
    "omniladder-claude"
    "catp-eww"
  ];

  # The omniladder password hash, decrypted by agenix at activation.
  #age.secrets.omniladder-password.file = ../../secrets/omniladder-password.age;

  my.omniladder = {
    enable = true;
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

  # "video" lets catp-eww change brightness (see features/catp-eww).
  users.users.omniladder.extraGroups = [ "video" ];
}
