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
        secrets = {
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

            hashedPasswordFile = lib.mkDefault config.sops.secrets."users/${user}/password-hash".path;

            isNormalUser = true;

            extraGroups = [
              "wheel"
            ];

            packages = [
              pkgs.rsync
              pkgs.sops
            ];
          };
        };
      };

      virtualisation.vmVariant = {
        users = {
          users = {
            ${user} = {
              hashedPasswordFile = lib.mkForce null;
              password = "test";
            };
          };
        };
      };
    };
  };
}
