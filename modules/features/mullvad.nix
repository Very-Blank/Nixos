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
              {
                directory = "/etc/mullvad-vpn";
                user = "root";
                group = "root";
                mode = "0700";
              }
            ];
          };
        };
      };
    };
  };
}
