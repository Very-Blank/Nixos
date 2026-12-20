{self, ...}: {
  flake = {
    nixosConfigurations.ouroborosVM = self.lib.mkNixosSystem {
      modules = [
        self.nixosModules.ouroboros
        self.nixosModules.ouroborosHardware
        self.nixosModules.vm
      ];
    };

    nixosConfigurations.ouroboros = self.lib.mkNixosSystem {
      modules = [
        self.nixosModules.ouroboros
        self.nixosModules.ouroborosHardware
      ];
    };

    nixosModules.ouroboros = {
      imports = with self.nixosModules; [
        networking
        ignoreLid
        sillysnake

        cloudflare-dyndns
        borg
        fail2ban
        openssh
        nginx
        vaultwarden
        nextcloud
      ];

      core = {
        host = {
          name = "ouroboros";
        };

        disko = {
          main = "";
        };
      };

      features = let
        domain = "taildevourer.com";
      in {
        cloudflare-dyndns = {
          inherit domain;
          acme = {
            email = "aapeli.saarelainen.76@gmail.com";
          };
        };

        borg = {
          repo = name: "ssh://u561700@u561700.your-storagebox.de:23/./${name}";

          environment = {
            BORG_RSH = "ssh -i /root/.ssh/hetzner";
          };
        };

        nginx = {
          inherit domain;
        };

        nextcloud = {
          domain = "cloud.${domain}";
        };

        vaultwarden = {
          domain = "vault.${domain}";
        };

        openssh = {
          users = {
            sillysnake = {
              # FIXME: These should be update to PQC
              # authorizedKeys = [
              #   "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGU4pH0jqPg+3y2k0OqKhFZyw5MvQ7Z3y9A85QK2cNPu hermes"
              #   "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICJGMpg3Izk3qIBUIRmMTR6YF2uwnHY1xr1xU2pi4ftX zaratul"
              # ];
            };
          };

          banner = ''

             ██████╗ ██╗   ██╗██████╗  ██████╗ ██████╗  ██████╗ ██████╗  ██████╗ ███████╗
            ██╔═══██╗██║   ██║██╔══██╗██╔═══██╗██╔══██╗██╔═══██╗██╔══██╗██╔═══██╗██╔════╝
            ██║   ██║██║   ██║██████╔╝██║   ██║██████╔╝██║   ██║██████╔╝██║   ██║███████╗
            ██║   ██║██║   ██║██╔══██╗██║   ██║██╔══██╗██║   ██║██╔══██╗██║   ██║╚════██║
            ╚██████╔╝╚██████╔╝██║  ██║╚██████╔╝██████╔╝╚██████╔╝██║  ██║╚██████╔╝███████║
             ╚═════╝  ╚═════╝ ╚═╝  ╚═╝ ╚═════╝ ╚═════╝  ╚═════╝ ╚═╝  ╚═╝ ╚═════╝ ╚══════╝
                                       A private ssh service.
                                       Authorized users only,
                                             thank you.

          '';
        };
      };

      programs.ssh.knownHosts = {
        hetzner-storagebox = {
          hostNames = ["[u561700.your-storagebox.de]:23"];
          publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIICf9svRenC/PLKIL9nk6K/pxQgoiFC41wTNvoIncOxs";
        };
      };

      preservation = {
        preserveAt."/persistent" = {
          users.root = {
            directories = [
              {
                directory = ".ssh";
                mode = "0700";
              }
              {
                directory = ".config/borg";
                mode = "0700";
              }
              {
                directory = ".cache/borg";
                mode = "0700";
              }
            ];
          };
        };
      };
    };

    nixosModules.ouroborosHardware = {
      lib,
      config,
      modulesPath,
      ...
    }: {
      imports = [
        (modulesPath + "/installer/scan/not-detected.nix")
      ];

      boot = {
        initrd = {
          availableKernelModules = ["nvme" "xhci_pci" "usb_storage" "sd_mod" "rtsx_pci_sdmmc"];
          kernelModules = [];
        };

        kernelModules = ["kvm-amd"];
        extraModulePackages = [];
      };

      nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
      hardware.cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
    };
  };
}
