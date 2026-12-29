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
        # borg
        fail2ban
        openssh
        # nginx
        # authelia
        # vaultwarden
        # quantum
        # vikunja
      ];

      core = {
        host = {
          name = "ouroboros";
        };

        disko = {
          main = "nvme-Micron_2450_NVMe_256GB_23354360A24B";
        };
      };

      features = let
        domain = {
          base = "taildevourer.com";
        };
      in {
        cloudflare-dyndns = {
          domain = domain.base;
          acme = {
            email = "aapeli.saarelainen.76@gmail.com";
          };
        };

        # borg = {
        #   repo = name: "ssh://u561700@u561700.your-storagebox.de:23/./${name}";
        #
        #   environment = {
        #     BORG_RSH = "ssh -i /root/.ssh/hetzner -o BatchMode=yes -o IdentitiesOnly=yes -o StrictHostKeyChecking=yes";
        #   };
        # };
        #
        # nginx = {
        #   domain = domain.base;
        # };

        # authelia = {
        #   inherit domain;
        # };
        #
        # vaultwarden = {
        #   inherit domain;
        # };
        #
        # quantum = {
        #   inherit domain;
        # };
        #
        # vikunja = {
        #   inherit domain;
        # };

        openssh = {
          users = {
            sillysnake = {
              # FIXME: These should be update to PQC
              authorizedKeys = [
                "ssh-mldsa44-ed25519 AAAAE3NzaC1tbGRzYTQ0LWVkMjU1MTkAAAVA2i0AliK3oeiE/3Ns/8Jl9YHotlCWq4f/EGV/MM2WO3hEfihRucJEYRnhsd14bzhnglyy9A/UAfDGBWT/c94G1fG8HF9KOkdUbIeDSd10lbvnc5tLZaQUQhf5gIWH1wLmTK6MPtW1MVQ3zShZ9ZSCqEMIVH0Oge4nvmjVbF9qM0AXb8XDRU5SWVBlIgFewJ8Xzb3OK/DDCXODvVKAOr1FO9pF9/Uk53lANHezmqmxYs4l43i9j7SFIOIo9uMKPM9k7wFSx5o1tO95i8vYWgWP8UKerJsfD+qJWMkOtEvNo1k6JtpbDxmEcI7sgMi3fXVsnAZPZDTz4LFICwObVytxcKCqE7t1KIFOw4DauMRqbPx3i8qj+FJ1gv/CBmPuCN2PozjqXpPkKe1dgEI6vkl4NsbNeWNzgbN331XZrrx71uWKO/9Khm+7ySKQ87xRiYWCALdzhwOKonrjrjQQqbrTnIL8RbZbZIn/VtNdx6zpo+H/+7Mut1Mlg19ifxwPO3xNyIIhPKnV3Gu3EzmHF/F5Egt690Msoavyp6JEeFuiQ62ABzge7nkgDkJ3btMs5JRiHDh7m3pgO9ghKkyQV7kN1NwGGp4+FGxaMosQMMw9TLlZRGKYqAihsgjcEQSotDK0kLcn8QjT2qFAr3/NhY2DGHp/f5Aehjj8DcjEn9oF7JhNFwmla1Bfu0WzJ4riV+ma1QLx/bCeyv0GGUKecLFApRGujErt4Q5xp7OE2ukurENrrZjvIeun9YDaQ2wbqk8ivoBKS/L8KSXUPBMFSspuFi2/JhLHQManIQH70FDDt9ZPjc9fQW/11ikZG9IezPP29NS904k//s5K1SNVA7LKVZaU386f5eOxWtff7Z5/+18HuIkIxcl2NHwivurmecfy8zg1Hf/EV+o4aju+3t/n+H4xOW6AhDb6d1raONz6RUVbz6LBGVe3D7Luyec3p43HlGS30g4+SLKXn82u0+9W/B8aq/CYBBV5OdpfogXLw270aYdh2EmcnDOO6nWv/OsX1OkkOHIcDCBN94Pkf6MORoEuv3FW0aDsHyKE/VNKbJ6QT2QmIhTgBkjLPNYPcjezxDTnl9K+F55JyKefAcxHssp+leIJYXQGyDD5OiM0rQ3miiqHjeTVqLnDxFc4lTp9ex1tc/ipCjq3pDgZ8PuddgGeFgf8VMQBikJuAOsPedci3grh5zNh0ga2W0JmRF6mZYdWGLz8l4XgOykc74Rxx+B4X4J1RWfvr8cAqL7ShZN40fscAdreByTKj7DhJSw6cHdjFC4GE9RyW2LAU+r0Aa3CsXH4g4cK1DqptMFsyysnykvjE9apNCCqRSkKifdeDDpUTD4pfWvphDhkfD8E8+3LV95ygDtMhsSB7Afe0KJ3rySQsqi0yzf6Lpuly0kTle82/BISIyeKtCLswm6z2cwlEpB94eSHLplWv+F8M04hWfkiqhHVEamC9Y08nF4STR0ZWnbAkUQu4pql60+CxnNfZyDPjnLMGYvlVdc8FmYAEhakRsv6R0RzB/0NddHsnhCqUmYokaqeBtXXM9GuJUOu8C++S5QUvWmw072QlDuUFFpYcaLPp2/1jCzYXtiO6reHzczXCzibvKtmRkWlHGWt6Hf3ziver9Z51CMGy/c9pJuMNtt7SPxdtGtMuMpHPB4kiaRFhrueWWHzXEj7NSJ/HnxJlREC3JWo8UzGqGolnTuxgSpIhQl23hk2pHKOxkHw8jttir8lvcmlAMLQVLF72DmCI7VTgj++e5LTSGZ72gwdhvxQvJpu4Q9CjuCS hermes"
              ];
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
