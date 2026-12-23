{
  config,
  lib,
  pkgs,
  ...
}:
# Proton VPN as plain WireGuard profiles in NetworkManager, plus a kill
# switch. Driven from the Quickshell control center (VPN tile,
# controlcenter/VpnDetail.qml + services/ProtonVpn.qml).
#
# Adding a server:
#   1. account.protonvpn.com -> Downloads -> WireGuard configuration:
#      platform "GNU/Linux", pick a server, NetShield/VPN Accelerator as
#      you like, "Create". Each download has its own key pair.
#   2. Put its PrivateKey in secrets/x1.yaml as `protonvpn_<name>`
#      (`sops secrets/x1.yaml`).
#   3. Add it to `nyx.protonvpn.servers` with the [Peer] PublicKey and
#      Endpoint from the file.
#
# Each server becomes the NM connection "proton-<name>" on interface
# "pvpn-<name>". The list the shell shows is /etc/protonvpn/servers.json.
let
  cfg = config.nyx.protonvpn;

  serverType = lib.types.submodule (
    { ... }:
    {
      options = {
        country = lib.mkOption {
          type = lib.types.strMatching "[A-Z]{2}";
          example = "CH";
          description = "ISO 3166 country code of the exit (flag + label in the shell).";
        };
        city = lib.mkOption {
          type = lib.types.str;
          default = "";
          example = "Zurich";
        };
        label = lib.mkOption {
          type = lib.types.str;
          default = "";
          example = "CH#123 (Secure Core)";
          description = "Shown under the city; e.g. Proton's server name.";
        };
        publicKey = lib.mkOption {
          type = lib.types.str;
          description = "[Peer] PublicKey from the downloaded config.";
        };
        endpoint = lib.mkOption {
          type = lib.types.strMatching "[0-9.]+:[0-9]+";
          example = "185.159.157.1:51820";
          description = "[Peer] Endpoint (IPv4:port) from the downloaded config.";
        };
        ipv6 = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = ''
            The server gives an IPv6 address (the config's Address has a
            2a07:… entry). Without it IPv6 still goes to the tunnel, from a
            link-local address only, so it fails at once (apps fall back to
            IPv4) instead of leaking outside the VPN.
          '';
        };
      };
    }
  );

  # Interface names are limited to 15 chars: "pvpn-" + up to 10.
  nameOk = n: builtins.match "[a-z0-9]{1,10}" n != null;
  envVar = n: "PROTONVPN_KEY_${lib.toUpper n}";
  connId = n: "proton-${n}";
  iface = n: "pvpn-${n}";
  endpointIp = s: builtins.head (lib.splitString ":" s.endpoint);

  serversJson = pkgs.writeText "protonvpn-servers.json" (
    builtins.toJSON {
      killSwitchUnit = "protonvpn-killswitch.service";
      servers = lib.mapAttrsToList (n: s: {
        name = n;
        id = connId n;
        iface = iface n;
        inherit (s) country city label;
        endpoint = s.endpoint;
      }) cfg.servers;
    }
  );

  endpoints = lib.unique (lib.mapAttrsToList (_: endpointIp) cfg.servers);
  private4 = "10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16, 169.254.0.0/16, 224.0.0.0/4";
  private6 = "fe80::/10, fc00::/7, ff00::/8";

  # Everything leaving the machine (or forwarded for containers/VMs) must
  # go through a pvpn-* tunnel; the only exceptions are the WireGuard
  # handshakes to the Proton endpoints, DHCP / neighbour discovery and,
  # with allowLan, the local network.
  killSwitchRules = pkgs.writeText "protonvpn-killswitch.nft" ''
    table inet protonvpn_killswitch {}
    delete table inet protonvpn_killswitch
    table inet protonvpn_killswitch {
      chain output {
        type filter hook output priority filter - 10; policy drop;
        oifname "lo" accept
        oifname "pvpn-*" accept
        ${lib.optionalString (endpoints != [ ]) ''
          ip daddr { ${lib.concatStringsSep ", " endpoints} } udp dport 51820 accept
              # Latency pings from the server list (ProtonVpn.qml).
              ip daddr { ${lib.concatStringsSep ", " endpoints} } icmp type echo-request accept''}
        ${lib.concatMapStringsSep "\n    " (e: "${e} accept") cfg.killSwitch.extraAllowed}
        udp sport 68 udp dport 67 accept
        udp sport 546 udp dport 547 accept
        icmpv6 type { nd-router-solicit, nd-neighbor-solicit, nd-neighbor-advert } accept
        ${lib.optionalString cfg.killSwitch.allowLan ''
          ip daddr { ${private4} } accept
              ip6 daddr { ${private6} } accept''}
      }
      chain forward {
        type filter hook forward priority filter - 10; policy drop;
        oifname "pvpn-*" accept
        ct state established,related accept
        ip daddr { ${private4} } accept
        ip6 daddr { ${private6} } accept
      }
    }
  '';

  nft = "${pkgs.nftables}/bin/nft";
  flag = "/var/lib/protonvpn/killswitch";
