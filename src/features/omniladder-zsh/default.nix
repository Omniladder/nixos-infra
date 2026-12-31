# omniladder-zsh feature: zsh, the login shell.
# Turns on when "omniladder-zsh" is in my.features.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  enabled = lib.elem "omniladder-zsh" config.my.features;
  tmuxEnabled = lib.elem "catp-tmux" config.my.features;
in
{
  config = lib.mkIf enabled {
    # Registers zsh as a valid login shell (/etc/shells) and sets up
    # system-wide completion.
    programs.zsh.enable = true;
    users.users.omniladder.shell = pkgs.zsh;

    # CLICOLOR is a BSD/macOS-era convention carried over from the old CatP
    # config; harmless here, kept for muscle memory.
    environment.variables.CLICOLOR = "1";

    home-manager.sharedModules = [
      {
        programs.zsh = {
          enable = true;
          autocd = true;
          autosuggestion.enable = true;
          syntaxHighlighting.enable = true;
          enableCompletion = true;

          shellAliases.config = "cd $HOME/nixos-infra";
          # Reloads the shell config, e.g. after a switch. A new default shell instead of "source ~/.zshrc", because
          # most aliases live in /etc/zshrc, which only loads once per shell.
          shellAliases.refresh = "exec $SHELL";

          history = {
            size = 10000;
            save = 10000;
            ignoreDups = true;
            share = true;
          };

          # Theme: powerlevel10k, sourced by the plugins mechanism below.
          # ~/.p10k.zsh (copied from the old CatP config) holds its settings.
          plugins = [
            {
              name = "zsh-autopair";
              src = pkgs.zsh-autopair;
            }
            {
              name = "powerlevel10k";
              src = pkgs.zsh-powerlevel10k;
              file = "share/zsh-powerlevel10k/powerlevel10k.zsh-theme";
            }
          ];

          initContent = lib.mkMerge [
            # Instant prompt must load before anything else that could print to
            # the terminal, so it's mkBefore (order 500) rather than the plugin
            # sourcing block below (order 900).
            (lib.mkBefore ''
              if [[ -r "''${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-''${(%):-%n}.zsh" ]]; then
                source "''${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-''${(%):-%n}.zsh"
              fi
            '')
            (lib.mkOrder 950 ''
              [[ -f "$HOME/.p10k.zsh" ]] && source "$HOME/.p10k.zsh"
            '')

            # Auto-attach to (or create) the "main" tmux session on interactive
            # start, same as the old CatP config. Only wired up if catp-tmux is
            # also enabled, so this feature stays usable without tmux installed.
            (lib.mkIf tmuxEnabled ''
              if [[ -o interactive ]] && [[ -z "$TMUX" ]] && [[ -t 1 ]]; then
                if tmux has-session -t main 2>/dev/null; then
                  attached="$(tmux display-message -p -t main '#{session_attached}' 2>/dev/null)"
                  if [[ "$attached" -gt 0 ]]; then
                    exec tmux new-session
                  else
                    exec tmux attach-session -t main
                  fi
                else
                  exec tmux new-session -s main
                fi
              fi
            '')
          ];
        };

        home.file.".p10k.zsh".source = ./p10k.zsh;

        programs.zoxide = {
          enable = true;
          enableZshIntegration = true;
        };

        programs.fzf = {
          enable = true;
          enableZshIntegration = true;
        };
      }
    ];
  };
}
