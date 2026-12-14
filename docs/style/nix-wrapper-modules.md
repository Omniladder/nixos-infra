# Pattern: Nix Wrapper Modules

**Category**: Abstraction

**Status**: Active

## Problem

Complex apps (Neovim, shell, terminal) have large configurations that you want to:
1. Version in git alongside system config
2. Run anywhere with `nix run .#nvim` (without installing system-wide)
3. Use both standalone and via home-manager
4. Keep config and app in sync (one source of truth)

Traditional approaches have issues:
- **Dotfiles repo**: Separate from system config, manual sync
- **Home-manager only**: Can't run `nix run .#nvim` without installing
- **Overlay**: Can package it, but config is still separate

## Pattern

Package the app with its config baked in as a wrapped binary. Expose it as both:
1. A flake package: `nix run .#nvim`
2. A home-manager module: `programs.neovim-custom.enable = true;`

### Structure

```
modules/
├── packages/
│   └── nvim/
│       ├── default.nix          # Package wrapper
│       ├── config/
│       │   ├── init.lua         # Neovim config
│       │   ├── plugins.lua
│       │   └── keymaps.lua
│       └── plugins.nix          # Nix list of plugins
└── home/
    └── neovim-custom.nix        # Home-manager module that uses the package
```

### The Package

```nix
// modules/packages/nvim/default.nix
{ pkgs, lib, ... }:

let
  # Define plugins in Nix for dependency tracking
  plugins = with pkgs.vimPlugins; [
    nvim-treesitter
    telescope-nvim
    lsp-zero-nvim
    # ...
  ];

  # Treesitter grammars
  treesitterGrammars = pkgs.vimPlugins.nvim-treesitter.withPlugins (p: [
    p.nix p.lua p.rust p.go p.python
  ]);

  # Build config directory
  configDir = pkgs.stdenv.mkDerivation {
    name = "nvim-config";
    src = ./config;

    installPhase = ''
      mkdir -p $out
      cp -r * $out/
    '';
  };

in pkgs.wrapNeovim pkgs.neovim-unwrapped {
  viAlias = true;
  vimAlias = true;

  configure = {
    customRC = ''
      lua << EOF
      -- Set config path
      vim.opt.runtimepath:prepend("${configDir}")

      -- Load main config
      require("init")
      EOF
    '';

    packages.myPlugins = {
      start = plugins ++ [ treesitterGrammars ];
    };
  };
}
```

### Config Files

```lua
// modules/packages/nvim/config/init.lua
-- Main configuration
require("plugins")
require("keymaps")
require("lsp")

-- Settings
vim.opt.number = true
vim.opt.relativenumber = true
vim.opt.expandtab = true
vim.opt.shiftwidth = 2
-- ...
```

```lua
// modules/packages/nvim/config/plugins.lua
-- Plugin configurations
require('telescope').setup{
  -- ...
}

require('lspconfig').nixd.setup{}
require('lspconfig').rust_analyzer.setup{}
-- ...
```

### Expose as Flake Package

```nix
// modules/flake/packages.nix
{ inputs, ... }: {
  perSystem = { pkgs, ... }: {
    packages = {
      nvim = import ../packages/nvim { inherit pkgs; inherit (inputs.nixpkgs) lib; };

      # Can also expose others
      # zsh-custom = import ../packages/zsh { inherit pkgs; };
    };
  };
}
```

Now runnable: `nix run .#nvim`

### Home-Manager Module

```nix
// modules/home/neovim-custom.nix
{ config, lib, pkgs, inputs, ... }:

let
  cfg = config.programs.neovim-custom;
in {
  options.programs.neovim-custom = {
    enable = lib.mkEnableOption "custom Neovim configuration";
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      inputs.self.packages.${pkgs.system}.nvim  # Use the wrapped package
    ];

    # Set as default editor
    home.sessionVariables = {
      EDITOR = "nvim";
      VISUAL = "nvim";
    };
  };
}
```

Usage:

```nix
// modules/hosts/laptop/default.nix
{
  home-manager.users.dustin = {
    programs.neovim-custom.enable = true;
  };
}
```

## Example

### Complete Neovim Wrapper

```nix
// modules/packages/nvim/default.nix
{ pkgs, lib }:

let
  # Plugins defined in Nix (version controlled)
  plugins = with pkgs.vimPlugins; [
    # LSP
    nvim-lspconfig
    lsp-zero-nvim

    # Completion
    nvim-cmp
    cmp-nvim-lsp
    cmp-buffer
    cmp-path

    # Treesitter
    (nvim-treesitter.withPlugins (p: [
      p.nix p.lua p.rust p.go p.python p.markdown
    ]))

    # Telescope
    telescope-nvim
    plenary-nvim

    # UI
    lualine-nvim
    nvim-web-devicons
    catppuccin-nvim

    # Git
    gitsigns-nvim

    # Utilities
    comment-nvim
    nvim-autopairs
  ];

  # LSP servers (made available to Neovim)
  lspServers = with pkgs; [
    nixd          # Nix
    rust-analyzer # Rust
    gopls         # Go
    lua-language-server
    pyright       # Python
  ];

  # Additional tools
  tools = with pkgs; [
    ripgrep  # For telescope
    fd       # For telescope
    tree-sitter
  ];

  # Bundle config
  nvimConfig = pkgs.stdenv.mkDerivation {
    name = "nvim-config";
    src = ./config;
    installPhase = ''
      mkdir -p $out
      cp -r $src/* $out/
    '';
  };

in pkgs.wrapNeovim pkgs.neovim-unwrapped {
  viAlias = true;
  vimAlias = true;

  configure = {
    customRC = ''
      lua << EOF
      vim.opt.runtimepath:prepend("${nvimConfig}")
      dofile("${nvimConfig}/init.lua")
      EOF
    '';

    packages.custom = {
      start = plugins;
    };
  };

  # Make LSP servers and tools available in PATH
  extraMakeWrapperArgs = ''
    --prefix PATH : ${lib.makeBinPath (lspServers ++ tools)}
  '';
}
```

