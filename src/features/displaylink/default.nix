# displaylink: DisplayLink USB graphics driver (evdi kernel module, DisplayLinkManager service)
# for USB-C/USB docking stations and adapters that drive extra monitors over USB.
# Turns on when "displaylink" is in my.features.
#
# The driver is proprietary and its EULA forbids redistribution, so nixpkgs cannot fetch it.
# Before a host with this feature can build, download the zip once and add it to the store.
#
# 1. Download "DisplayLink USB Graphics Software for Ubuntu6.3-EXE.zip" from
#    https://www.synaptics.com/products/displaylink-usb-graphics-software-ubuntu-63
#    You must accept the EULA first, either in a browser or by visiting that page.
#    Either way, you run this step yourself; the script does not accept the EULA for you.
#    Browser: save the zip, then rename it (see step 2).
#    curl (the URL is the one nixpkgs uses; it may change, and if it does, use the browser):
#
#      curl -fL -o displaylink-630.zip "https://www.synaptics.com/sites/default/files/exe_files/2026-06/DisplayLink%20USB%20Graphics%20Software%20for%20Ubuntu6.3-EXE.zip"
#
#    If curl gets an HTML page instead of a zip, the hash check in step 2 fails. Use the browser.
#
# 2. Run this in the folder that holds the download (change the cd if it's not ~/Downloads):
#
#      cd ~/Downloads
#      mv "DisplayLink USB Graphics Software for Ubuntu6.3-EXE.zip" displaylink-630.zip   # browser download only
#      nix store prefetch-file --name displaylink-630.zip "file://$PWD/displaylink-630.zip"
#
#    It prints the hash. It must be sha256-cmmFbHUnBgxRMhXOG1o2/vB02Oicq4m8qxPfNCrM4Jg=,
#    the hash in pkgs/by-name/di/displaylink/package.nix. A different hash means a different
#    file, so stop there.
#
# Without the file in the store the build fails, so do not enable this on a host that CI
# builds until the file is in place on the builder.
#
# The nixpkgs module (nixos/modules/hardware/video/displaylink.nix) does the work: it loads
# the evdi module, installs the udev rules, runs the DisplayLinkManager service, and
# switches on when "displaylink" is in services.xserver.videoDrivers. This feature sets that
# list, keeping "modesetting" so the normal GPU keeps its driver.
{ config, lib, ... }:
let
  enabled = lib.elem "displaylink" config.my.features;
in
{
  config = lib.mkIf enabled {
    # The driver is unfree. Allow only this package, not all unfree software.
    nixpkgs.config.allowUnfreePredicate = pkg: builtins.elem (lib.getName pkg) [ "displaylink" ];

    services.xserver.videoDrivers = [
      "displaylink"
      "modesetting"
    ];

    # The nixpkgs module defines dlm but does not start it at boot. Start it with the
    # system; its unit orders itself after display-manager.service.
    systemd.services.dlm.wantedBy = [ "multi-user.target" ];
  };
}
