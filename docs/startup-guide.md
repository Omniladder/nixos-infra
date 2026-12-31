# Startup Guide

How to bring a machine from this repo up for the first time. The Vivobook laptop is the
example throughout. Read [decisions/hardware-setup.md](decisions/hardware-setup.md) for why the
disk, boot, and login are set up the way they are.

## Hosts

| Flake attribute | `networking.hostName` | Hardware | Role | Status |
|-----------------|------------------------|----------|------|--------|
| `Vivobook` | `Dustin-Vivobook-Nix` | ASUS Vivobook (`hosts/vivobook/`) | `roles/laptop-station/` | Configured, not installed yet |

The flake lives in `src/`. Every command below runs from there unless it says otherwise:

```bash
cd ~/config/src
```

Use the flake attribute (`Vivobook`), not the hostname, after `--flake .#`:
`nixos-rebuild build-vm --flake .#Vivobook`.

For day-to-day rebuilds, prefer `../switch.sh Vivobook` (from the repo root) over
calling `nixos-rebuild switch` directly — it re-pins `claude-code` to its latest
release first. The nvim config is not pinned: it is a local checkout in `~/configs/nvim-config`.

## 1. Check the config

```bash
nix flake check --no-build   # quick: evaluates everything
nix build .#nixosConfigurations.Vivobook.config.system.build.toplevel --no-link
```

`--no-build` skips building derivations, so it's quick but doesn't prove the system closure builds.
The `nix build` line does. Before a commit, run `nix flake check` without `--no-build`.

The build fails until `hosts/vivobook/facter.json` exists (see step 2).

## 2. Generate the hardware scan

Run once per machine, on that machine, as root:

```bash
cd ~/config
sudo nix run nixpkgs#nixos-facter -- -o src/hosts/vivobook/facter.json
sudo chown $USER:$USER src/hosts/vivobook/facter.json
git add src/hosts/vivobook/facter.json
```

Flakes only read git-tracked files, so `git add` is required. The file is generated and never
edited by hand. Rerun this only after a reinstall or a hardware change.

## 3. Make the password decryptable

The omniladder password is an agenix secret. It decrypts with an SSH key, and the laptop's
key must be listed in `src/secrets/secrets.nix`. Without this, activation fails.

1. Read the laptop's host public key:
   ```bash
   sudo cat /etc/ssh/ssh_host_ed25519_key.pub
   ```
   If the file is missing, generate it: `sudo ssh-keygen -y -f /etc/ssh/ssh_host_ed25519_key`.

2. Add it to `src/secrets/secrets.nix` next to your agenix key, and include both in the password's
   `publicKeys`:
   ```nix
   let
     dustin = "ssh-ed25519 AAAA...your agenix key...";
     laptop = "ssh-ed25519 AAAA...the host key from step 1...";
   in {
     "omniladder-password.age".publicKeys = [ dustin laptop ];
   }
   ```

3. Rekey the secret. This needs your agenix private key:
   ```bash
   cd ~/config/src/secrets
   nix develop ../ -c agenix -r -i ~/.ssh/<your-agenix-key>
   ```

4. Test that the laptop's key decrypts it. Do this before rebooting:
   ```bash
   sudo nix develop ../ -c agenix -d omniladder-password.age -i /etc/ssh/ssh_host_ed25519_key
   ```
   It should print the password hash. If it fails, the rekey didn't include the host key.

**Reinstalls:** a fresh install makes a new host key, which breaks step 3. Either back up
`/etc/ssh/ssh_host_ed25519_key*` before wiping and restore it to `/mnt/etc/ssh/` during
`nixos-install`, or repeat steps 1–4 with the new key.

## 4. Try it in a VM first

```bash
nixos-rebuild build-vm --flake .#Vivobook
./result/bin/run-Dustin-Vivobook-Nix-vm
```

The VM has no matching encrypted disk, so the disko layout may stall at the LUKS prompt. If it
does, the next step is a VM-only override that swaps in a plain disk. The VM is still useful for
checking the greetd autologin and the niri session.

## 5. Install

The full migration (back up personal files, install with disko, restore host keys, reboot,
add a recovery LUKS passphrase, restore files) is in
[decisions/hardware-setup.md](decisions/hardware-setup.md#migration-steps). Do steps 1–4 above
first. Then:

```bash
sudo nix run github:nix-community/disko -- --mode disko --flake .#Vivobook
sudo nixos-install --flake .#Vivobook
```

The first command erases the disk and asks for a new LUKS passphrase. Store it in a password
manager. There is no recovery without it.

## 6. What to expect on first boot

1. GRUB shows the catp theme.
2. The initrd asks for the LUKS passphrase.
3. greetd logs in `omniladder` and starts niri, with no login prompt.
4. The apps in `my.default-apps` are bound in niri: `Super+Space` opens the launcher (wofi),
   `Super+Q` the terminal, `Super+O` the browser, `Super+D` the editor.

There is no lock screen yet. Anyone at an unlocked session has full access until the machine
powers off.

If the system fails to boot, unlock the disk from any Linux USB:

```bash
cryptsetup open <disk>-part2 cryptroot
mount -o subvol=@home /dev/mapper/cryptroot /mnt
```
