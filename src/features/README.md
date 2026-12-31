# features/

Preset package configurations. Each folder here sets up one package the way we
want it on this fleet: the package, its config files, and the system settings it needs.
For example, `sunset-niri` is the niri desktop with a sunset-wallpaper theme, and
`catp-grub` is the GRUB boot loader with the catp theme.

A feature does nothing until its name is listed in `my.features` in a role:

```nix
my.features = [ "catp-grub" "sunset-niri" "private-ssh" ];
```

`features/features.nix` declares `my.features`. Each feature folder has a `default.nix`
that checks whether its name is in that list and configures the system if it is.
Files a feature needs (configs, images, themes) sit in the same folder.

Use `modules/` for anything that isn't a preset package, such as user accounts.

## Features are independent

No feature may depend on another feature. A feature must not read another
feature's options, call its scripts or binaries, or require its name in
`my.features` to work. Each feature installs everything it needs itself
(packages, PAM services, helpers).

If two features need the same thing, each one declares its own copy. Where a
command may be missing, the feature calls it by name from PATH and does nothing
useful if it is absent, rather than depending on another feature to provide it.

Shared code goes in `modules/`, not in another feature.

Tool- or compositor-specific commands are options, not hard-coded. The feature
gives a default that uses only generic names (found on PATH, or a store path
for its own package), and the role that knows the environment sets the rest,
for example `my.sway-idle.displayOffCommand` in `roles/laptop-station`.
