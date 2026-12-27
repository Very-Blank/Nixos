# TODO

- [X] Dendritic pattern.
- [X] Impermanence.
- [X] Remove Home manager.
- [X] Disko.
- [X] Better secrets handling.
- [ ] Disko LUKS full-disk encryption (root + swap, plus TPM2/initrd SSH unlock for headless ouroboros) and lanzaboote Secure Boot.
- [ ] Set `security.sudo.execWheelOnly = true`.

## Server

- [X] Rewrite legacy modules to the new format.
- [ ] Deploy-rs.
- [ ] Harden security, some inspiration:
    - [Xe's first blog](https://xeiaso.net/blog/paranoid-nixos-2021-07-18/).
    - [Xe's second blog](https://xeiaso.net/blog/paranoid-nixos-aws-2021-08-11/).
    - [Nixos containers](https://wiki.nixos.org/wiki/NixOS_Containers)
    - Ouroboros server hardening: kernel sysctls, `security.protectKernelImage = true`, `nix.settings.allowed-users = ["@wheel"]`, `AllowTcpForwarding = "no"`.

### Services

- [ ] Vikunja
- [ ] Filebrowser-quantum
- [ ] Forgejo
- [ ] Trilium?
- [ ] Wireguard?
    - [ ] Hide/restrict Vaultwarden `/admin` behind WireGuard once WireGuard is configured.
- [X] Authelia.
- [X] Navidrome.
