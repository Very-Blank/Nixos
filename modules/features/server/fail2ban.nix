{self, ...}: {
  flake = {
    nixosModules = {
      fail2ban = {
        imports = [
          self.nixosModules.fail2banBase
          self.nixosModules.fail2banPersistent
        ];
      };

      fail2banBase = {
        services = {
          fail2ban = {
            enable = true;
            maxretry = 2;

            bantime = "2h";
            bantime-increment = {
              enable = true;
              multipliers = "1 2 4 8 16 32 64";
              rndtime = "2h";
            };
          };
        };
      };

      fail2banPersistent = {
        preservation = {
          preserveAt."/persistent" = {
            directories = [
              {
                directory = "/var/lib/fail2ban";
                user = "root";
                group = "root";
                mode = "0750";
              }
            ];
          };
        };
      };
    };
  };
}
