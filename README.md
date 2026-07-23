# /handoff — Claude Code session-closure skill

> **⚠️ 本仓已归档 — 内容已迁移到 [Quriov/Quriov-Skills](https://github.com/Quriov/Quriov-Skills)**
>
> This repo is archived. The skill now lives in **[Quriov/Quriov-Skills](https://github.com/Quriov/Quriov-Skills)**.

本 skill 现与其它团队 skill 合并为**单一来源**统一维护,本仓不再更新(本仓最后停在 rev `2026-07-10`,新家已到 `2026-07-23`,含任务板探测门禁的重要修复)。

**新的安装方式** — 跨 Claude Code / Codex / Cursor 等,不依赖任何插件:

```bash
npx skills add Quriov/Quriov-Skills -g -a '*' -s handoff
```

更新用 `npx skills update -g`。

> 迁移原因:同一个 skill 散在多个独立仓 → 改进传不到使用者。合并成单一来源后,`npx skills update` 自动传播。

---

A battle-tested skill that closes a long Claude Code session cleanly: it produces a structured **handoff doc** + a **paste-ready next-session prompt**, with live-verify, memory hygiene, a self-lint pass, and a mechanical **state-rot guard**. Works in **any git project** — every project-specific step degrades gracefully ("use if present, skip if absent"), so it's useful in a bare single-stream repo and scales up to a multi-stream one.

It's a portable, project-agnostic distillation of a closure protocol refined over many real sessions — each guardrail (see the bottom of `SKILL.md`) traces to a real failure.

## What's in here

| File | What it is | Required? |
|------|------------|-----------|
| `SKILL.md` | The skill itself — the 7-step protocol | **Yes** |
| `references/handoff-protocol.md` | Full rationale + 15-pattern anti-pattern catalog (the Step links point here) | Bundled with the skill |
| `templates/new-session-prompt.md` | Built-in default for the next-session prompt — the skill's last-resort fallback so "no template found" can't happen | Bundled with the skill |
| `command-handoff.md` | Thin wrapper so `/handoff` works as a slash command | Optional (skill triggers on "handoff" without it) |
| `handoff-freshness-check.sh` | State-rot guard for Step 7 (only used by multi-stream projects with an `active-tracks.yaml`) | Optional |
| `active-tracks.example.yaml` | Example of the optional per-project work-stream registry | Optional (multi-stream projects only) |

**Minimum to get going: just `SKILL.md`.** The rest are opt-in mechanisms that activate when the matching project file exists.

## Install (no plugin required)

Claude Code auto-discovers skills under your user-level `~/.claude/`. Copy what you want:

```bash
# clone (or download the zip from the green "Code" button and unzip)
git clone https://github.com/Qin-C/claude-handoff-skill.git
cd claude-handoff-skill

# minimum — the skill + its bundled references/ and templates/ (works across all your projects)
mkdir -p ~/.claude/skills/handoff
cp -r skills/handoff/. ~/.claude/skills/handoff/

# optional — enable the /handoff slash command
mkdir -p ~/.claude/commands
cp commands/handoff.md ~/.claude/commands/handoff.md
```

Windows (Git Bash / Claude Desktop's Claude Code): same commands, `$HOME` works.

### Optional: multi-stream projects

If you run several parallel lines of work in one repo and want the skill to track them + guard against state-rot, add **per-project** (committed to that repo, not `~/.claude`):

```bash
# from the cloned claude-handoff-skill/, into <your-repo>/
mkdir -p <your-repo>/.claude <your-repo>/scripts
cp examples/active-tracks.example.yaml <your-repo>/.claude/active-tracks.yaml   # then edit to your streams
cp scripts/handoff-freshness-check.sh  <your-repo>/scripts/handoff-freshness-check.sh
```

Single-stream projects can ignore both — the skill detects their absence and skips that logic.

## Verify

After copying, tell Claude "close this session / handoff" (or `/handoff`). It should walk Step 0 (live-verify) → Step 7 (commit + push). If `/handoff` isn't recognized, restart the Claude Code session so it re-discovers commands.

## Update

Re-download and re-copy the files. No package manager, no plugin.

## License

Public, free to use and adapt.
