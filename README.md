# My Dendritic Nixos Configuration

Current systems:

- `Laptop` Hermes
- `Desktop` Zaratul
- `Server` Ouroboros

## Todo

- [X] Dendritic pattern.
- [X] Impermanence.
- [X] Remove Home manager.
- [X] Disko.
- [X] Better secrets handling.
- [ ] Disko LUKS full-disk encryption and lanzaboote Secure Boot.

### Server

- [X] Rewrite legacy modules to the new format.
- [X] Deploy-rs.
- [ ] Harden security, some inspiration:
    - [Xe's first blog](https://xeiaso.net/blog/paranoid-nixos-2021-07-18/).
    - [Xe's second blog](https://xeiaso.net/blog/paranoid-nixos-aws-2021-08-11/).
    - [Nixos containers](https://wiki.nixos.org/wiki/NixOS_Containers)?

### Services

- [ ] Vikunja
- [X] Filebrowser-quantum
- [ ] Forgejo
- [ ] Trilium?
- [ ] Wireguard?
    - [X] Hide/restrict Vaultwarden `/admin`.
- [X] Authelia.
- [X] Navidrome.

## Helpfull Commands

```nix
nix eval .#nixosConfigurations.<name>.config.system.build.toplevel.drvPath --show-trace
```

```nix
cat "$(nix build --no-link --print-out-paths '.#nixosConfigurations.ouroboros.config.environment.etc."nginx/nginx.conf".source')"
```
