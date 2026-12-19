# nixos-systems

NixOS host configurations (`os/`), Home Manager (`home/`), and the `dotfiles/` submodule.

```sh
just os-switch      # nh os switch . -H <host> (from os/)
just hm-switch      # nh home switch . -c <host> (from home/)
just dotfiles-apply # chezmoi apply after dotfiles submodule init
```

## Per-host sops keys

This branch contains the per-host sops key migration only; existing hosts keep their current disk layouts and `hardware-configuration.nix`.

- `~/.config/sops/age/keys.txt` stays the chezmoi/dotfiles encryption key and is no longer a recipient of sops files.
- A separate admin/recovery age key is kept only in the password manager, never on a host.
- Each host has its own age key in the password manager, installed root-only at `/var/lib/sops/age/keys.txt`.
- `os/modules/resources/common.yaml` (`vpn_auth`, `vpn_ca`, `opencode_go_key`) is encrypted to the admin key plus all host keys.
- `os/modules/resources/hosts/<host>.yaml` (`syncthing_key_<host>`, `syncthing_cert_<host>`) is encrypted to the admin key plus that host's key only.
- The old `os/modules/resources/secrets.yaml` is kept until all hosts are verified on the new files, then can be removed with `git rm`.

### Installing each host's key before `just os-switch`

1. Restore `<host>.key` from the password manager to the host (temporary path outside the repo).
2. Install it root-only:

   ```sh
   sudo install -d -m 700 -o root -g root /var/lib/sops/age
   sudo install -m 600 -o root -g root /path/to/<host>.key /var/lib/sops/age/keys.txt
   ```

3. Optionally verify decryption before switching:

   ```sh
   sudo SOPS_AGE_KEY_FILE=/var/lib/sops/age/keys.txt \
     nix shell nixpkgs#sops -c sops --decrypt os/modules/resources/hosts/<host>.yaml >/dev/null
   ```

4. Run `just os-switch` and confirm `/run/secrets/{opencode_go_key,vpn_auth,vpn_ca}` exist and Syncthing/VPN work.

Repeat per host (`cubed` already has its key installed). `tincan` has sops and Syncthing disabled, so it needs no key yet; its public key and `.sops.yaml` rule are ready for when it does.

To edit secrets later, use the admin key from the password manager: `SOPS_AGE_KEY_FILE=/path/to/admin.key sops os/modules/resources/hosts/framework.yaml`. The one-time migration script is kept at `scripts/sops-migrate.sh` (`just sops-migrate`), but has already been run.
