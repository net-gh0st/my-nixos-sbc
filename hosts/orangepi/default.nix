{ config, lib, pkgs, ... }:

{
  imports = [ ./hardware.nix ];
  boot.loader.grub.enable = false;
  boot.loader.generic-extlinux-compatible.enable = true;  
  networking.networkmanager.enable = true;
  programs.mtr.enable = true;
  programs.gnupg.agent = {
    enable = true;
    enableSSHSupport = true;
  };
  boot.kernelPackages = pkgs.linuxPackages_latest;
  hardware.enableRedistributableFirmware = true;
  hardware.deviceTree.enable = true;
  hardware.deviceTree.name = "allwinner/sun50i-h618-orangepi-zero3.dtb";

  boot.binfmt.emulatedSystems = [ "x86_64-linux" ];

  nix.settings.substituters = [ "https://cache.nixos.org" ];
  users.users.nixos = {
    isNormalUser = true;
    extraGroups = [ "wheel" ]; 
    packages = with pkgs; [
      tree
    ];
  };


  virtualisation.podman = {
    enable = true;
    # Создает алиас команды docker -> podman
    dockerCompat = true;
    # Создает сокет /run/podman/podman.sock и линкует его в /var/run/docker.sock
    dockerSocket.enable = true;
    # Автоматически очищает старые образы и контейнеры
    autoPrune.enable = true;
    # Настройка DNS внутри контейнеров (важно для работы сети в CI)
    defaultNetwork.settings.dns_enabled = true;
  };
  
  zramSwap.enable = true;
  zramSwap.memoryPercent = 50;
  nix.settings.trusted-users = [ "root" "nixos" "vlad" ]; 
  services.postgresql = {
    enable = true;
    package = pkgs.postgresql_16;
    settings = {
      # Оптимизация для 4ГБ общей памяти
      shared_buffers = "1GB"; 
      effective_cache_size = "3GB";
      maintenance_work_mem = "256MB";
      checkpoint_completion_target = 0.9;
      wal_buffers = "16MB";
      default_statistics_target = 100;
      random_page_cost = 1.1; # Низкое значение специально для SSD
      effective_io_concurrency = 200;
    };
  };
  services.gitea = {
    enable = true;
    database.type = "postgres";
    settings = {
      actions.ENABLED = true;
#      server.HTTP_ADDR = "0.0.0.0";
      server.PROTOCOL = "http+unix";
      server.ROOT_URL = "https://git.evergreen-pnk.ru/";
      server.DOMAIN = "git.evergreen-pnk.ru";
      server.HTTP_GIT_TIMEOUT = 1200;
      lfs = {
        MAX_FILE_SIZE = 10737418240;
      };
      "git.timeout" = {
        DEFAULT = 800;
        CLONE = 5400;
	PULL = 1200;
	MIGRATE = 6400;
	GC = 60;
      };
      mirror = {
        DEFAULT_INTERVAL = "12h";
      };
    };
  };
  services.nginx = {
    enable = true;
    recommendedProxySettings = true;
    recommendedTlsSettings = true;
    virtualHosts."git.evergreen-pnk.ru" = {
      forceSSL = true;
      sslCertificate = "/etc/cert.pem";
      sslCertificateKey = "/etc/key.pem";
#      useACMEHost = "git.evergreen-pnk.ru";
      locations."/" = {
        proxyPass = "http://unix:/run/gitea/gitea.sock";
      };
      extraConfig = ''
        proxy_read_timeout 1200s;
        proxy_connect_timeout 1200s;
        proxy_send_timeout 1200s;
        client_max_body_size 0;
      '';
    };
    /* ... other virtual hosts ... */
  };
#  security.acme = {
#    acceptTerms = true;
#    defaults.email = "vlad@git.evergreen-pnk.ru";
#    certs."git.evergreen-pnk.ru" = {
#      csr = "/home/nixos/cert.pem";
#      csrKey = "/home/nixos/key.pem";
#    };
#  };
  users.users.nixos.password = "q2w4e6r8";
  environment.systemPackages = with pkgs; [
    vim # Do not forget to add an editor to edit configuration.nix! The Nano editor is also installed by default.
    podman-compose
    podman
    fuse-overlayfs
    runc
    wget
    htop
    btop
    git
    wget
    curl
    gitea
  ];
 services.gitea-actions-runner.instances.default = {
    enable = true;
    name = "orange-runner";
    url = "https://git.evergreen-pnk.ru";
    tokenFile = "/var/lib/gitea-runner-token";
    labels = [ "arm64-linux" "native-arm64:host" "docker-arm64:docker://node:18-bullseye" ];
    settings = {
      container = {
        # Указываем раннеру использовать сокет Podman
        docker_host = "unix:///run/podman/podman.sock";
        # Настройка сети (host позволяет контейнерам видеть localhost платы)
        network = "host";
        # Принудительно используем архитектуру arm64 для контейнеров
        valid_volumes = [ "/var/run/podman/podman.sock" ];
      };

    };
  };

  networking.firewall = {
    enable = true; # Файрвол включен по умолчанию, но лучше прописать явно
  
    # Открываем TCP порты
    allowedTCPPorts = [ 
      22   # SSH (обычно открыт по умолчанию, если сервис включен)
      80   # HTTP (Nginx)
      443  # HTTPS (Nginx)
      3000 # Gitea / Forgejo
    ];

    # Открываем UDP порты
    allowedUDPPorts = [ 
      51820 # Wireguard (если используете)
    ];
  };

  services.openssh.enable = true;
  system.stateVersion = "25.11"; 
}
