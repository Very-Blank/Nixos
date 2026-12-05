{self, ...}: {
  flake = {
    nixosConfigurations.hermesVM = self.lib.mkNixosSystem {
      modules = [
        self.nixosModules.hermes
        self.nixosModules.hermesHardware
        self.nixosModules.vm
      ];
    };

    nixosConfigurations.hermes = self.lib.mkNixosSystem {
      modules = [
        self.nixosModules.hermes
        self.nixosModules.hermesHardware
      ];
    };

    nixosModules.hermes = {
      imports = with self.nixosModules; [
        networking
        greeter
        bluetooth
        battery
        tuxedo
        audio
        blank
        blankGreeter
        blankPersistent
      ];

      core = {
        host = {
          name = "hermes";

          outputs = {
            "BOE 0x0C8E Unknown" = {
              mode = {
                width = 2560;
                height = 1600;
                refresh = 240.000;
              };

              scale = 1.5;
            };
          };

          features = [
            "brightness"
            "wifi"
          ];
        };

        disko = {
          main = "nvme-Samsung_SSD_980_500GB_S78GNL0Y338093Z";
        };
      };
    };

    nixosModules.hermesHardware = {
      lib,
      config,
      modulesPath,
      ...
    }: {
      imports = [
        (modulesPath + "/installer/scan/not-detected.nix")
      ];
      boot.initrd.availableKernelModules = ["nvme" "xhci_pci" "thunderbolt" "usb_storage" "sd_mod" "sdhci_pci"];
      boot.initrd.kernelModules = [];
      boot.kernelModules = ["kvm-amd"];
      boot.extraModulePackages = [];
      networking.useDHCP = lib.mkDefault true;
      nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
      hardware.cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
    };
  };
}
