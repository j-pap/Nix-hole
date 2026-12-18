{
  config,
  lib,
  pkgs,
  modulesPath,
  inputs,
  github,
  host,
  network,
  ssh,
  user,
  ...
}:
{
  imports = [
    (modulesPath + "/installer/sd-card/sd-image-aarch64.nix")
    ./args.nix
  ];

  ###########################
  ##         BOOT          ##
  ###########################
  boot = {
    initrd = {
      availableKernelModules = [
        "xhci_pci"
        "usbhid"
        "usb_storage"
      ];
      kernelModules = [ ];
    };

    ## Override nixos-hw/rpi4 w/ LTS - '_rpi4' cannot be used with 'sd-image-aarch64.nix'
    kernelPackages = pkgs.linuxPackages;
    kernelModules = [ ];
    extraModulePackages = [ ];

    loader = {
      grub.enable = false;
      generic-extlinux-compatible.enable = true;
      timeout = 5;
    };

    supportedFilesystems.zfs = lib.mkForce false;
  };

  sdImage.compressImage = false;

  ###########################
  ##     DOCUMENTATION     ##
  ###########################
  documentation = {
    enable = false;
    dev.enable = false;
    doc.enable = false;
    info.enable = false;
    man.enable = false;
    nixos.enable = false;
  };

  ###########################
  ##      ENVIRONMENT      ##
  ###########################
  environment = {
    shellAliases = {
      ".." = "cd ..";
      "..." = "cd ../..";
      "...." = "cd ../../..";
      ".df" = "cd /etc/nixos";
      ls = "eza";
      lsa = "eza --all";
      ll = "eza --long --header --group-directories-first --links --group --modified --git --icons always";
      lla = "eza --long --all --header --group-directories-first --links --group --modified --git --icons always";
      lt = "eza --tree";
      lta = "eza --tree --all";
      ltl = "eza --tree --long --header --group-directories-first --links --group --modified --git --icons always";
      ltla = "eza --tree --long --all --header --group-directories-first --links --group --modified --git --icons always";
      "rpi-fwflash" = "BOOTFS=/boot/firmware FIRMWARE_RELEASE_STATUS=stable rpi-eeprom-update -d -a";
    };

    systemPackages = builtins.attrValues {
      inherit (pkgs)
        bat
        btop
        eza
        fastfetch
        fd
        file
        ripgrep
        sops
        ssh-to-age
        tldr
        vim
        zellij

        ## Hardware
        lshw
        libraspberrypi
        raspberrypi-eeprom

        ## Network
        curl
        dig
        speedtest-cli
        traceroute
        wget
        whois

        ## Nix
        nixfmt
        nix-tree
        ;
    };

    variables = {
      EDITOR = "vim";
    };
  };

  ###########################
  ##      FILESYSTEM       ##
  ###########################
  fileSystems = {
    "/" = {
      device = "/dev/disk/by-label/NIXOS_SD";
      fsType = "ext4";
      options = [ "noatime" ];
    };

    ## Log2Ram
    "/var/log" = {
      device = "none";
      fsType = "tmpfs";
      options = [
        "defaults"
        "size=1G"
      ];
    };
  };

  ###########################
  ##       HARDWARE        ##
  ###########################
  hardware = {
    enableRedistributableFirmware = true;

    deviceTree = {
      enable = true;
      filter = "bcm2711-rpi-4-b.dtb";
      overlays = import ./rpi-dt.nix;
    };

    raspberry-pi."4" = {
      apply-overlays-dtmerge.enable = true;
      gpio.enable = true;
    };
  };

  ###########################
  ##     LOCALIZATION      ##
  ###########################
  console.keyMap = "us";
  i18n.defaultLocale = "en_US.UTF-8";
  time = {
    hardwareClockInLocalTime = true;
    timeZone = host.timeZone;
  };

  ###########################
  ##      NETWORKING       ##
  ###########################
  networking = {
    enableIPv6 = false;
    hostName = host.name;
    useDHCP = false;

    interfaces.${host.eth}.ipv4.addresses = lib.singleton {
      address = host.ip;
      prefixLength = host.sm;
    };

    nameservers = [
      "127.0.0.1"
    ];

    defaultGateway = {
      address = host.dg;
      interface = host.eth;
    };

    firewall = {
      extraCommands = ''
        iptables -A nixos-fw -p tcp --source ${network.cidr} --dport 22 -j nixos-fw-accept
      '';

      extraStopCommands = ''
        iptables -D nixos-fw -p tcp --source ${network.cidr} --dport 22 -j nixos-fw-accept || true
      '';
    };
  };

  ###########################
  ##          NIX          ##
  ###########################
  nix = {
    optimise.automatic = true;
    registry.nixpkgs.flake = inputs.nixpkgs;

    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 60d";
    };

    settings = {
      auto-optimise-store = true;
      download-buffer-size = 536870912; # 512MB in Bytes
      experimental-features = [
        "flakes"
        "nix-command"
      ];
      max-jobs = 4;
      substituters = [ ];
      trusted-public-keys = [ ];
      trusted-users = [
        "@wheel"
      ];
    };
  };

  nixpkgs = {
    hostPlatform = lib.mkDefault "aarch64-linux";
    overlays = [
      (import ../overlays.nix)
    ];
  };

  system.stateVersion = "25.11";

  ###########################
  ##       PROGRAMS        ##
  ###########################
  programs = {
    git = {
      enable = true;
      package = pkgs.git;
      prompt.enable = true;
      config = {
        commit.gpgSign = true;
        gpg = {
          format = "ssh";
          ssh.allowedSignersFile = "/home/${user.name}/.ssh/allowed_signers";
        };
        init.defaultBranch = "main";
        pull.ff = "only";
        safe.directory = "/etc/nixos";
        user = {
          email = github.email;
          name = github.name;
          signingKey = "/home/${user.name}/.ssh/github_ed25519.pub";
        };
      };
    };

    ssh = {
      startAgent = true;
      extraConfig = ''
        Host github.com
          AddKeysToAgent yes
          IdentitiesOnly yes
          IdentityFile /home/${user.name}/.ssh/github_ed25519
      '';
    };
  };

  ###########################
  ##       SECURITY        ##
  ###########################
  security.sudo = {
    extraConfig = "Defaults lecture = never";
    wheelNeedsPassword = true;
  };

  ###########################
  ##       SERVICES        ##
  ###########################
  services = {
    ## Log2RAM
    journald.settings.Journal = {
      Storage = "volatile";
      SystemMaxUse = "1G";
    };

    openssh = {
      enable = true;
      openFirewall = false;
      knownHosts = ssh.knownHosts;
      settings = {
        # KbdInteractiveAuthentication = false;
        # PasswordAuthentication = false;
        PermitRootLogin = "no";
        UseDns = true;
      };
    };
  };

  ###########################
  ##         SOPS          ##
  ###########################
  sops = {
    age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
    defaultSopsFile = "${inputs.self}/secrets/secrets.nix";
    secrets = { };
    validateSopsFiles = false;
  };

  ###########################
  ##         USERS         ##
  ###########################
  users = {
    mutableUsers = false;
    users = {
      ${user.name} = {
        description = "Raspberry Pi";
        hashedPassword = user.pass;
        isNormalUser = true;
        extraGroups = [
          "gpio"
          "docker"
          "input"
          "wheel"
        ];
        openssh.authorizedKeys.keys = ssh.userKeys;
      };

      root.initialHashedPassword = "!"; # Disable root login
    };
  };
}
