# Ideas

Potential Nix / NixOS improvements to evaluate later.

## Rebuilding, Output & Diffs

- [ ] `nix-fast-build` — parallel evaluation & building across flake outputs/hosts.

## Nix Daemon, Store & Build QoL

- [ ] `system.autoUpgrade` for servers — scheduled flake pulls with `randomizedDelaySec`, `allowReboot`, and `rebootWindow`.

## Shell & CLI TUIs

- [ ] `nix-your-shell` — make `nix-shell` and `nix develop` launch wrapped `zsh` instead of bare `bash`.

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

- [ ] `programs.gamemode.enable = true` & `programs.gamescope = { enable = true; capSysNice = true; }`.
- [ ] `swapless` wrapper (`systemd-run --user -p MemorySwapMax=0 -p MemoryZSwapMax=0 ...`) — stop latency-sensitive games from paging to swap.
- [ ] Wayland Instant Replay — `programs.gpu-screen-recorder` rolling buffer + Niri bind (`Mod+P`) with `ffmpeg` audio track merge and `notify-send`.

## Niri & Desktop

- [ ] `security.soteria.enable = true` — lightweight Wayland polkit authentication agent for Niri.
- [ ] `Mod+Shift+M` (`allow-when-locked = true`) -> `niri msg action power-off-monitors`.
- [ ] Overview + Anyrun combo — open Niri overview alongside Anyrun (with `niri msg -j event-stream` watcher to auto-close Anyrun when overview closes).
- [ ] Anyrun `nix-run` plugin (prefix `, `) — launch uninstalled nixpkgs apps directly from Anyrun.
