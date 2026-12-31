# ASUS Vivobook hardware values. Hardware scan lives in facter.json (generated).
{ pkgs, ... }: {
  my.hardware.disk = "/dev/disk/by-id/nvme-WD_PC_SN560_SDDPNQE-1T00-1102_23301V803946";
  facter.reportPath = ./facter.json;

  # Intel CPU: apply microcode fixes at boot.
  hardware.cpu.intel.updateMicrocode = true;

  # Intel Iris Xe graphics: the VA-API driver (iHD), so video players and browsers can decode
  # video on the GPU instead of the CPU, which saves battery.
  hardware.graphics.extraPackages = [ pkgs.intel-media-driver ];

  # The VM has no physical wlo1 (facter.json describes the real laptop), so systemd
  # waits for sys-subsystem-net-devices-wlo1.device until it times out. Skip the
  # per-interface DHCP config in the VM only; networking.useDHCP still covers its NICs.
  virtualisation.vmVariant.facter.detected.dhcp.interfaces = [ ];

  # The VM's default display is plain QEMU VGA, which gives niri no GPU render node,
  # so niri can't start and the screen stays blank. A virtio GPU with OpenGL gives it one.
  # Needs OpenGL on the host running QEMU.
  virtualisation.vmVariant.virtualisation.qemu.options = [
    "-vga none"
    "-device virtio-vga-gl"
    "-display gtk,gl=on"
  ];
}
