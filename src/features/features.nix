# Declares my.features: the list of packages/modules switched on for this machine.
# Each name is turned on by its own module (modules/<name>/), which checks this list.
{ lib, ... }: {
  options.my.features = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [ ];
    description = "Names of the modules to turn on for this machine, e.g. sunset-niri.";
  };
}
