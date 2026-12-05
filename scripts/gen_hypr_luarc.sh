#!/usr/bin/env bash
# Generate .luarc.json pointing lua-language-server at the Hyprland Lua stubs
# of the Hyprland package used by the x1 configuration.
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
out_file="$repo_root/home/orbit/desktop/hyprland/.luarc.json"

hyprland_path="$(nix build --no-link --print-out-paths \
  "$repo_root#nixosConfigurations.x1.config.programs.hyprland.package.out")"

stubs="$hyprland_path/share/hypr/stubs"
if [[ ! -d "$stubs" ]]; then
  echo "error: stubs not found at $stubs" >&2
  exit 1
fi

cat >"$out_file" <<EOF
{
  "workspace": {
    "library": [
      "$stubs"
    ]
  }
}
EOF

echo "wrote $out_file -> $stubs"
