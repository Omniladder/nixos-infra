# TODO and Open Questions

This document tracks open questions, decisions to be made, and the build roadmap.

## Open Questions

### 1. Source of Truth: GitHub or Forgejo First? (RESOLVED: GitHub now, Forgejo set up in Phase 2 and canonical in Phase 3; see Decision Log)

** Go straight to Forgejo**
- Pros:
  - Full control, no rate limits
  - Self-hosted CI can wake and deploy to LAN machines
  - Learning experience: running a real git forge
- Cons:
  - Operational burden from day one
  - Single point of failure (if homelab is down, deployments stop)
  - More complex initial setup

**Recommendation**: Start with GitHub + GitHub Actions. Move to Forgejo in phase 3 (after homelab is stable). Keep the CI pipeline architecture identical so migration is just changing URLs.

---

### 2. Backups: Deep Archive or B2?

**Option A: S3 Glacier Deep Archive + rustic**
- Pricing: $0.00099/GB-month (~$1/TB)
- Pros:
  - Cheapest storage option
  - Integrated with AWS (if already using for edge box)
- Cons:
  - 180-day minimum storage (early deletion fees)
  - Retrieval is expensive ($20-100 for full restore)
  - Slower retrievals (12+ hours for standard, 5min for expedited)
  - Prune operations must be quarterly to avoid early deletion fees

**Option B: Backblaze B2 + rclone**
- Pricing: $6.95/TB-month
- Pros:
  - Free downloads up to 3x stored data
  - Fast retrievals (no 12-hour wait)
  - No minimum storage duration
  - More forgiving pricing for restores
  - 30-day versioning as safety net
- Cons:
  - ~7x more expensive than Deep Archive for storage
  - Costs add up if backup size grows significantly

**Cost comparison** (100GB backup):
- Deep Archive: ~$0.10/month storage, ~$20-100 one-time full restore
- B2: ~$0.70/month storage, free downloads up to 300GB/month

**Recommendation**:
- Start with B2 + rclone (easier testing, cheaper restores during initial setup)
- Migrate to Deep Archive if backup size exceeds ~500GB and restore frequency is rare

---

### 3. Router Hardware: 4-port or 2-port + Managed Switch?

**Option A: 4-port N100/N150 fanless PC**
- Pricing: ~$150-200 with 8GB RAM, small NVMe
- Pros:
  - All-in-one, no additional switch needed for VLANs
  - Each subnet on a physical port
  - Simple config (no VLAN tagging in NixOS)
- Cons:
  - Limited to 4 networks (wan, lan, lab, iot)
  - Adding more subnets requires a managed switch anyway

**Option B: 2-port Beelink EQ14 + Managed Switch**
- Pricing: ~$130 router + ~$50-100 managed switch
- Pros:
  - More flexible: unlimited VLANs on the switch
  - Can add more subnets without changing router hardware
  - Switch adds PoE capability for future use
- Cons:
  - More complex config (VLAN tagging in both NixOS and switch)
  - Two devices to manage instead of one
  - Slightly higher total cost

**Recommendation**: 4-port PC for simplicity. If a 5th subnet is ever needed, add a managed switch then.

---

### 4. Desktop GPU: One or Two GPUs?

This affects Windows VM switching:

**Option A: One GPU (current desktop)**
- Switching method: Single-GPU passthrough with hook scripts
  - Unbind GPU from host, pass to VM
  - Switching takes ~5-10 seconds
  - Host display goes black during VM use
- Pros:
  - No additional hardware cost
  - Works with current hardware
- Cons:
  - Can't use host display while VM is running
  - Switching is slower

**Option B: Two GPUs**
- Switching method: Looking Glass
  - VM gets dedicated GPU (passed through)
  - Host uses second GPU
  - Looking Glass renders VM display in host window with <1ms latency
  - Instant "switching" (just click the window)
- Pros:
  - Instant switching
  - Can use host and VM simultaneously
  - Better isolation (dedicated GPU for VM)
- Cons:
  - Requires buying a second GPU (~$100-300 depending on model)
  - More PCIe slots and power required

**Recommendation**: Start with one GPU. Add a second GPU if dual-display use becomes important.

