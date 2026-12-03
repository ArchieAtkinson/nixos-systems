{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:

let
  system = pkgs.stdenv.hostPlatform.system;

  # postInstall (completions) fails upstream.
  upstream = inputs.opencode.packages.${system}.opencode.overrideAttrs (old: {
    postInstall = "";
    node_modules = old.node_modules.overrideAttrs (nodeModules: {
      outputHash =
        if system == "x86_64-linux" then
          "sha256-At902X9Dxopt9Z2oHelDXwb9mgM9wPpI44UlQApLVYg="
        else
          nodeModules.outputHash;
    });
  });

  opencodeSandbox = import ../lib/opencode-sandbox.nix {
    inherit pkgs lib;
  };

  # Config tree (~/.config/opencode) is chezmoi-owned from the `dotfiles`
  # submodule (dot_config/opencode/): opencode.json, AGENTS.md, commands/,
  # skills/, quota settings, and sandbox-ports. Real files, not symlinks,
  # so they resolve inside the read-only sandbox mount.
  # The launch guard still requires opencode.json to exist (see below).
  # The PWF plugin handles lifecycle hooks; the skill carries the workflow text.
  planningWithFiles = pkgs.fetchFromGitHub {
    owner = "OthmanAdi";
    repo = "planning-with-files";
    rev = "7673790971ea36c88c3e9119bb2be105a29d7df0";
    hash = "sha256-C80eBzUTVKAtNCjPWmKfJA4yHOkFqGBzM8N4QEX6AtM=";
  };

  configDir = "${config.home.homeDirectory}/.config/opencode";
  dataDir = "${config.home.homeDirectory}/.local/share/opencode";
  stateDir = "${config.home.homeDirectory}/.local/state/opencode";
  cacheDir = "${config.home.homeDirectory}/.cache/opencode";

  # The key is still delivered by the OS-level sops module.
  policyFile = "${configDir}/opencode.json";
  keyFile = "/run/secrets/opencode_go_key";

  wrapped = opencodeSandbox.mkOpencodeSandbox {
    pkg = upstream;
    inherit policyFile keyFile;
  };
in
{
  options.modules.opencode = {
    enable = lib.mkEnableOption "sandboxed OpenCode v2 environment";
  };

  config = lib.mkIf config.modules.opencode.enable {
    # declared binds must exist before launch.
    home.activation.opencodeSandboxDirs = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      run mkdir -p ${
        lib.escapeShellArgs [
          configDir
          dataDir
          cacheDir
          stateDir
        ]
      }
    '';

    # PWF's skill is copied, not symlinked: the skill scanner does not follow
    # symlinked directories. The plugin itself is installed from the npm pin.
    home.activation.opencodePwfSkill = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      run rm -rf "${configDir}/skills/planning-with-files"
      run cp -r --no-preserve=mode \
        "${planningWithFiles}/.opencode/skills/planning-with-files" \
        "${configDir}/skills/planning-with-files"
    '';

    # Config files are chezmoi-owned; the sandbox mounts configDir read-only,
    # so the policy must stay in sync with the allowlist in
    # home/lib/opencode-sandbox.nix (fetch allowlist) by hand.

    home.packages = [ wrapped ];
  };
}