### Run Anywhere

```bash
# Without installing
nix run github:user/config#nvim

# Or locally
nix run .#nvim

# Or install via home-manager
programs.neovim-custom.enable = true;
```

## Rules

### When to Use

✅ **Use wrapper packages for**:
- Neovim (large config, many plugins)
- Zsh/Fish (complex shell config)
- Tmux (if config is substantial)
- Custom CLI tools you maintain

❌ **Don't use for**:
- Simple apps (git config, basic aliases)
- Apps with 5-line configs
- Apps well-handled by home-manager options

### When to Build It

**After** you have a working config that's:
- More than ~50 lines
- Worth running standalone (not just system-installed)
- Relatively stable (not changing every day)

**Don't prematurely wrap**. Start with home-manager, wrap when standalone use is valuable.

### Config Organization

**Keep config in separate files**:
```
nvim/
├── default.nix       # Wrapper
└── config/
    ├── init.lua      # Entry point
    ├── plugins.lua   # Plugin setup
    ├── lsp.lua       # LSP config
    ├── keymaps.lua   # Keybindings
    └── settings.lua  # Vim options
```

**Don't inline large configs**:
```nix
// ❌ BAD
customRC = ''
  lua << EOF
  -- 500 lines of Lua here
  EOF
'';
```

## Pitfalls

### Pitfall 1: Plugin Version Mismatches

```nix
// ❌ Pinning plugins but using different nixpkgs
plugins = [
  pkgs.vimPlugins.nvim-lspconfig  # nixpkgs stable
];

# Later in config.lua:
require('lspconfig').new_feature()  -- Doesn't exist in stable version
```

**Fix**: Either use stable versions in config, or overlay specific plugins from unstable.

### Pitfall 2: Missing Runtime Dependencies

```nix
// ❌ Telescope configured but ripgrep not in PATH
plugins = [ pkgs.vimPlugins.telescope-nvim ];

# Telescope can't find files (needs ripgrep)
```

**Fix**: Add to `extraMakeWrapperArgs`:

```nix
extraMakeWrapperArgs = ''
  --prefix PATH : ${lib.makeBinPath [ pkgs.ripgrep pkgs.fd ]}
'';
```

### Pitfall 3: Hardcoded Paths

```lua
-- ❌ Hardcoded path won't work in wrapped package
vim.opt.runtimepath:append("/home/dustin/.config/nvim")
```

**Fix**: Use `${nvimConfig}` in Nix, passed to Lua.

### Pitfall 4: Not Making It Standalone-Runnable

```nix
// ❌ Only works when installed
home.packages = [ customNvim ];

# Can't do: nix run .#nvim
```

**Fix**: Expose as flake package via perSystem.

## Benefits

1. **Portable**: `nix run github:user/config#nvim` on any machine
2. **Version controlled**: Config is in git with system config
3. **Reproducible**: Plugins pinned to flake.lock
4. **Self-contained**: All dependencies (LSPs, tools) bundled
5. **Dual-use**: Standalone or via home-manager
6. **Testable**: Can test new config without installing

## Example: Zsh Wrapper

```nix
// modules/packages/zsh/default.nix
{ pkgs, lib }:

let
  zshConfig = pkgs.writeTextDir "share/.zshrc" ''
    # Prompt
    autoload -U promptinit; promptinit
    prompt pure

    # Plugins
    source ${pkgs.zsh-autosuggestions}/share/zsh-autosuggestions/zsh-autosuggestions.zsh
    source ${pkgs.zsh-syntax-highlighting}/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh

    # Aliases
    alias ls='${pkgs.eza}/bin/eza'
    alias cat='${pkgs.bat}/bin/bat'

    # History
    HISTSIZE=10000
    SAVEHIST=10000
    setopt SHARE_HISTORY
  '';

in pkgs.symlinkJoin {
  name = "zsh-custom";
  paths = [ pkgs.zsh ];
  buildInputs = [ pkgs.makeWrapper ];

  postBuild = ''
    wrapProgram $out/bin/zsh \
      --set ZDOTDIR ${zshConfig}/share \
      --prefix PATH : ${lib.makeBinPath [ pkgs.eza pkgs.bat pkgs.fzf ]}
  '';
}
```

Run: `nix run .#zsh-custom`

## Summary

**Wrapper packages** = App + Config + Dependencies in one derivation

**Use for**: Complex configs worth running standalone (Neovim, shell)

**Expose as**: Both flake package (`nix run`) and home-manager module

**Don't**: Wrap simple apps or over-engineer early

## Related

- [Pattern: Service Option Helpers](service-option-helpers.md) - Similar abstraction philosophy
- [development.md - Package Overlays](../development.md#add-a-package-overlay) - Alternative for simple package tweaks