---

### 5. Fios Service: Internet-Only or TV Included?

**If internet-only**:
- NixOS router can directly replace Verizon router
- Clone WAN MAC, plug into ONT, done

**Action**: Confirm with ISP bill whether Fios TV service is active.

---

### 6. HDD Redundancy: Buy a Second 2TB Drive? (Optional)

Live data is on the homelab's main disk and the 2TB HDD holds only backups (decided 2026-12-31), so either
disk can fail without losing both copies. Losing the whole machine still loses both, until off-site backups
(Phase 10) exist.

A second drive (~$50-60) would only save restore time after a failure. Not needed to start Phase 2.

---

### 7. Proxmox Services: What's Running Today? (ANSWERED 2026-12-31)

| Service | Plan on the homelab |
|---------|---------------------|
| Flashcard Factory | Migrate |
| Celite | Migrate |
| chapp | Migrate |
| testifai | Migrate |
| lambdacheck server | Migrate |
| Old portfolio | Migrate |
| nginx proxy | Replace with Caddy; carry the routes over |

Still to record for each: VM or container, RAM/CPU/disk use, where its data lives (database, volumes,
uploads), its secrets, and its domain. This is the first step of Phase 2.

---

### 8. Router: On the Homelab or a Separate Box? (RESOLVED: homelab for now, swappable; see Decision Log)

Runs on the homelab first, designed to move to its own computer later. Accepted cost: a homelab reboot
takes the internet down until the router is back.

---

## Laptop Follow-ups (2026-12-31)

Items from a review of the laptop. Each has a recommended decision; none is built yet. Mark a
decision as made by changing "Recommended" to "Decided" and noting it in the Decision Log.

**Fixes first**
- [x] **Polkit agent.** Decided 2026-12-31: Soteria (`security.soteria`), set in the `laptop-station` role.
  Shows the password window when a graphical app asks for admin rights.
- [x] **Eww red screen.** Decided 2026-12-31: the `screenLock` wrapper in `set-default-apps.nix` starts
  hyprlock with `setsid -f`, and all lock paths use it. The eww lock button used to go red and need a
  power-button hold; the user tested it on hardware 2026-12-31 and it works.

**Dev feature and Neovim**
- [ ] **`omniladder-dev` feature.** Recommended: build it as proposed: direnv + nix-direnv, nix-ld,
  gcc, tree-sitter, gh, lazygit, fd, just, nixd. This also closes the
  Phase 1 "Dev feature" item. Language toolchains are in `src/packaging/`.
  Podman with `dockerCompat` is its own feature (`podman`), turned on by the laptop role.
  direnv + nix-direnv are done: the `direnv` feature, on for the laptop, with a `use-<name>` alias per language bundle.
- [x] **Neovim edit loop.** Decided 2026-12-31: `~/.config/nvim` links to `~/configs/nvim-config`
  with `mkOutOfStoreSymlink` (same pattern as nirimon). Edits apply on nvim restart with no commit
  or switch. The `nvim-config` flake input is gone, so the config is no longer pinned.
- [x] **Treesitter.** Done 2026-12-31 in `nvim-config` (`lua/user/treesitter.lua`): moved to the current plugin API.

**Daily convenience** (pick each; "Recommended" is the default if you do nothing)
- [x] **File explorer.** Decided 2026-12-31: yazi (`catp-yazi`) in a wezterm window, on Super+E and for opening folders. Nautilus (`catp-nautilus`) is the backup, on Super+1.
- [x] **Editor.** Decided 2026-12-31: nvim for `$EDITOR`, `edit` and Super+D. VS Code stays installed but unbound.
- [x] **Clipboard history.** Decided 2026-12-31: the `cliphist` feature records copies, and Super+Ctrl+V picks one in wofi.
- [x] **Wi-Fi indicator.** Decided 2026-12-31: a network module in `catp-waybar`.
- [x] **Dark mode.** Decided 2026-12-31: `gtk.colorScheme = "dark"` in the `laptop-station` role.
- [x] **App theming.** Decided 2026-12-31: `catp-gtk` and `catp-qt` put GTK and Qt apps in the catp palette.
- [ ] **tmux.** Recommended: mouse on, scrollback raised from 2,000 to 50,000 lines.
- [ ] **Snapshots.** Recommended: `btrbk` on `@home` with local snapshots only. This is protection
  against mistakes, not a backup. Off-site backup stays in Phase 10.

