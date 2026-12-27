{
  self,
  root,
  ...
}: {
  # https://filebrowserquantum.com/en/docs/configuration/
  flake = {
    nixosModules = {
      quantum = {
        imports = with self.nixosModules; [
          quantumBase
          quantumNginx
          quantumBorg
          quantumAuthelia
        ];
      };

      quantumBase = {
        options = {};
      };

      quantumNginx = {
      };

      quantumBorg = {
      };

      quantumAuthelia = {
      };
    };
  };
}
