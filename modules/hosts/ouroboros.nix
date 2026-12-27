{self, ...}: {
  flake = {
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
        authelia
        vaultwarden
        nextcloud
        navidrome
      ];

      core = {
        host = {
          name = "ouroboros";
        };

        # TODO: Replace with real disk id
        disko.main = "placeholder-disk-id";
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
            BORG_RSH = "ssh -i /root/.ssh/hetzner -o BatchMode=yes -o IdentitiesOnly=yes -o StrictHostKeyChecking=yes";
          };
        };

        nginx = {
          inherit domain;
        };

        authelia = {
          domain = {
            base = domain;
          };
        };

        nextcloud = {
          domain = {
            base = domain;
          };
        };

        vaultwarden = {
          domain = {
            base = domain;
          };
        };

        navidrome = {
          domain = {
            base = domain;
          };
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

      programs = {
        ssh = {
          knownHosts = {
            hetzner-storagebox = {
              hostNames = ["[u561700.your-storagebox.de]:23"];
              publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIICf9svRenC/PLKIL9nk6K/pxQgoiFC41wTNvoIncOxs";
            };
          };
        };
      };

      preservation = {
        preserveAt."/persistent" = {
          directories = [
            {
              directory = "/root/.ssh";
              user = "root";
              group = "root";
              mode = "0700";
            }
          ];
        };
      };

      virtualisation = {
        vmVariant = {
          assertions = [
            {
              assertion = false;
              message = ''
                Do not run build-vm on this host, it's not supported in server features.
                It would complicate the config wihtout actually giving any benifits.
              '';
            }
          ];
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
      hardware = {
        cpu = {
          amd = {
            updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
          };
        };
      };
    };
  };
}