**Docs**
- [ ] **Trim docs.** Recommended: keep docs for built machines (vivobook). Mark unbuilt machines
  (homelab, router, edge, desktop) as "planned" in one place, not spread across files. Fix any
  line that says notifications are running.

---

## Build Roadmap

### Core Phases (Required)

#### Phase 0: Setup (~6-8 hours)
- [~] Repository structure: flake-parts done; import-tree not added (explicit imports used)
- [~] Dev shell: nixfmt, deploy-rs, agenix present; nixd and tofu missing
- [~] Formatter and pre-commit hooks: formatter done; no pre-commit hooks
- [x] Base modules: roles (laptop-station), hosts (vivobook), features/ all exist
- [ ] keys.nix with placeholder keys (secrets/secrets.nix exists instead)
- [x] Initial README and ARCHITECTURE docs

Phase 0 deliverable verified 2026-12-26: `nix flake check ./src` passes.

**Deliverable**: `nix develop` works, `nix flake check` passes, repo has structure

---

#### Phase 1: Laptop (~8-12 hours)
- [x] Workstation role baseline (`laptop-station` role)
- [x] Home-manager config: zsh, nvim, tmux, git (omniladder-zsh, omniladder-nvim, catp-tmux, omniladder-git)
- [x] niri desktop config (migrated from CatP to sunset-niri theme; see Needs Manual Testing for unverified binds)
- [x] Language toolchains: JavaScript, TypeScript, Go, Rust, C, C++, C#, Python, Java, Ruby, Lua, Nix (one bundle each in `src/packaging/`; shared databases and frontend tools in `src/packaging/fullstack`; not turned on for the laptop yet)
- [ ] Admin feature: deploy-rs, agenix access (devshell has these for flake work; no host-level admin feature)
- [x] Notification daemon: dropped on purpose (mako removed from `sunset-niri`; notifications are off). See Decision Log 2026-12-31.
- [~] Screen lock + idle management (sunset-hyprlock lock screen, sway-idle: idle lock, display off, lock before suspend). Manual lock works. The idle side was wrongly marked verified: swayidle could not find hyprlock or niri (reproduced 2026-12-31 with `loginctl lock-session`). Fixed; lock on idle, display off and `loginctl lock-session` verified on hardware 2026-12-31 (idle timers tested with shortened times). Still to check: the screen is locked after a suspend (lid close), since nothing makes suspend wait for the lock.
- [x] Waybar status bar (`catp-waybar`). Verified on hardware 2026-12-31.
- [x] eww widgets (`catp-eww`; runs one daemon, see Known Issues). Verified on hardware 2026-12-31.
- [x] Hardware abstraction: disko config (`disk-vivobook.nix`), facter-based hardware detection; NIC renames not needed yet (single NIC, no router-style multi-NIC host)
- [x] Build the config: `nix build ./src#nixosConfigurations.Vivobook.config.system.build.toplevel` (verified 2026-12-26)
- [x] Test in VM: verified 2026-12-26
- [x] Deploy to laptop: this machine (`Dustin-Vivobook-Nix`) is running NixOS 26.05 from this repo day-to-day

**Deliverable**: Laptop runs from this repo, desktop works, dev tools available — mostly met; toolchains are in `src/packaging/`, not turned on yet

**Fixes from CatP**:
- [x] experimental-features in nix.conf, not flake outputs (set per-system in machines.nix, not a flake-wide setting)
- [x] eww runs one daemon, not two (eww is back in the feature set via `catp-eww`; verified on hardware 2026-12-31)
- [ ] Language toolchains defined once, not three times (applies to the `dev` feature: JavaScript, TypeScript, Go, Rust, C, C++, Python, Java)
- [x] Rebuild alias is generic, not hard-coded to #CatP (`switch.sh` takes `<host>` as an argument)

---

