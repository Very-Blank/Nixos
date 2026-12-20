{inputs, ...}: {
  flake = {
    nixosModules.sops = {
      lib,
      config,
      ...
    }: {
      imports = [
        inputs.sops-nix.nixosModules.sops
      ];

      options = {
        core = {
          sops = {
            enable = lib.mkOption {
              type = lib.types.bool;
              default = true;
              description = "Whether to enable sops-nix secret decryption.";
            };
          };
        };
      };

      config = let
        cfg = config.core.sops;
      in {
        sops = lib.mkIf cfg.enable {
          age = {
            keyFile = "/var/lib/sops/age/key.txt";
            generateKey = false;
          };
        };

        virtualisation = {
          vmVariant = {
            core = {
              sops = {
                enable = lib.mkForce false;
              };
            };
          };
        };
      };
    };
  };
}
