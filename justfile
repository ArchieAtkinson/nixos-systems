host := `hostname`

default: os-switch hm-switch dotfiles-apply

[working-directory: 'os']
os-switch *ARGS:
    nh os switch . -H {{host}} {{ARGS}} 

[working-directory: 'home']
hm-switch *ARGS:
    nh home switch . -c {{host}} {{ARGS}}

clean:
    nh clean all

# Initialize submodules on an existing clone (fresh clones: git clone --recurse-submodules)
dotfiles-init:
    git submodule update --init --recursive

# Apply dotfiles (chezmoi-owned config: opencode, yazi, fish, helix, ...)
dotfiles-apply: dotfiles-init
    chezmoi apply

# Pull latest dotfiles, apply them, and stage the gitlink bump for review
dotfiles-update:
    git submodule update --remote dotfiles
    chezmoi apply
    git add dotfiles
    echo "Review with: git diff --cached dotfiles && git commit"

# One-time migration to per-host sops keys (see scripts/sops-migrate.sh)
sops-migrate:
    nix shell nixpkgs#age nixpkgs#sops nixpkgs#python3 -c bash scripts/sops-migrate.sh