#### Phase 2: Homelab (hardware-dependent)

Replaces Proxmox. **Nothing is wiped until 2a is finished.**

**2a. Get the data off Proxmox (first)**
- [ ] Record the missing details for each service (see open question 7)
- [ ] Record the Proxmox host itself: disk IDs, NIC MACs, guest configs (`/etc/pve`), nginx proxy routes and certificates
- [ ] Run SMART check on the 2TB HDD before trusting it with any copies
- [ ] Database dumps and app-level exports for each service, plus a full `vzdump` of every guest
- [ ] Copy everything to the laptop, in `~/proxmox-backup` (outside this repo, so it can't be committed). Decided 2026-12-31: the laptop holds the data while the homelab config is developed.
- [ ] Just before the wipe: stop the services and take a fresh final copy, since anything written after the first copy is missing from it
- [ ] Before the wipe: a second copy on another device, so the laptop is not the only one
- [ ] Verify checksums, and test a restore of at least each database
- [ ] Confirm the source code of each app is in a git repo, not only on its guest

**2b. Base system**
- [ ] Fix `src/secrets/secrets.nix`: `vivobook` is undefined, so it does not evaluate. The names are also swapped: `dustin` holds the laptop's host key and `system` holds the personal agenix key.
- [ ] Stable nixpkgs input for the homelab (plus matching home-manager, if the homelab uses it)
- [ ] Server role baseline
- [ ] Remote login: SSH reachable from the LAN, authorized keys declared, tested in the VM
- [ ] Homelab host: disk layout (main disk for OS and live data, 2TB HDD for backups only), NICs by MAC
- [ ] Test homelab config in VM: `nixos-rebuild build-vm --flake ./src#homelab`
- [ ] Shut down Proxmox and run nixos-anywhere from the laptop. The disko config must not touch a disk holding the only copy of the data.
- [ ] Add the homelab host key to `src/secrets/secrets.nix`

**2c. Storage and backups**

Live data on the main disk, backups on the 2TB HDD. Nothing live goes on the HDD.

- [ ] Check that the main disk has room for all live data, including Jellyfin media, the Nix cache and the network share
- [ ] `/srv` on the main disk; 2TB HDD mounted at `/srv/backups`
- [ ] Restore the Proxmox data to `/srv/state/<service>`
- [ ] Nightly local backups to the HDD: service state, database dumps, Forgejo repos and the network share, with retention
- [ ] Backup job fails loudly if the HDD is not mounted, instead of writing to the main disk
- [ ] Test a restore from those backups
- [ ] Local network storage (NAS-style share, Samba or NFS) on the main disk

Keep the 2a copies until off-site backups (Phase 10) work.

**2d. Migrate existing services** (one at a time, each checked before the next)
- [ ] Caddy gateway, replacing nginx proxy
- [ ] Flashcard Factory
- [ ] Celite
- [ ] chapp
- [ ] testifai
- [ ] lambdacheck server
- [ ] Old portfolio

**2e. New services**
- [ ] VPN (Headscale)
- [ ] System monitoring (Prometheus, Grafana, Loki): fleet overview, commit tracking
- [ ] Forgejo
- [ ] CI runner (Forgejo Actions)
- [ ] Nix binary cache (Attic)
- [ ] Jellyfin (test GPU transcoding)
- [ ] Homepage dashboard
- [ ] Netboot server (PXE)
- [ ] Split DNS (dnsmasq; moves to the router in Phase 4)
- [ ] Automatic updates via systemd timer
- [ ] Scheduled jobs: one systemd service + timer per job, declared in this repo, with failures visible in monitoring
  - [ ] Backups (the nightly job in 2c)
  - [ ] Spotify: timed script to manage the account. What it should do is still to be decided. Needs a Spotify API login stored with agenix, so it comes after the secrets fix in 2b.
- [ ] Maybe: event bus. Build only once services need it.

The router also runs on the homelab, but is built in Phase 4, once the homelab is stable.

**Deliverable**: Proxmox is gone, existing services run on NixOS with their data, local backups restore, new services work

---

#### Phase 3: CI/CD (~12-16 hours)

Forgejo, the CI runner and the binary cache are set up in Phase 2. This phase builds the pipeline on them.

- [ ] Make Forgejo canonical, with GitHub as a mirror
- [ ] CI jobs: `nix flake check`, build all hosts, SBOM + scan
- [ ] CI pushes builds to the Attic cache
- [ ] Build signing: homelab signs all builds
- [ ] Deploy jobs: desktop (with WoL; goes live in Phase 5), edge (direct push; goes live in Phase 8)
- [ ] Laptop: comin pulls from Forgejo over Tailscale
- [ ] Router: manual deploy job with magic rollback
- [ ] Commit tracking: Grafana shows which commit each host runs
- [ ] Test full pipeline: commit → CI → deploy → verify

**Deliverable**: Commit to repo → CI builds → fleet updates automatically

---

#### Phase 4: Router (~16-24 hours, network-dependent)

Runs as a VM on the homelab for now, and moves to its own computer when one arrives. To keep that swap small:
- `router` is its own host in the flake with its own role, not part of the homelab config.
- Everything tied to the machine (NIC MACs, disk) stays in `hosts/router/hardware.nix`. The role only uses the names `wan`, `lan`, `lab` and `iot`.
- The homelab only supplies the VM and its network connections. No other service depends on the router being local.

**On the homelab**
- [ ] Router role baseline: NAT, firewall, dnsmasq
- [ ] Check the homelab's NICs: WAN needs its own port, so this probably means adding a second NIC
- [ ] Test the router VM before it carries real traffic
  - [ ] UEFI boot, fixed MACs for wan/lan/lab/iot
  - [ ] Verify DHCP, NAT, internet access from client VM
  - [ ] nixosTest: client gets IP, can ping gateway, can reach internet
- [ ] Router VM starts on boot, before services that need the network
- [ ] Homelab has a static IP and stays reachable from the LAN when the router VM is down
- [ ] Clone Verizon router WAN MAC (see open question 5 first)
- [ ] Cutover day:
  - [ ] Unplug Verizon router, plug the ONT into the homelab's WAN port
  - [ ] Test: DHCP, DNS, internet, Tailscale, LAN services
  - [ ] Reboot the homelab and check the internet comes back by itself
  - [ ] If broken, revert to Verizon router (keep it ready while the router is a VM)
- [ ] VLANs: lan (10.42.10.x), lab (10.42.20.x), iot (10.42.30.x), work (10.42.40.x)
- [ ] Firewall rules: default-deny with forward filtering
- [ ] Outbound policy routing: selected domains exit via edge box (phase 8)
- [ ] Wake-on-LAN relay for desktop
- [ ] Router metrics: interface traffic, conntrack, DNS stats

**Later, on its own computer**
- [ ] Hardware: buy 4-port N100 PC or 2-port + switch (see open question 3)
- [ ] New `hardware.nix` with its disk and NIC MACs; same role
- [ ] Copy over router state (DHCP leases, Tailscale identity), stop the VM, move the cables
- [ ] Hardware watchdog
- [ ] Dedicated management port (no firewall rules)

**Deliverable**: NixOS router replaces Verizon router, all devices have internet, VLANs work, and moving it to new hardware only changes its hardware file

---

#### Phase 5: Gaming Desktop (~10-14 hours)

Brings the existing gaming desktop into the fleet: same repo, same CI deploys, same monitoring as the other hosts.

**Before the install**
- [ ] Back up anything worth keeping on the desktop, and check the copy opens
- [ ] Decide what happens to the current OS: wipe it, or keep it on its own drive
- [ ] Record hardware: `facter.json`, disk ID, NIC MAC, GPU model

**Join the fleet**
- [ ] Desktop role: share the common parts of `laptop-station` instead of copying them; leave out laptop-only parts (battery, lid, backlight)
- [ ] `src/hosts/desktop/`: `hardware.nix` and disk layout (disko)
- [ ] Add `desktop` to `src/flake-parts/machines.nix`
- [ ] GPU driver for the card in the machine
- [ ] Build it and boot it in a VM, then install
- [ ] Add its host key to `src/secrets/secrets.nix` and rekey
- [ ] SSH from the LAN with declared authorized keys, so CI can deploy
- [ ] On the `lan` VLAN with a DHCP reservation and DNS name; joined to Tailscale
- [ ] Wake-on-LAN: enabled in BIOS and on the NIC, sleeps when idle, wakes through the router relay
- [ ] CI deploy job works with the desktop asleep (job itself is in Phase 3)
- [ ] Metrics and logs reach the homelab's monitoring

**Gaming**
- [ ] Gaming feature: Steam, gamemode, gamescope, MangoHud
- [ ] Test a game via Proton
- [ ] Controller, audio and monitor refresh rate work

The Windows VM is separate and optional (Phase 7).

**Deliverable**: Desktop runs from this repo, CI can wake and update it, and Steam games run via Proton

---

#### Phase 6: Security Hardening (~6-8 hours)
- [ ] agenix secrets: Forgejo DB password, Headscale keys, etc.
- [ ] Laptop: LUKS full-disk encryption in disko config
- [ ] Laptop: YubiKey-backed SSH key (ed25519-sk)
- [ ] Homelab: admin access over Tailscale only
- [ ] Forgejo: 2FA enabled
- [ ] Headscale ACL policy:
  - [ ] group:admin (me) can reach everything
  - [ ] group:friends can reach tag:media on ports 443, 8096
  - [ ] Key expiry and device approval enabled
  - [ ] CI validates ACL syntax
- [ ] Public services: CrowdSec + rate limits on Caddy
- [ ] Private services: Authelia for authentication
- [ ] All hosts: require-sigs = true, limited trusted-public-keys
- [ ] All hosts: max-jobs = 0 (except laptop and homelab)
- [ ] Offline backup: age key, backup password, 2FA codes, Headscale DB

**Deliverable**: Secrets encrypted, access locked down, laptop/homelab are sole authorities

---

### Stability Gate (1 month)

**Run the core system unchanged for one month.**

Track:
- [ ] Uptime of each host
- [ ] Failed updates (should be zero)
- [ ] Manual interventions needed (goal: zero)
- [ ] Time spent on maintenance

**Exit criteria**:
- No host has required manual fixing
- Monthly flake.lock update merges cleanly
- All hosts update successfully

Only after passing the gate, proceed to optional upgrades.

---

### Optional Upgrades (After Gate)

#### Phase 7: Windows VM on the Desktop (~4-8 hours)

For games that don't run via Proton. The desktop itself is set up in Phase 5.

- [ ] Windows VM with GPU passthrough:
  - [ ] Decide: one GPU or two? (see open question 4)
  - [ ] If one GPU: single-GPU hook scripts
  - [ ] If two GPUs: Looking Glass setup
  - [ ] Install Windows on dedicated NVMe
  - [ ] Test VM boot, GPU works, Steam game runs
  - [ ] Test native boot (for anti-cheat games)

**Deliverable**: Games that need Windows run in the VM or by native boot

---

#### Phase 8: Cloud Edge (~6-10 hours)
- [ ] OpenTofu in cloud/ (plain HCL, not terranix yet)
- [ ] S3 bucket for Terraform state (bootstrapped by hand)
- [ ] EC2 t4g.nano in us-west-2: NixOS AMI, Tailscale
- [ ] Edge role: minimal footprint, Headscale, Uptime Kuma
- [ ] Build edge AMI: `nix build .#nixosConfigurations.edge.config.system.build.ami`
- [ ] Deploy with Tofu: `nix run .#tofu-apply`
- [ ] CI deploys to edge with deploy-rs
- [ ] Outbound policy routing: selected domains exit via edge
- [ ] Uptime Kuma: external monitoring for home services
- [ ] Optional: DERP relay on edge for Headscale
- [ ] IAM Roles Anywhere: no long-lived AWS keys on homelab

**Deliverable**: Edge box in AWS, reachable, policy routing works

---

#### Phase 9: Advanced Monitoring (~4-6 hours)
- [ ] Alertmanager → ntfy integration
- [ ] Alerts: WAN down, disk >85%, failed unit, cert expiring, CPU hot
- [ ] Dead-man switches: backups and updates ping on success
- [ ] External monitoring: Uptime Kuma on edge
- [ ] Grafana dashboards:
  - [ ] Fleet overview (CPU, mem, disk, net per host)
  - [ ] Commit status (which commit each host runs, dirty flag)
  - [ ] Router (WAN traffic, conntrack, DNS)
  - [ ] Services (uptime, request rates, errors)
- [ ] Alert hygiene: delete alerts that never trigger action

**Deliverable**: Alerts go to phone, dashboards show fleet state

---

#### Phase 10: Off-site Backups (~4-6 hours)

Local backups to the 2TB HDD are in Phase 2.

- [ ] Decide: Deep Archive or B2? (see open question 2)
- [ ] If Deep Archive: rustic + S3 Glacier Deep Archive
- [ ] If B2: rclone + Backblaze B2
- [ ] What to back up: secrets, personal files, /srv/state, DB dumps
- [ ] Exclude: Nix store, git repos, anything reproducible
- [ ] Backup schedule: nightly
- [ ] Retention: 30 days (B2) or 6 months minimum (Deep Archive)
- [ ] Encryption: repository password (not tied to age keys)
- [ ] Write-only IAM user for backups
- [ ] $5 budget alarm in AWS
- [ ] Test restore: full restore to a test VM
- [ ] Dead-man switch: backup pings on success

**Deliverable**: Automated backups to cloud, tested restore

---

#### Phase 11: Power and Out-of-Band Access (~4-6 hours, hardware cost)
- [ ] UPS: battery outlets for ONT, router, switch, homelab
- [ ] Desktop + monitors: surge protector (not UPS)
- [ ] Measure power draw with plug-in meter
- [ ] Confirm circuit can handle load
- [ ] PoE switch: replace PoE injector (optional)
- [ ] JetKVM or PiKVM: remote screen/keyboard/power over Tailscale
- [ ] Smart plug: last-resort power cycle for homelab

**Deliverable**: Power outage doesn't kill internet, remote KVM works

---

## Scope Rules

To prevent scope creep and keep the project maintainable:

1. **Maximum 5 flake inputs** (excluding nixpkgs, home-manager, flake-parts, import-tree)
2. **Prefer built-in NixOS modules** over third-party projects
3. **Rabbit holes go in TODO.md**, not into active work
4. **Pass the stability gate** before adding optional features
5. **Every feature must earn its place**: delete anything that doesn't provide clear value

---

## Known Issues to Fix (from CatP Repo)

- [ ] Desktop host missing hardware-configuration.nix (desktop host not started yet; only vivobook exists)
- [x] eww runs two daemons (should be one). Fixed: only `eww-widgets.service` runs (one `eww daemon` from the nix store), and no `eww-daemon.service` unit exists. Verified on hardware 2026-12-31. The README's note that `eww-daemon.service` is running was stale and is corrected.
- [x] experimental-features in flake outputs (fixed: set per-system in machines.nix, not flake-wide)
- [ ] Language toolchains listed three times (should be once) — applies once the `dev` feature is created
- [x] Rebuild alias hard-coded to #CatP (fixed: `switch.sh` takes `<host>` as an argument)

---

## Needs Manual Testing

Things that build fine but haven't been exercised on real hardware yet.

- [x] Niri leader+P output mirroring bind (`src/features/sunset-niri/theme/sunset-niri.kdl`): spawns
      `wl-mirror` on a second output and kills it on a second press. Verified on hardware with an
      external monitor 2026-12-31. Added 2026-12-25.
- [x] Niri leader+Left/Right and leader+Shift+Left/Right (plus their 1:1 H/L mirror)
      (`src/features/sunset-niri/theme/sunset-niri.kdl`): `focus-column-or-monitor-left/right` and
      `move-column-left/right-or-to-monitor-left/right` should focus/move within the row, then spill
      onto the next monitor once there's nowhere left to go. Verified on hardware with an external
      monitor 2026-12-31. Added 2026-12-25.

---

## Rabbit Holes (Things NOT to Build Right Now)

These are interesting but out of scope for the core build:

- [ ] Custom ISO builder for installer (use nixos-generators when needed)
- [ ] Terranix (use plain HCL first)
- [ ] Custom monitoring dashboards (use Grafana community dashboards)
- [ ] Home Assistant automation (wait until smart home devices exist)
- [ ] Custom firewall DSL (use built-in nftables/iptables options)
- [ ] Fleet orchestration tool (deploy-rs is sufficient)
- [ ] Custom secrets tool (agenix works)

Add to this list instead of building them.

---

## Future Considerations (Post-Stability)

Things to revisit after the one-month stability gate:

- [ ] Home Assistant for smart home (if devices are added)
- [ ] Local AI models (if use case appears)
- [ ] Move from Cloudflare tunnel to direct edge box ingress
- [ ] Migrate B2 → Deep Archive (if backup size justifies it)
- [ ] Add more HomeAssistant integrations
- [ ] Steam LAN cache (if multiple gaming machines exist)
- [ ] Investigate terranix (if Tofu config becomes complex)

---

## Decision Log

When an open question is resolved, move it here with the decision and rationale.

### 2026-12-31 Router on the homelab for now, built to be swapped out
- **Question**: Does the router run on the homelab or a separate box? (Open Question 8)
- **Decision**: On the homelab for now. It must be designed so a new computer can take over the role later. Planned as a VM with its own flake host, so the swap changes only its hardware file.
- **Rationale**: No new computer yet. Accepted cost: homelab reboots interrupt the internet.

### 2026-12-31 Live data on the main disk, backups on the 2TB HDD
- **Question**: Where do live data and backups go on the homelab?
- **Decision**: All live data (service state, media, repos, cache, network share) is on the main machine's own disk. The 2TB HDD holds only backups.
- **Rationale**: One disk failing can't take both the data and its backup. Replaces the earlier layout with media, repos and cache on the HDD.

### 2026-12-31 Phase 2 scope: services, local backups, Forgejo
- **Question**: What does the homelab phase cover?
- **Decision**: Proxmox is shut down and replaced; its data is copied off first. Phase 2 migrates the existing services and adds Jellyfin, Forgejo, a CI runner, a Nix binary cache, Homepage, monitoring, VPN, a netboot server and network storage. Local backups to the 2TB HDD attached to the homelab, and the stable nixpkgs input, are also part of Phase 2. An event bus is a maybe.
- **Rationale**: These all run on the homelab. Forgejo, the runner and the cache move here from Phase 3, which keeps the pipeline itself. Off-site backups stay in Phase 10.

### 2026-12-31 Laptop tracks nixos-unstable; notifications dropped
- **Question**: Which nixpkgs channel does the laptop use, and does it need a notification daemon?
- **Decision**: `flake.nix` pins `nixpkgs` to `nixos-unstable` (HEAD and working tree agree). The laptop is a workstation, so Core Principle 4 allows unstable here. Critical hosts (router, homelab, edge) must stay on stable when they exist. `system.stateVersion` stays at 25.05 (it does not track the channel). mako is removed from `sunset-niri`; notifications are off.
- **Rationale**: The earlier entry (2025-12-25) said the flake pinned `nixos-26.05`. That was wrong: the flake has never pinned 26.05. The laptop was running the unstable build. Notifications are off by choice; add a daemon later if they are missed.

### 2026-12-25 Laptop running NixOS from this repo
- **Question**: N/A — tracking actual state.
- **Decision**: The laptop (`Dustin-Vivobook-Nix`) runs NixOS built from this flake day-to-day.
- **Rationale**: Superseded on the channel question by the 2026-12-31 entry above.

### 2026-12-13 Source of truth: GitHub first, Forgejo later
- **Question**: GitHub or Forgejo first? (Open Question 1)
- **Decision**: GitHub + GitHub Actions now. Move to Forgejo in Phase 3.
- **Rationale**: Forgejo needs the homelab running first (Phase 2), and the laptop is the first machine. Keeping CI identical makes the later move a URL change.

---

## Notes

- This TODO is a living document. Update it as questions are answered and work progresses.
- When adding a new rabbit hole, ask: "Does this need to be built, or does it just seem fun?"
- The goal is a stable fleet, not a showcase of every Nix feature.
