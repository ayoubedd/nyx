alias build := build-switch-nixos
alias b := build-switch-nixos

hostname := `hostname`

# Documentation
default:
  @just --list

# Build and switch nixos config
build-switch-nixos machine=hostname:
  sudo nixos-rebuild switch --flake '.#{{ machine }}'

# Update all flake inputs
upp:
  nix flake update

# Update target flake input
up *targets:
  nix flake update {{ targets }}

# Garbage collect store paths and generations older than `age` (default 14d).
# Keeps recent rollbacks; nix.gc also runs weekly on its own.
gc age="14d":
  sudo nix-collect-garbage --delete-older-than {{ age }}
  nix-collect-garbage --delete-older-than {{ age }}

# Format all files
fmt:
  nix fmt

# Regenerate .luarc.json (Hyprland Lua API stubs for the language server)
luarc:
  bash ./scripts/gen_hypr_luarc.sh

# Prepare machine disk for a nix fresh install (DESTROYS the disk)
[confirm("This wipes the target disk. Continue?")]
prep-disk machine:
  sudo disko --flake '.#{{ machine }}' --mode destroy,format,mount --root-mountpoint /mnt

# Install nixos. The cache and key are the ones in profiles/nixos/common/nix.nix:
# the new system's config is not active yet, and without them the CachyOS
# kernel is compiled on the spot.
nix-os-install machine:
  sudo nixos-install --flake '.#{{ machine }}' --root /mnt \
    --option extra-substituters 'https://cache.lantian.pub/lantian' \
    --option extra-trusted-public-keys 'lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ='

# Format disk and install nixos on target machine
install-nix machine:
  @just prep-disk '{{ machine }}'
  @just nix-os-install '{{ machine }}'

# Whether tpm-enroll asks for a PIN: `just pin=no tpm-enroll` enrolls without.
pin := "yes"

# Re-enroll the LUKS TPM2 key against the pcrlock policy (run after a rebuild,
# or when boot asks for the passphrase, e.g. after a BIOS/firmware update).
# With a PIN (asked here, then at every boot): the measured PCRs (0, 1, 2, 7,
# hosts/x1/hardware.nix) say nothing about which volume was opened, so a TPM
# slot without one releases the key to anything the signed initrd boots.
# Without a PIN (unattended unlock): `just pin=no tpm-enroll`.
tpm-enroll device="/dev/disk/by-partlabel/disk-disk1-root":
  sudo systemd-cryptenroll '{{ device }}' \
    --wipe-slot=tpm2 \
    --tpm2-device=auto \
    --tpm2-with-pin='{{ pin }}' \
    --tpm2-pcrlock=/var/lib/systemd/pcrlock.json

# Create hashed password
mkpasswd:
  mkpasswd -R 10000 -m sha-512

# Proton VPN: WireGuard .conf files in `dir` -> hosts/x1/net/protonvpn-servers.nix
# + <dir>/protonvpn-secrets.yaml (paste into `sops secrets/x1.yaml`).
protonvpn-import dir:
  scripts/protonvpn-import.sh {{ dir }}
