# laptop-station: the main admin computer.
#
# Sets the features in my.features (catp-grub is the boot loader, private-ssh provides
# the host key agenix needs), the default apps. set-default-apps.nix comes first
# in the imports, then the shared modules.
{ config, pkgs, ... }: {
  imports = [
    ./set-default-apps.nix # sets my.default-apps (commands) and imports its schema
    ../../features/features.nix # declares my.features
    ../../features/catp-grub # GRUB boot loader + catp theme
    ../../features/sunset-niri # niri desktop, sunset-wallpaper theme
    ../../features/private-ssh # OpenSSH host key for agenix
    ../../features/omniladder-git # git version control system
    ../../features/catp-alacritty # terminal (secondary)
    ../../features/omniladder-vscode # editor (secondary; VS Code, unfree, so allowUnfree is set here)
    ../../features/catp-wezterm # terminal
    ../../features/catp-tmux # terminal multiplexer
    ../../features/catp-yazi # file explorer
    ../../features/catp-nautilus # backup file explorer, graphical
    ../../features/omniladder-nvim # editor (default, see set-default-apps.nix)
    ../../features/omniladder-zsh # login shell
    ../../features/sunset-wofi # app launcher (Super+Space)
    ../../features/sunset-hyprlock # lock screen (hyprlock) in the sunset theme
    ../../features/catp-wlogout # logout/power screen (wlogout) in the catp theme; opened by the waybar power button
    ../../features/sway-idle # idle lock, display off, suspend (lock = default screenLock)
    ../../features/catp-gtk # GTK apps in the catp palette
    ../../features/catp-qt # Qt apps in the catp palette
    ../../features/omniladder-claude # Claude Code CLI (via claude-code-nix, not nixpkgs) + TUI preference (fullscreen)
    ../../features/catp-eww # eww desktop widget (stats panel + power buttons)
    ../../features/catp-waybar # top bar (launcher, workspaces, clock, volume, brightness, network, battery)
    ../../features/catp-swaync # notification daemon + center (swaync) in the catp theme
    ../../features/catp-sddm # SDDM login screen + catp theme
    ../../features/cliphist # clipboard history (Super+Ctrl+V)
    ../../features/displaylink # DisplayLink USB display driver (needs the zip in the store; see the feature)
    ../../features/direnv # enters a project's dev shell on cd; use-py etc. set it up
    ../../features/podman # containers (podman, plus docker as an alias)
    ../../features/omniladder-nirimon # nirimon niri monitor layout TUI, personal (omniladder user only)
    ../../hosts/options.nix # schema for my.hardware.*
    ../../modules/omniladder.nix # the omniladder user
    ../../modules/fkeys.nix # Fn-row keys: volume, mic, brightness, kbd backlight, media
    ../../modules/hyper-keys.nix # Hyper (Caps Lock) H/J/K/L + arrows as Home, End, Page Down, Page Up
    ../../modules/networking.nix # NetworkManager for WiFi
    ../../modules/power-management.nix # TLP + thermald battery/thermal tuning
    ../../modules/maintenance.nix # Nix GC, store optimise, boot menu limit, fwupd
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
    pkgs.firefox # web browser (default, see set-default-apps.nix)
    pkgs.chromium # web browser (secondary)
    pkgs.spotify
    pkgs.spotify-player
    pkgs.bluetuith
    pkgs.wiremix # TUI sound mixer: pick the output device (PipeWire)
    pkgs.vesktop
    pkgs.fastfetch
    # wpctl and brightnessctl are also used by the niri volume/brightness binds.
    # The catp-eww widget brings its own tools (see features/catp-eww).
    pkgs.brightnessctl
    pkgs.wireplumber # wpctl

    # Basic tools that other programs, install scripts and editor plugins expect to find.
    # gcc comes from features/omniladder-nvim too; it is listed here so it does not depend on that.
    pkgs.gcc
    pkgs.gnumake
    pkgs.cmake
    pkgs.pkg-config
    pkgs.nodejs # node, npm, npx
    pkgs.python3
    pkgs.unzip
    pkgs.zip
    pkgs.wget
    pkgs.jq
    pkgs.fd
    pkgs.file
    pkgs.tree
  ];

  # Lets ordinary prebuilt Linux programs run (npm packages, language servers from Mason, downloaded
  # binaries). NixOS has no standard dynamic loader, so without this they fail with "No such file".
  programs.nix-ld.enable = true;

  # comma: ", <program>" runs a program once without installing it, e.g. ", cowsay hi". Typing a
  # command that is not installed also lists the packages that have it.
  programs.nix-index-database.comma.enable = true;

  # `switch` rebuilds this laptop from the local checkout (see switch.sh). Run with bash,
  # not sh: the script uses bash-only options (pipefail) and fails under dash.
  environment.shellAliases.switch = "bash $HOME/nixos-infra/switch.sh Vivobook";

  # Modules turned on by name (see features/features.nix).
  my.features = [
    "catp-grub"
    "sunset-niri"
    "private-ssh"
    "omniladder-git"
    "catp-alacritty"
    "omniladder-vscode"
    "catp-wezterm"
    "catp-tmux"
    "catp-yazi"
    "catp-nautilus"
    "omniladder-nvim"
    "omniladder-zsh"
    "sunset-wofi"
    "sunset-hyprlock"
    "catp-wlogout"
    "sway-idle"
    "omniladder-claude"
    "catp-eww"
    "catp-waybar"
    "catp-swaync"
    "catp-gtk"
    "catp-qt"
    "catp-sddm"
    "cliphist"
    "displaylink"
    "direnv"
    "podman"
    "omniladder-nirimon"
  ];

  my.fkeys.enable = true;
  my.hyperKeys.enable = true;

  # Idle handling (features/sway-idle): lock with the same command as Super+\, and turn the
  # displays off with niri after 10 minutes idle. niri is not on the swayidle service's PATH.
  my.sway-idle.displayOffCommand = "${config.programs.niri.package}/bin/niri msg action power-off-monitors";

  # The waybar power button opens the power menu (features/catp-wlogout).
  my.catp-waybar.powerCommand = config.my.default-apps.powerMenu;

  # Soteria, the polkit agent: shows the password window when a graphical app asks for admin
  # rights. niri does not come with one, and without it those requests just fail.
  security.soteria.enable = true;

  # Dark mode by default: the desktop-wide preference (color-scheme) that GTK apps, Firefox,
  # Chromium and websites follow. The GTK theme and colors come from features/catp-gtk.
  home-manager.sharedModules = [
    {
      gtk = {
        enable = true;
        colorScheme = "dark";
      };
    }
  ];

  # The omniladder password hash, decrypted by agenix at activation.
  #age.secrets.omniladder-password.file = ../../secrets/omniladder-password.age;

  my.omniladder = {
    enable = true;
  };

  # Log in automatically at boot; the LUKS passphrase already guards a powered-off laptop.
  # relogin = false: this happens once per boot, so logging out shows the SDDM login screen.
  services.displayManager = {
    autoLogin = {
      enable = true;
      user = "omniladder";
    };
    sddm.autoLogin.relogin = false;
  };

  # Grant NetworkManager permissions to omniladder
  my.networking.users = [ "omniladder" ];

  # "video" lets catp-eww change brightness (see features/catp-eww).
  users.users.omniladder.extraGroups = [ "video" ];
}
