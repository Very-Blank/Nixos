{
  self,
  root,
  ...
}: {
  flake = let
    user = "sillysnake";
  in {
    # NOTE: Minimal user for servers, only what's needed to log in and administrate.
    nixosModules.${user} = {
      lib,
      pkgs,
      config,
      ...
    }: let
      packages = self.packages.${pkgs.stdenv.hostPlatform.system};
    in {
      sops = {
        secrets = lib.mkIf config.core.sops.enable {
          "users/${user}/password-hash" = {
            sopsFile = root + /secrets/users/${user}.yaml;
            neededForUsers = true;
          };
        };
      };

      users = {
        users = {
          ${user} = {
            shell = packages.zsh;

            hashedPasswordFile = lib.mkIf config.core.sops.enable config.sops.secrets."users/${user}/password-hash".path;

            isNormalUser = true;

            extraGroups = [
              "wheel"
            ];
          };
        };
      };

      virtualisation.vmVariant = {config, ...}: {
        users = {
          users = {
            ${user} = {
              password = lib.mkIf (!config.core.sops.enable) "test";
            };
          };
        };
      };
    };
  };
}
