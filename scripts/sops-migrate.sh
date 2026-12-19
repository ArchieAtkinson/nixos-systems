#!/usr/bin/env bash
# One-time migration from the single shared sops key to:
#   - a new admin/recovery key (password manager only, never on hosts)
#   - one sops key per host (private keys kept in password manager, installed
#     root-only at /var/lib/sops/age/keys.txt)
#   - common.yaml (admin + all hosts) and hosts/<host>.yaml (admin + that host)
#
# Run on a current system that still has the old key (default
# ~/.config/sops/age/keys.txt, or set OLD_AGE_KEY_FILE):
#
#   nix shell nixpkgs#age nixpkgs#sops nixpkgs#python3 -c bash scripts/sops-migrate.sh
#
# Set KEYS_DIR to choose where new private keys are written (default
# ~/sops-keys). Move them into your password manager and delete that directory
# afterwards. The existing ~/.config/sops/age/keys.txt stays as the
# chezmoi/dotfiles key and is no longer a recipient of sops files.
set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
repo_root=$(git -C "$script_dir/.." rev-parse --show-toplevel)
cd "$repo_root"

hosts=(xps framework cubed tincan)
resources=os/modules/resources
old_secrets="$resources/secrets.yaml"
old_key="${OLD_AGE_KEY_FILE:-$HOME/.config/sops/age/keys.txt}"
keys_dir="${KEYS_DIR:-$HOME/sops-keys}"

for tool in age-keygen sops python3; do
  command -v "$tool" >/dev/null || {
    echo "missing '$tool'; run this via: nix shell nixpkgs#age nixpkgs#sops nixpkgs#python3 -c bash scripts/sops-migrate.sh" >&2
    exit 1
  }
done

[[ -f "$old_secrets" ]] || { echo "old secrets not found: $old_secrets" >&2; exit 1; }
[[ -f "$old_key" ]] || { echo "old age key not found: $old_key" >&2; exit 1; }

if [[ -e "$keys_dir" ]]; then
  echo "refusing to overwrite existing keys directory: $keys_dir" >&2
  echo "set KEYS_DIR to a new directory or move the old one away" >&2
  exit 1
fi

new_secret_files=("$resources/common.yaml")
for h in "${hosts[@]}"; do
  new_secret_files+=("$resources/hosts/$h.yaml")
done
for f in "${new_secret_files[@]}"; do
  if [[ -e "$f" ]]; then
    echo "refusing to overwrite existing $f; migration already ran?" >&2
    exit 1
  fi
done

echo "Generating admin + per-host age keys in $keys_dir"
install -d -m 700 "$keys_dir"
declare -A pub
for name in admin "${hosts[@]}"; do
  key="$keys_dir/$name.key"
  age-keygen -o "$key" 2>/dev/null
  chmod 600 "$key"
  pub[$name]=$(age-keygen -y "$key")
  printf '%s\n' "${pub[$name]}" > "$keys_dir/$name.pub"
  chmod 600 "$keys_dir/$name.pub"
done

common_recipients="${pub[admin]}"
for h in "${hosts[@]}"; do
  common_recipients+=",${pub[$h]}"
done

{
  cat <<EOF
creation_rules:
  - path_regex: resources/common\\.yaml\$
    age: >-
      $common_recipients
EOF
  for h in "${hosts[@]}"; do
    cat <<EOF
  - path_regex: resources/hosts/${h}\\.yaml\$
    age: >-
      ${pub[admin]},${pub[$h]}
EOF
  done
} > os/.sops.yaml

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

echo "Decrypting old secrets with $old_key"
SOPS_AGE_KEY_FILE="$old_key" sops --decrypt --output-type json "$old_secrets" > "$tmp/old.json"

python3 - "$tmp/old.json" "$tmp" <<'PY'
import json
import os
import re
import sys

src, outdir = sys.argv[1], sys.argv[2]
with open(src) as f:
    data = json.load(f)

hosts = ["xps", "framework", "cubed", "tincan"]
common_keys = ["vpn_auth", "vpn_ca", "opencode_go_key"]
common = {}
per_host = {h: {} for h in hosts}

for key, value in data.items():
    if key == "sops":
        continue
    m = re.match(r"syncthing_(?:key|cert)_(.+)$", key)
    if m:
        host = m.group(1)
        if host not in per_host:
            per_host[host] = {}
        per_host[host][key] = value
    elif key in common_keys:
        common[key] = value
    else:
        print(f"warning: unrecognized secret '{key}'; keeping it in common.yaml", file=sys.stderr)
        common[key] = value

if not common:
    raise SystemExit("no common secrets found; refusing to create an empty common.yaml")

def dump(path, obj):
    # JSON is valid YAML; sops will parse it and emit normal YAML on edit.
    with open(path, "w") as f:
        json.dump(obj, f, indent=2, sort_keys=True)
        f.write("\n")

dump(os.path.join(outdir, "common.yaml"), common)
for host, values in per_host.items():
    if values:
        dump(os.path.join(outdir, f"{host}.yaml"), values)
PY

encrypt() {
  local plain="$1" dest="$2" recipients="$3"
  local cfg="$tmp/encrypt-config.yaml"
  cat > "$cfg" <<EOF
creation_rules:
  - path_regex: .*
    age: $recipients
EOF
  install -d -m 755 "$(dirname "$dest")"
  sops --config "$cfg" --encrypt "$plain" > "$dest"
}

echo "Encrypting new secret files"
encrypt "$tmp/common.yaml" "$resources/common.yaml" "$common_recipients"
for h in "${hosts[@]}"; do
  if [[ -f "$tmp/$h.yaml" ]]; then
    encrypt "$tmp/$h.yaml" "$resources/hosts/$h.yaml" "${pub[admin]},${pub[$h]}"
  fi
done

echo "Verifying recipients"
SOPS_AGE_KEY_FILE="$keys_dir/admin.key" sops --decrypt "$resources/common.yaml" >/dev/null
for h in "${hosts[@]}"; do
  SOPS_AGE_KEY_FILE="$keys_dir/$h.key" sops --decrypt "$resources/common.yaml" >/dev/null
  if [[ -f "$resources/hosts/$h.yaml" ]]; then
    SOPS_AGE_KEY_FILE="$keys_dir/admin.key" sops --decrypt "$resources/hosts/$h.yaml" >/dev/null
    SOPS_AGE_KEY_FILE="$keys_dir/$h.key" sops --decrypt "$resources/hosts/$h.yaml" >/dev/null
  fi
done

cat <<EOF

Migration complete.

New private keys are in: $keys_dir
  admin.key      -> keep ONLY in password manager (sops admin/recovery)
  <host>.key     -> keep in password manager; install on that host at
                    /var/lib/sops/age/keys.txt (root, mode 0600)

1. Copy every .key file into your password manager now, then:
     rm -rf "$keys_dir"
2. On each current host, before the next nixos-rebuild switch, install its key:
     sudo install -d -m 700 -o root -g root /var/lib/sops/age
     sudo install -m 600 -o root -g root <host>.key /var/lib/sops/age/keys.txt
   (The dotfiles key at ~/.config/sops/age/keys.txt stays as-is for chezmoi.)
3. Commit the new os/.sops.yaml and os/modules/resources/{common,hosts}/*.yaml.
4. After all hosts are switched and verified, remove the old shared file:
     git rm os/modules/resources/secrets.yaml
EOF
