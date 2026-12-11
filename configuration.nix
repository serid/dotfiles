# Edit this configuration file to define what should be installed on
# your system. Help is available in the configuration.nix(5) man page, on
# https://search.nixos.org/options and in the NixOS manual (`nixos-help`).

{ config, pkgs, pkgs-xray, pkgs-jetbrains, pkgs-lmstudio, pkgs-unstable, lib, ... }:
{
  fileSystems."/".options = [ "defaults" "size=32G" "mode=755" "noatime" ];
  fileSystems."/nix".options = [ "noatime" ];
  fileSystems."/persist".options = [ "noatime" ];
  fileSystems."/persist".neededForBoot = true;
  fileSystems."/workshop".options = [ "noatime" ];

  fileSystems."/boot".options = [ "noatime" ];

  # Use the systemd-boot EFI boot loader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  environment.persistence."/persist" = {
    directories = [
      "/etc/nixos"
      "/var/lib/nixos"
      "/var/log"

      #"/etc/NetworkManager/system-connections"
      { directory = "/var/lib/qBittorrent/"; user = "qbittorrent"; group = "qbittorrent"; }
    ] ++
    map (x: { directory = x; user = "jit"; group = "users"; })
      (lib.importTOML ./home-linker/persisted-directories.toml).paths;

    files = [
      "/etc/machine-id"
    ] ++
    map (x: { file = x; parentDirectory = { user = "jit"; group = "users"; }; })
      (lib.importTOML ./home-linker/persisted-files.toml).paths;
  };

  security.sudo.extraConfig = ''
    # Disarm lectures lest they be shown every reboot
    Defaults lecture = never
  '';

  # Use latest kernel.
  boot.kernelPackages = pkgs.linuxPackages_latest;
  boot.kernel.sysctl."kernel.sysrq" = 1;

  boot.zswap = {
    enable = true;
  };

  systemd.network.enable = true;
  systemd.network.networks."10000000-lan" = {
    # Ethernet interface aka enp2s0, though pci path is more stable
    matchConfig.Path = "pci-0000:02:00.0";
    networkConfig.DHCP = "ipv4";
    
    # 'Setting individual interfaces to "no" is a perfectly valid choice and should be considered, before disabling the systemd-networkd-wait-online.service entirely, because a working network-online.target is required for some services to properly start without race conditions.'
    linkConfig.RequiredForOnline = "no";
  };
  systemd.network.wait-online.enable = false;
  networking.useDHCP = false; # conflicts with systemd-networkd

  # TODO: toggleable proxying with secret secrets
  # systemd.services.nix-daemon.environment = {
  #   all_proxy = "socks5h://login:password@192.168.0.ip:port";
  #   ALL_PROXY = "socks5h://login:password@192.168.0.ip:port";
  # };

  time.timeZone = "Europe/Moscow";
  i18n = {
    supportedLocales = [ "all" ];
    defaultLocale = "en_IE.UTF-8";
    extraLocaleSettings = {
      LC_COLLATE = "C.UTF-8";
    };
  };

  powerManagement.cpuFreqGovernor = "performance";

  nixpkgs.config.allowUnfree = true;
  nix.extraOptions = ''
    extra-experimental-features = nix-command
    extra-experimental-features = flakes
  '';

  users.mutableUsers = false;
  users.users.root.initialPassword = "m";
  users.users.jit = {
    isNormalUser = true;
    initialPassword = "m";
    extraGroups = [ "wheel" ];
    packages = with pkgs; [
      (writeScriptBin "smart-recent-home-changes" ''
        FIND=${findutils}/bin/find TOMLQ=${yq}/bin/tomlq PERSISTED_FILES=${./home-linker/persisted-files.toml} ${bun}/bin/bun ${./home-linker/smart-recent-home-changes.js} "$@"
      '')
      (writeScriptBin "purge-persistence-volume" ''
        TOMLQ=${yq}/bin/tomlq ${bun}/bin/bun ${./home-linker/purge-persistence-volume.js} "$@"
      '')
      # rust utils
      eza
      bat
      fd
      ripgrep
      dust
      tokei
      wl-clipboard-rs
      
      bun
      nodejs-slim
      python315
      btop
      bubblewrap
      steam-run

      unzip
      ghostty
      meld
      gimp
      vlc
      telegram-desktop
      thunderbird
      firefox
      ungoogled-chromium

      pkgs-lmstudio.lmstudio
      pkgs-unstable.codex

      #kdePackages.karousel
      vial

      blender
      ffmpeg-headless
      libreoffice
      proxychains-ng
      prismlauncher
      #discord

      pkgs-jetbrains.jetbrains.idea-oss

      vscode
      zed-editor
      nil
    ];
  };

  # List packages installed in system profile.
  # You can use https://search.nixos.org/ to find more packages (and options).
  environment.systemPackages = with pkgs; [
    helix # Do not forget to add an editor to edit configuration.nix! The Nano editor is also installed by default.
    file
    wget
  ];

  services.displayManager.sddm.enable = true;
  services.displayManager.sddm.wayland.enable = true;
  services.desktopManager.plasma6.enable = true;
  environment.plasma6.excludePackages = with pkgs.kdePackages; [
    plasma-browser-integration # Keep me if you use KDE Connect
    kdepim-runtime # Unneeded if you use Thunderbird, etc.
    konsole
    oxygen
    elisa
    kwalletmanager
  ];

  environment.variables = {
    EDITOR = "${pkgs.helix}/bin/hx";
    LESS = "--RAW-CONTROL-CHARS --ignore-case --quit-if-one-screen --quit-on-intr --mouse --wheel-lines=3 --incsearch --search-options=W";
  };
  #services.deluge.enable = true;
  programs.fish.enable = true;
  # todo: port auto-shell
  programs.fish.shellAliases = {
    nix-shell = "nix-shell --run \"$SHELL\"";
    l = "${pkgs.eza}/bin/eza --group-directories-first";
    ll = "l -l";
    la = "l -A";
    tree = "l -Ta";
    fd = "fd --show-errors --hidden"; # Find hidden files too
    pg = "printf '%s\n'"; # print paths matching glob pattern
    mv = "mv -vi";
    cp = "cp -vi";
    rm = "rm -vI";
    rmr = "rm -r";
    j = "jobs";
    o = "xdg-open";
    hexdump = "hexdump -C";
    tar-ex = "tar -xvf";
    poff = "poweroff";
    diff = "diff --color=auto";
    git-river = "${pkgs.git}/bin/git log --all --graph --abbrev-commit --decorate --format=format:'%C(bold blue)%h%C(reset) - %C(bold green)(%ar)%C(reset) %C(white)%s%C(reset) %C(dim white)- %an%C(reset)%C(auto)%d%C(reset)'";
    recent-home-changes = "find ~ -xdev -type f -newermt '30 seconds ago'";
    mount-btrfs-volume = "mkdir -p /tmp/workshop/btrfs-vol; sudo mount /dev/disk/by-label/Notroot /tmp/workshop/btrfs-vol";
    test-proxychains = "proxychains4 curl https://rutracker.org";
    v2rayN = "${pkgs.bubblewrap}/bin/bwrap \\
      --bind / / \\
      --dev /dev \\
      --proc /proc \\
      --bind ${pkgs-xray.xray}/bin/ /home/jit/.local/share/v2rayN/bin/xray/ \\
      -- ${pkgs.v2rayn}/bin/v2rayN";
  };
  programs.fish.interactiveShellInit = ''
    set -g fish_greeting

    source ${./persist.fish}

    function cd; builtin cd $argv && l; end

    function deref-which; which $argv[1] | xargs --no-run-if-empty readlink; end

    # Default "nix develop" does not work with "exec fish"
    function nd
      nix develop $argv -c "$SHELL"
    end

    # Show status and changes to config before enacting them
    function nb
      git -C /workshop/dotfiles status --verbose --verbose
      sudo nixos-rebuild $argv
    end

    function fetch
      nix build --no-link --print-out-paths "nixpkgs#$argv[1]"
    end

    function q
      if test -d $argv[1]
        ${pkgs.eza}/bin/eza $argv
        return
      end
      ${pkgs.bat}/bin/bat $argv
    end

    # Many commands detect pipe and disable color in output.
    # Use `lessinter` to view colored formatted command output in `less`
    function lessinter
      ${pkgs.expect}/bin/unbuffer $argv | less
    end
    
    # Create a new "~/.git-credentials" in encrypted form
    function new_github_token
      echo "https://serid:$argv[1]@github.com" | ${pkgs.openssl}/bin/openssl aes-256-cbc -pbkdf2 -out /workshop/dotfiles/credentials.enc
    end

    function with_github_token
      ${pkgs.openssl}/bin/openssl aes-256-cbc -pbkdf2 -d -in /workshop/dotfiles/credentials.enc -out ~/.git-credentials || return
      $argv
      rm ~/.git-credentials
    end

    function nixgc
      sudo nix-collect-garbage -d

      echo "Deleting old bootloader entries."
      set last_generation $(sudo nix-env -p /nix/var/nix/profiles/system --list-generations | awk 'END {print $1}')
      echo "Keeping generation $last_generation."
      sudo bash -c "cd /boot/loader/entries; ls | grep -v $last_generation | xargs rm"
    end
  '';

  # Drop from Bash into Fish immediately when opening an interactive shell AND not executing a command with "-c"
  programs.bash = {
    interactiveShellInit = ''
      if [[ -z ''${BASH_EXECUTION_STRING} ]]
      then
        export SHELL=${pkgs.fish}/bin/fish
        exec ${pkgs.fish}/bin/fish
      fi
    '';
  };

  programs.git = {
    enable = true;
    config = {
      credential.helper = "store";
        # let git = pkgs.git.override { withLibsecret = true; }; in
        # "${pkgs.git-credential-keepassxc}/bin/git-credential-keepassxc";
    };
  };

  # Vial keyboard configuration rule
  services.udev.extraRules = ''
    KERNEL=="hidraw*", SUBSYSTEM=="hidraw", ATTRS{serial}=="*vial:f64c2b3c*", MODE="0660", GROUP="users", TAG+="uaccess", TAG+="udev-acl"
  '';

  services.qbittorrent.enable = true;

  # This option defines the first version of NixOS you have installed on this particular machine,
  # and is used to maintain compatibility with application data (e.g. databases) created on older NixOS versions.
  #
  # Most users should NEVER change this value after the initial install, for any reason,
  # even if you've upgraded your system to a new NixOS release.
  #
  # This value does NOT affect the Nixpkgs version your packages and OS are pulled from,
  # so changing it will NOT upgrade your system - see https://nixos.org/manual/nixos/stable/#sec-upgrading for how
  # to actually do that.
  #
  # This value being lower than the current NixOS release does NOT mean your system is
  # out of date, out of support, or vulnerable.
  #
  # Do NOT change this value unless you have manually inspected all the changes it would make to your configuration,
  # and migrated your data accordingly.
  #
  # For more information, see `man configuration.nix` or https://nixos.org/manual/nixos/stable/options#opt-system.stateVersion .
  system.stateVersion = "25.05"; # Did you read the comment?
}
