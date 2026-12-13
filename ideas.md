# Ideas

Potential Nix / NixOS improvements to evaluate later.

## Rebuilding, Output & Diffs

- [ ] `nh` (`programs.nh.enable = true`) — `nh os switch -a` wrapper with `nom` build tree, `dix` closure diff, confirmation prompt, and `nh clean` GC.
- [ ] `nix-output-monitor` (`nom`) — live dependency tree & progress UI for `nixos-rebuild` / `nix build`.
- [ ] `nvd` or `dix` via `system.activationScripts.diff` — print package version/size diff on plain `nixos-rebuild switch`.
- [ ] `nixos-rebuild-ng` — official Python rewrite of `nixos-rebuild`.
- [ ] `nix-fast-build` — parallel evaluation & building across flake outputs/hosts.

## Nix Daemon, Store & Build QoL

- [ ] `documentation.man.cache.enable = false` — skip slow `mandb` cache regeneration on every rebuild.
- [ ] `nix.gc.persistent = true` — catch missed weekly GC runs on next boot (especially for laptops).
- [ ] `nix.registry.nixpkgs.flake = inputs.nixpkgs` + `nix.channel.enable = false` — pin `nix run nixpkgs#...` to the system's flake nixpkgs and disable legacy channels.
- [ ] `nix.settings.auto-optimise-store = true` (or `nix.optimise.automatic = true`) — deduplicate `/nix/store` via hardlinks.
- [ ] Extra binary caches (`https://nix-community.cachix.org`, `https://niri-nix.cachix.org`) — avoid building community/niri packages from source.
- [ ] `Lix` (`nix.package = pkgs.lixPackageSets.stable.lix`) — drop-in Nix fork with clearer evaluation error messages and faster eval.
- [ ] `boot.binfmt.emulatedSystems = [ "aarch64-linux" ]` — transparent ARM cross-builds/checks via QEMU.
- [ ] Server `nix-daemon` OOM guard — `MemoryHigh`/`MemoryMax` on `systemd.services.nix-daemon` + `TMPDIR = "/nix/tmp"` with `systemd.tmpfiles.rules`.
- [ ] Dedicated `nixremote` remote-builder module (system user + SSH pubkey + signing key) so a desktop can build for laptops/servers.
- [ ] `system.autoUpgrade` for servers — scheduled flake pulls with `randomizedDelaySec`, `allowReboot`, and `rebootWindow`.
- [ ] `nixpkgs-multiverse` (`fzakaria/nixpkgs-multiverse`) — pin individual packages to specific versions without extra `nixpkgs` inputs.

## Linting & Formatting

- [ ] `deadnix` — catch unused bindings, args, and imports alongside `statix` in `system.checks`.
- [ ] `treefmt-nix` (or `perSystem.formatter` with `alejandra`/`nixfmt`) — unified `nix fmt` + flake check.

## Shell & CLI TUIs

- [ ] `nix-your-shell` — make `nix-shell` and `nix develop` launch wrapped `zsh` instead of bare `bash`.
- [ ] `nix-search-tv` — fast terminal fuzzy finder for nixpkgs and NixOS options with live previews.
- [ ] `nix-inspect` — Vim-keybound TUI for browsing evaluated NixOS configs / flake outputs.
- [ ] `nix-melt` — ranger-style TUI for inspecting `flake.lock` input trees.
- [ ] `nix-tree` & `nix-du` — inspect system closure dependencies and `/nix/store` disk usage / GC roots.
- [ ] `nix-diff` — diff two `.drv` files to see why a derivation unexpectedly rebuilt.
- [ ] `comma` + `nix-index-database` — run any nixpkgs binary on the fly (`, <cmd>`) and search file ownership (`nix-locate`).
- [ ] `nix-direnv` + `direnv` — auto-load project `flake.nix` devShells on `cd` and protect them from GC.

## Performance, Hardware & System

- [ ] `services.scx-loader` with `scx_lavd` — BPF `sched_ext` CPU scheduler with automatic `auto`/`gaming`/`powersave` profiles.
- [ ] `security.rtkit.enable = true` — real-time priority scheduling for PipeWire.
- [ ] `services.tuned` with `ppdSettings` — drop-in replacement for `power-profiles-daemon` with dynamic tuning and separate AC/battery profiles.
- [ ] `boot.zswap.enable = true` — compressed RAM cache in front of swap.
- [ ] `services.udisks2` + `udiskie` — automatic USB drive mounting on Niri.
- [ ] `security.sudo-rs.enable = true` — memory-safe Rust drop-in replacement for `sudo`.
- [ ] `boot.kernel.sysctl."kernel.sysrq" = 1` — enable Magic SysRq for emergency recovery.
- [ ] `programs.nix-ld.enable = true` (and `nix-alien`) — run unpatched dynamically-linked Linux binaries out of the box.
- [ ] `specialisation` — alternate boot/switch profiles inside the same generation (e.g. powersave vs. performance).
- [ ] `lanzaboote` — declarative UEFI Secure Boot with custom keys.
- [ ] `nixos-anywhere` / `colmena` — bare-metal SSH installs paired with `disko` / multi-host deploys.
- [ ] `persist-retro` activation script — copy pre-existing root/home files into `/persistent` before bind-mounting newly added persisted paths.

## Gaming

- [ ] `boot.kernelModules = [ "ntsync" ]` — kernel-level Windows NT sync primitives for Proton/Wine.
- [ ] `programs.gamemode.enable = true` & `programs.gamescope = { enable = true; capSysNice = true; }`.
- [ ] `swapless` wrapper (`systemd-run --user -p MemorySwapMax=0 -p MemoryZSwapMax=0 ...`) — stop latency-sensitive games from paging to swap.
- [ ] Wayland Instant Replay — `programs.gpu-screen-recorder` rolling buffer + Niri bind (`Mod+P`) with `ffmpeg` audio track merge and `notify-send`.

## Niri & Desktop

- [ ] `security.soteria.enable = true` — lightweight Wayland polkit authentication agent for Niri.
- [ ] `Mod+Shift+M` (`allow-when-locked = true`) -> `niri msg action power-off-monitors`.
- [ ] Overview + Anyrun combo — open Niri overview alongside Anyrun (with `niri msg -j event-stream` watcher to auto-close Anyrun when overview closes).
- [ ] Anyrun `nix-run` plugin (prefix `, `) — launch uninstalled nixpkgs apps directly from Anyrun.
