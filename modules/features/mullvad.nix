{
  flake = {
    nixosModules.mullvad = {
      services.mullvad-vpn = {
        enable = true;

        gui = {
          enable = true;
        };
      };
    };

    nixosModules.mullvadPersistent = {
      preservation = {
        preserveAt."/persistent" = {
          directories = [
            "/etc/mullvad-vpn"
          ];
        };
      };
    };
  };
}
