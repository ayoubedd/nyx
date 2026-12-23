{ config, ... }:
{
  imports = [
    ./routedns
  ];

  networking.wireguard.enable = true;

  # Proton VPN (profiles/nixos/apps/protonvpn.nix). Add each server's
  # PrivateKey as `protonvpn_<name>` to secrets/x1.yaml *before* listing
  # it here, or sops-install-secrets fails.
  nyx.protonvpn = {
    enable = true;
    servers = import ./protonvpn-servers.nix;
    # routedns keeps its DoH / DoT connections open; after a switch they
    # carry the old source address and die, and it falls back to
    # Cloudflare / Google. A restart reopens them on the right path.
    restartOnChange = [ "routedns.service" ];
  };
  networking.firewall.allowPing = false;

  networking.wg-quick.interfaces = {
    homelab = {
      autostart = false;
      type = "wireguard";
      address = [ "10.100.0.3/32" ];
      listenPort = 1235;
      mtu = 1360;
      privateKeyFile = config.sops.secrets.wg_privkey.path;
      peers = [
        {
          publicKey = "Vop9YfQn9rwtRaPAc/mxWV+NSXbZCZqlWoVwDoCzT2w=";
          allowedIPs = [
            "10.1.2.0/24"
            "10.1.1.0/24"
          ];
          endpoint = "casa-vpn.ayoubedd.me:51820";
          persistentKeepalive = 25;
        }
      ];
    };

    homelab-all = {
      autostart = false;
      type = "wireguard";
      address = [ "10.100.0.3/32" ];
      listenPort = 1235;
      mtu = 1360;
      privateKeyFile = config.sops.secrets.wg_privkey.path;
      peers = [
        {
          publicKey = "Vop9YfQn9rwtRaPAc/mxWV+NSXbZCZqlWoVwDoCzT2w=";
          # "::/0" too: the tunnel carries no IPv6 (the address above is
          # IPv4 only), but without it IPv6 keeps the network's own default
          # route and leaves outside the "full" tunnel. With it wg-quick
          # routes IPv6 into the tunnel, where it goes nowhere, and
          # applications fall back to IPv4.
          allowedIPs = [
            "0.0.0.0/0"
            "::/0"
          ];
          endpoint = "casa-vpn.ayoubedd.me:51820";
          persistentKeepalive = 25;
        }
      ];
    };
  };
}
