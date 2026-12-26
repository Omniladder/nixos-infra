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

Use `modules/` for anything that isn't a preset package, such as user accounts and
autologin.
