# Decision: How Hardware Facts Are Declared

Status: **Open.** Recommendation below. Decision owner: Dustin.
Date: 2026-12-13

## The Question

Should hardware facts (disk IDs, NIC MACs, filesystem mounts) be declared through a custom `my.hardware` option layer, as `CLAUDE.md` describes, or written as plain NixOS config in each host file?

## Background

`CLAUDE.md` (principle 6, "Config Uses Names I Control") says hosts declare hardware as data, and shared modules convert that data into config:

```nix
# Host declares facts
my.hardware = {
  disk = "/dev/disk/by-id/nvme-...";
  nics.lan = "aa:bb:cc:dd:ee:ff";
};

# Shared module converts to systemd names
systemd.network.links."10-lan" = { ... };
```

The current code does not do this. `src/hosts/asus-vivobook-hardware.nix` is raw `nixos-generate-config` output that sets `fileSystems` directly, using UUIDs. No `my.*` options exist. Import-tree, which the `CLAUDE.md` layout depends on, is not in the flake.

The laptop's disk is `/dev/disk/by-id/nvme-WD_PC_SN560_SDDPNQE-1T00-1102_23301V803946`. The partition-to-mount mapping is still unconfirmed.

## Options

### A. `my.hardware` option layer

Hosts set `my.hardware.disk` and `my.hardware.nics.*`. Shared modules read those values and generate `fileSystems`, disko config, and `systemd.network.links`.

Pros:
- Matches `CLAUDE.md` and the stated principles.
- Hardware can change without rewriting modules, and the same modules work on any host.
- Needed anyway for the router, which depends on MAC-based NIC naming, and for disko/LUKS in Phase 1.

Cons:
- Adds a custom option module before we have a second host to justify it.
- Another layer to debug when a build fails.
- Option design decisions (names, types, defaults) get made now, without knowing what the homelab or router need.

### B. Plain NixOS config per host

The hardware file sets `fileSystems."/"` and friends directly with `/dev/disk/by-id/...` paths. NIC naming, if needed, is written directly in the host or role file.

Pros:
- Simpler. What you read is what NixOS evaluates.
- Nothing to design before there's a second machine.
- Easy to change one host without touching shared code.

Cons:
- Hardware facts are scattered across files, and duplicated if two hosts share a disk layout.
- Goes against principle 6 as written, so `CLAUDE.md` would need to change.
- Likely a refactor later, once the homelab or router needs the same facts.

## Recommendation

**Option B now, with a planned move to A when a second host needs shared facts.**

Reasons:
- There is one machine. The abstraction would have no second consumer yet.
- Phase 1 is about getting the laptop running from the repo. Adding an option layer at the same time raises the risk of a broken first deploy.
- The "Breakage is cheap" principle favors fewer moving parts while the first host is being brought under management.

Conditions for switching to A:
- The homelab or router needs the same disk or NIC facts as the laptop.
- Phase 1's disko/LUKS work needs the disk ID in more than one place.

## What Changes Under Each Option

Under **B**:
1. Replace `fileSystems` UUIDs in `src/hosts/asus-vivobook-hardware.nix` with the `/dev/disk/by-id/...-part1` and `-part2` paths, once the `lsblk` mapping is confirmed.
2. Update `CLAUDE.md` principle 6 and the "Hardware Abstraction" section to say the `my.hardware` pattern is deferred, with the trigger conditions above.
3. Note the deferral in `TODO.md`'s decision log.

Under **A**:
1. Create a `my.hardware` option module in `src/modules/`.
2. Move the disk ID into `my.hardware.disk` in the host file.
3. Write the module that converts it to `fileSystems`.
4. Keep `CLAUDE.md` as written.
5. Verify with `nix build` before committing.

## Decision Needed

- [ ] **B now** (recommended): plain config, update `CLAUDE.md` to match.
- [ ] **A now**: build the `my.hardware` layer for the laptop.

## Related

- `docs/review/vivobook-nixos-repo-migration.md`: broader migration problem
- `CLAUDE.md`: principle 6 and the Hardware Abstraction section
- `TODO.md`: Phase 1 hardware abstraction item