in
{
  options.nyx.protonvpn = {
    enable = lib.mkEnableOption "Proton VPN WireGuard profiles and kill switch";

    servers = lib.mkOption {
      type = lib.types.attrsOf serverType;
      default = { };
      description = ''
        Proton WireGuard servers, by short name ([a-z0-9], max 10 chars).
        Each needs a sops secret `protonvpn_<name>` holding its PrivateKey.
      '';
    };

    address4 = lib.mkOption {
      type = lib.types.str;
      default = "10.2.0.2/32";
      description = "[Interface] Address (IPv4); the same in every Proton config.";
    };
    address6 = lib.mkOption {
      type = lib.types.str;
      default = "2a07:b944::2:2/128";
      description = "[Interface] Address (IPv6); the same in every Proton config.";
    };
    dns = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "10.2.0.1";
      description = ''
        Push this DNS server while connected. null keeps the system resolver
        (routedns, DoT), whose queries go through the tunnel anyway.
      '';
    };

    restartOnChange = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "routedns.service" ];
      description = ''
        Units to restart (if running) when a Proton tunnel comes up or goes
        down. For local resolvers that keep upstream connections open:
        ones opened before the switch carry the old source address and
        silently die once traffic moves into (or out of) the tunnel.
      '';
    };

    killSwitch = {
      allowLan = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Keep the local network (printers, homelab, phone) reachable while the kill switch blocks.";
      };
      extraAllowed = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        example = [ ''oifname "homelab*"'' ];
        description = "Extra nft match expressions to let through (each gets `accept`).";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = lib.mapAttrsToList (n: _: {
      assertion = nameOk n;
      message = "nyx.protonvpn.servers.${n}: names must be [a-z0-9], at most 10 characters.";
    }) cfg.servers;

    sops.secrets = lib.mapAttrs' (n: _: lib.nameValuePair "protonvpn_${n}" { }) cfg.servers;

    sops.templates."protonvpn.env" = lib.mkIf (cfg.servers != { }) {
      content = lib.concatLines (
        lib.mapAttrsToList (n: _: "${envVar n}=${config.sops.placeholder."protonvpn_${n}"}") cfg.servers
      );
      restartUnits = [ "NetworkManager-ensure-profiles.service" ];
    };

    networking.networkmanager.ensureProfiles = lib.mkIf (cfg.servers != { }) {
      environmentFiles = [ config.sops.templates."protonvpn.env".path ];
      profiles = lib.mapAttrs' (
        n: s:
        lib.nameValuePair (connId n) {
          connection = {
            id = connId n;
            type = "wireguard";
            interface-name = iface n;
            autoconnect = false;
          };
          wireguard.private-key = "\$${envVar n}";
          "wireguard-peer.${s.publicKey}" = {
            endpoint = s.endpoint;
            allowed-ips = "0.0.0.0/0;::/0;";
            persistent-keepalive = 25;
          };
          ipv4 = {
            method = "manual";
            address1 = cfg.address4;
          }
          // lib.optionalAttrs (cfg.dns != null) {
            dns = "${cfg.dns};";
            dns-priority = -50;
          };
          ipv6 =
            if s.ipv6 then
              {
                method = "manual";
                address1 = cfg.address6;
              }
            else
              { method = "link-local"; };
        }
      ) cfg.servers;
    };

    environment.etc."protonvpn/servers.json".source = serversJson;

    # NetworkManager runs this (as root) on every interface event, whoever
    # switched the VPN: the shell, failover, reconnect or nmcli by hand.
    #
    # Every pvpn-* up / down (re)starts one transient job, which:
    #   - waits 1.5 s first: a newer event stops it and starts a fresh one,
    #     so a switch (down + up) or a failover chain restarts once, not
    #     once per event (bursts had hit the unit's start limit, leaving
    #     no DNS at all);
    #   - if a tunnel is up, waits until a ping gets through it (a free
    #     server often passes nothing for a few seconds; restarting then
    #     makes the resolver time out and fall back to Cloudflare / Google);
    #   - clears a failed state, then restarts the units.
    networking.networkmanager.dispatcherScripts = lib.mkIf (cfg.restartOnChange != [ ]) [
      {
        type = "basic";
        source =
          let
            systemctl = "${pkgs.systemd}/bin/systemctl";
            units = lib.escapeShellArgs cfg.restartOnChange;
            refresh = pkgs.writeShellScript "protonvpn-dns-refresh" ''
              # Absolute paths: a transient unit's PATH has no coreutils.
              sleep=${pkgs.coreutils}/bin/sleep
              $sleep 1.5
              for dev in /sys/class/net/pvpn-*; do
                [ -e "$dev" ] || continue
                iface=''${dev##*/}
                for _ in {1..30}; do
                  # Gone (failover moved on): its own event starts a new job.
                  [ -e "$dev" ] || exit 0
                  ${pkgs.iputils}/bin/ping -n -q -c 1 -W 1 -I "$iface" 1.1.1.1 >/dev/null 2>&1 && break
                  $sleep 0.5
                done
                break
              done
              ${systemctl} reset-failed ${units} 2>/dev/null
              for u in ${units}; do
                ${systemctl} -q is-enabled "$u" && ${systemctl} restart "$u"
              done
              exit 0
            '';
          in
          pkgs.writeShellScript "protonvpn-on-change" ''
            # $1 = interface, $2 = action
            case "$1" in pvpn-*) ;; *) exit 0 ;; esac
            case "$2" in up | down) ;; *) exit 0 ;; esac
            ${systemctl} stop protonvpn-dns-refresh.service 2>/dev/null
            ${pkgs.systemd}/bin/systemd-run --no-block --collect --quiet \
              --unit=protonvpn-dns-refresh ${refresh}
          '';
      }
    ];

    # The kill switch: rules loaded by protonvpn-killswitch.service, which
    # starts at boot while the flag file exists. The shell flips it through
    # the -on / -off units (the only ones it may start without a password).
    # Our table lives outside networking.nftables, whose reload flushes the
    # whole ruleset, so the rules are put back after every firewall
    # restart / reload.
    systemd.services.protonvpn-killswitch = {
      description = "Proton VPN kill switch (block traffic outside the tunnel)";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-pre.target" ];
      before = [ "network-pre.target" ];
      after = [ "nftables.service" ];
      partOf = [ "nftables.service" ];
      unitConfig = {
        ConditionPathExists = flag;
        ReloadPropagatedFrom = [ "nftables.service" ];
      };
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = "${nft} -f ${killSwitchRules}";
        ExecReload = "${nft} -f ${killSwitchRules}";
        ExecStop = "-${nft} delete table inet protonvpn_killswitch";
      };
      # New rules (a server or option changed): reload, not restart. A
      # restart runs ExecStop first, which deletes the table, and traffic
      # could leave outside the tunnel until the unit starts again later in
      # the switch. ExecReload swaps the table in one nft transaction.
      restartTriggers = [ killSwitchRules ];
      reloadIfChanged = true;
    };

    systemd.services.protonvpn-killswitch-on = {
      description = "Turn the Proton VPN kill switch on (and keep it on across boots)";
      serviceConfig = {
        Type = "oneshot";
        StateDirectory = "protonvpn";
        ExecStart = [
          "${pkgs.coreutils}/bin/touch ${flag}"
          "${pkgs.systemd}/bin/systemctl start protonvpn-killswitch.service"
        ];
      };
    };

    systemd.services.protonvpn-killswitch-off = {
      description = "Turn the Proton VPN kill switch off";
      serviceConfig = {
        Type = "oneshot";
        StateDirectory = "protonvpn";
        ExecStart = [
          "${pkgs.coreutils}/bin/rm -f ${flag}"
          "${pkgs.systemd}/bin/systemctl stop protonvpn-killswitch.service"
        ];
      };
    };

    security.polkit.extraConfig = ''
      // Proton VPN kill switch from the control center, without a password,
      // only from the active local session.
      polkit.addRule(function(action, subject) {
        if (action.id == "org.freedesktop.systemd1.manage-units" &&
            subject.local && subject.active && subject.isInGroup("users")) {
          var unit = action.lookup("unit");
          if ((unit == "protonvpn-killswitch-on.service" ||
               unit == "protonvpn-killswitch-off.service") &&
              action.lookup("verb") == "start")
            return polkit.Result.YES;
        }
      });
    '';
  };
}
