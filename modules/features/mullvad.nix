{self, ...}: {
  flake = {
    nixosModules = {
      mullvad = {
        imports = [
          self.nixosModules.mullvadBase
          self.nixosModules.mullvadPersistent
        ];
      };

      mullvadBase = {
        services.mullvad-vpn = {
          enable = true;

          gui = {
            enable = true;
          };
        };
      };

      mullvadPersistent = {
        preservation = {
          preserveAt."/persistent" = {
            directories = [
              "/etc/mullvad-vpn"
            ];
          };
        };
      };
    };
  };
}
