# OpenCode Dotfiles Migration Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Move the whole OpenCode config tree (plus Yazi settings) into the `dotfiles` chezmoi submodule as real files; Nix keeps only package, sandbox, guard, and PWF pin.

**Architecture:** Extract current generated JSON/policy content verbatim into `dotfiles/dot_config/opencode/`, delete `home/lib/opencode-policy.nix` and `xdg.configFile` block, keep `home/lib/opencode-sandbox.nix` logic with a reworded guard message. Chezmoi becomes the writer; HM stops owning those paths (migration order: HM switch first to drop symlinks, then `chezmoi apply`).

**Tech Stack:** Nix / Home Manager, chezmoi (submodule at `dotfiles/`), fish justfile, OpenCode JSON policy

**Spec:** Conversation 2026-12-03 (whole-tree-via-chezmoi + Yazi config + OpenCode docs cleanup; sandbox-ports included as comment-only default; docs go to `docs/` in nixos-systems, not dotfiles).

## Global Constraints

- `dotfiles/` is a git submodule (remote `github:archieAtkinson/dotfiles`) — config changes there need a dotfiles commit first, then a gitlink bump in nixos-systems.
- Migration order on first switch: `just hm-switch` BEFORE `chezmoi apply`, otherwise HM and chezmoi fight over the same symlinks.
- The sandbox ro-bind only re-binds `/nix/store/*` symlink targets — real files from chezmoi are required; do not reintroduce HM symlinks for opencode paths.
- PWF skill stays copied by `home.activation.opencodePwfSkill`, not chezmoi-managed.
- Policy JSON must keep valid JSON plus sentinel rules (`provider.use`, `opencode-go`, `webfetch`) or the launch guard refuses to start.
- Keep `default_agent`, `agents`, `compaction`, `plugins`, fetch allowlist values verbatim from current generated output — no model or permission changes in this migration.

## Review Focus

- Stale HM symlink left behind shadowing a chezmoi real file — expect zero symlinks under `~/.config/opencode` except none (PWF dir is real copied files).
- `opencode.json` drifted from `opencode-sandbox.nix` allowlist during pretty-print — expect domain lists identical to current store JSON.
- Fresh-machine bootstrap without `chezmoi apply` — expect guard fails closed with message pointing at `chezmoi apply`.
- `yazi.toml` written by both HM (`programs.yazi.settings`) and chezmoi — expect HM settings removed so only one writer remains.
- Submodule pointer not bumped — expect `git status` shows `dotfiles` gitlink change staged/committed alongside Nix changes.

---

### Task 1: Extract OpenCode tree + Yazi config into dotfiles submodule

**Files:**
- Create: `dotfiles/dot_config/opencode/opencode.json` (pretty-printed from `/nix/store/p4h3hg1lh3mvc0ldc4w8qpji0c9r673y-hm_opencodeopencode.json` via `jq .`)
- Create: `dotfiles/dot_config/opencode/AGENTS.md` (copy of `home/modules/opencode-AGENTS.md`)
- Create: `dotfiles/dot_config/opencode/commands/{check,handoff,investigate,nixos,review}.md` (copies of `home/modules/opencode-commands/*.md`)
- Create: `dotfiles/dot_config/opencode/skills/{bug-investigation,code-review,embedded-debug,nixos-change}/SKILL.md` (copies of `home/modules/opencode-skills/*/SKILL.md`)
- Create: `dotfiles/dot_config/opencode/opencode-quota/settings.jsonc` (JSON body `{"version":6,"providers":{"off":[...]}}` with the 19-entry off list from `home/modules/opencode.nix:34-59`, pretty-printed)
- Create: `dotfiles/dot_config/opencode/sandbox-ports` (comment-only syntax doc, no active ports)
- Create: `dotfiles/dot_config/yazi/yazi.toml` (`[mgr] show_hidden=true sort_by="mtime" sort_reverse=true`)

**Interfaces:**
- Consumes: current store JSON, `home/modules/opencode.nix:34-59`, existing `.md` sources
- Produces: chezmoi-managed real files that Task 2's Nix code stops generating

- [ ] **Step 1: Copy AGENTS.md, commands, skills verbatim into dotfiles paths**
- [ ] **Step 2: Generate pretty `opencode.json` with `jq .` from the store JSON; verify `diff <(jq -S . store) <(jq -S . new)` is empty**
- [ ] **Step 3: Write `settings.jsonc` and `sandbox-ports` and `yazi.toml` with exact values above**
- [ ] **Step 4: Verify no symlinks needed: `file` shows regular files; `jq -e . opencode.json` passes**
- [ ] **Step 5: Commit inside `dotfiles/` submodule (`git -C dotfiles add ... && git -C dotfiles commit -m "feat: manage opencode and yazi config"`); record new rev**

### Task 2: Strip Nix ownership of the moved config

**Files:**
- Modify: `home/modules/opencode.nix` (delete `policy`, `quotaSettings` lets; delete whole `xdg.configFile` block; update header comment to chezmoi-owned; keep package override, sandbox import, `configDir`/`policyFile`/`keyFile` lets used by guard, activation blocks)
- Delete: `home/lib/opencode-policy.nix`
- Delete: `home/modules/opencode-AGENTS.md`, `home/modules/opencode-commands/`, `home/modules/opencode-skills/`
- Modify: `home/lib/opencode-sandbox.nix` (guard message `run home-manager switch` → `run chezmoi apply`)
- Modify: `home/modules/yazi.nix` (drop `settings = {...}`, keep `enable` + `shellWrapperName`)
- Modify: `home/modules/opencode.md` → move to `docs/opencode-sandbox.md`, update ownership section
- Move: `opencode-flow-improvements.md` → `docs/opencode-flow-improvements.md`
- Modify: `justfile` (add `dotfiles-apply`, append to `default` after `hm-switch`)

**Interfaces:**
- Consumes: Task 1's dotfiles files (Nix must not reference deleted paths)
- Produces: Nix that builds without the deleted lets/files; `docs/` layout

- [ ] **Step 1: Edit `opencode.nix`, delete `opencode-policy.nix` + content sources, reword sandbox guard, strip yazi settings**
- [ ] **Step 2: `git mv` the two docs into `docs/` and update `docs/opencode-sandbox.md` ownership section**
- [ ] **Step 3: Edit `justfile` with `dotfiles-apply` target**
- [ ] **Step 4: Run `nixfmt` on edited `.nix` files**
- [ ] **Step 5: Run `nix build ./home#homeConfigurations.framework.activationPackage --no-link`; expect success with no references to deleted files**
- [ ] **Step 6: `git add -A` (including `dotfiles` gitlink) and commit in nixos-systems**

### Task 3: Verify migration order and sandbox readability

**Files:**
- Test: live host `~/.config/opencode`, fresh `opencode` sandbox session

**Interfaces:**
- Consumes: Tasks 1–2 committed state

- [ ] **Step 1: `just hm-switch` (drops HM symlinks), then `just dotfiles-apply` (writes real files)**
- [ ] **Step 2: `find ~/.config/opencode -type l` returns nothing; `jq -e . ~/.config/opencode/opencode.json` passes; all 5 commands + 4 skills + AGENTS.md + settings.jsonc readable**
- [ ] **Step 3: Launch fresh sandbox, `cat ~/.config/opencode/AGENTS.md` succeeds (proves ro-bind fix)**
- [ ] **Step 4: `yazi` picks up moved `yazi.toml`; `git -C dotfiles status --short` clean; `git status` shows only the intended commits**
