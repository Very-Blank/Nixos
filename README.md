
## Commands

```nix
nix eval .#nixosConfigurations.<name>.config.system.build.toplevel.drvPath --show-trace
```

```nix
nix eval --json .#nixosConfigurations.<name>.config.services.nginx.virtualHosts.<name>.locations
```

```nix
cat "$(nix build --no-link --print-out-paths '.#nixosConfigurations.ouroboros.config.environment.etc."nginx/nginx.conf".source')"
```
