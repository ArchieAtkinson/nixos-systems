{
  config,
  lib,
  pkgs,
  ...
}:

with lib;

let
  cfg = config.modules.llm;

  # Curated GGUF presets; each pulls a single quantisation from Hugging Face on
  # first start (cached under /var/cache/llama).
  presets = {
    qwen3-8b = {
      hf = "Qwen/Qwen3-8B-GGUF:Q4_K_M";
      ctxSize = 32768;
    };
    gemma3-12b = {
      hf = "ggml-org/gemma-3-12b-it-GGUF:Q4_K_M";
      ctxSize = 32768;
    };
    "qwen2.5-coder-7b" = {
      hf = "Qwen/Qwen2.5-Coder-7B-Instruct-GGUF:Q4_K_M";
      ctxSize = 32768;
    };
    qwen3-coder-30b = {
      hf = "unsloth/Qwen3-Coder-30B-A3B-Instruct-GGUF:Q4_K_M";
      ctxSize = 65536;
      # 48-layer MoE (128 experts, 8 active): keep 32 layers' routed experts
      # in system RAM and put attention, KV cache and the other 16 expert
      # layers on the GPU. 64k of q8_0 KV is ~3.2 GiB.
      nCpuMoe = 32;
    };
  };

  model = presets.${cfg.model};

  # Vulkan backend for the RX 6700 (RDNA2); avoids ROCm/HIP setup.
  llama-cpp = pkgs.llama-cpp.override { vulkanSupport = true; };

  serverArgs =
    (
      if cfg.modelPath == null then
        [
          "-hf"
          model.hf
        ]
      else
        [
          "-m"
          (toString cfg.modelPath)
        ]
    )
    ++ [
      "--host"
      cfg.host
      "--port"
      (toString cfg.port)
      # Keep non-expert tensors on the GPU; MoE presets use --n-cpu-moe below.
      "-ngl"
      "99"
      "--ctx-size"
      (toString model.ctxSize)
      # Quantise KV cache to fit larger contexts in 12 GiB VRAM.
      "--cache-type-k"
      "q8_0"
      "--cache-type-v"
      "q8_0"
      # Apply the model's chat template for the OpenAI API.
      "--jinja"
      # Qwen3 thinks by default, which slows every turn; keep answers direct.
      "--chat-template-kwargs"
      ''{"enable_thinking":false}''
    ]
    ++ optionals ((model.nCpuMoe or null) != null) [
      "--n-cpu-moe"
      (toString model.nCpuMoe)
    ]
    ++ cfg.extraArgs;
in
{
  options.modules.llm = {
    enable = mkEnableOption "Enable local LLM inference server (llama.cpp)";

    model = mkOption {
      type = types.enum (attrNames presets);
      default = "qwen3-8b";
      description = "Preset GGUF model to serve.";
    };

    port = mkOption {
      type = types.port;
      default = 8080;
      description = "HTTP port for the OpenAI-compatible API.";
    };

    host = mkOption {
      type = types.str;
      default = "127.0.0.1";
      description = "Listen address; loopback by default, firewall is not opened.";
    };

    extraArgs = mkOption {
      type = types.listOf types.str;
      default = [ ];
      description = "Extra arguments appended to llama-server ExecStart.";
    };

    modelPath = mkOption {
      type = types.nullOr (types.either types.path types.str);
      default = null;
      description = "Local .gguf path; when set, skips the Hugging Face download.";
    };
  };

  config = mkIf cfg.enable {
    environment.systemPackages = with pkgs; [
      vulkan-tools
    ];

    systemd.services.llama-server = {
      description = "llama.cpp local LLM server";
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      wantedBy = [ "multi-user.target" ];

      serviceConfig = {
        DynamicUser = true;
        StateDirectory = "llama";
        CacheDirectory = "llama";
        SupplementaryGroups = [
          "render"
          "video"
        ];
        # Model downloads, Mesa shader cache and the KV cache live in /var/cache/llama.
        Environment = [
          "LLAMA_CACHE=/var/cache/llama"
          "XDG_CACHE_HOME=/var/cache/llama"
          "HOME=/var/cache/llama"
        ];
        Restart = "on-failure";
        RestartSec = 10;
        # First run downloads several GB from Hugging Face.
        TimeoutStartSec = "30min";

        ExecStart = escapeShellArgs ([ "${llama-cpp}/bin/llama-server" ] ++ serverArgs);
      };
    };
  };
}
