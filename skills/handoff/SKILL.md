---
name: handoff
description: Close a long Claude Code session — produce a structured handoff doc + a paste-ready next-session prompt, with live-verify, memory hygiene, self-lint, and a state-rot guard. Works in any git project; project-specific steps are "use if present, skip if absent".
when_to_use: When the user wants to wrap up / close a long session ("handoff", "close session", "交接一下", "收尾这个 session"). Any git project works.
---

# handoff — Long-session closure protocol

You are about to close a long Claude Code session. The user is context-fatigued and trusts you to leave clean breadcrumbs for the next session. Walk these 7 steps **in order**. **Don't skip Step 0 or Step 7.**

Project-specific hooks (a `CLAUDE.md` "Live Verify" section, an `active-tracks.yaml`, a `docs/handoffs/` convention, the bundled `scripts/`) are **used if present, skipped if absent** — so this works in a bare single-stream repo and scales up to a multi-stream one.

## Step 0: Live-verify (BLOCKING)

Before reading any memory / handoff doc / CLAUDE.md, run and cite output:

1. `git log origin/main --oneline | head -10` (or the repo's default branch)
2. `git status --short`
3. If `CLAUDE.md` has a "Live Verify" / project-status section listing commands (e.g. `docker ps`, a health curl), run them and cite output. No such section → skip.

**Don't trust memory or task-list self-report until Step 0 gives ground truth.** Task lists drift — a step marked "done" may not be; verify with commands.

## Step 1: Extract verbatim user signals

Scroll the conversation. Extract **verbatim** (no paraphrase, with rough timestamps) across 5 categories:

- **Reframe**: user changed direction ("actually…", "no, let's…", "其实", "我们改成…")
- **Push-back**: user objected ("don't", "stop", "I don't like…", "不要", "别")
- **Instinct**: "I think…", "by the way…", "我觉得", "顺便" — especially things you can't derive from git log
- **Mid-session addition**: "we also need…", "one more thing", "再加一个"
- **Communication preference**: "use Chinese", "no jargon/codenames", "tell me when done"

**Do not paraphrase.** Copy original text — paraphrasing loses ~40% of the nuance (tone, urgency, scope qualifiers).

## Step 2: Identify work-stream + draft the handoff doc

### Step 2a: Track identification — ASK if no exact match

If the project runs parallel work-streams, it keeps an `.claude/active-tracks.yaml` (a small per-project file Claude maintains — one entry per long-running line of work, each with `id` / `branch` / `worktree_path` / `files_to_modify` / `forbidden_files` / `latest_handoff` / `last_updated` / `next_action`; plus an `ad_hoc_sessions[]` for short one-off tasks). **It only needs the repo to be on git — no external service.**

1. Read it (if present). List each `tracks[].{id, branch, worktree_path}` and `ad_hoc_sessions[].{id}`.
2. Cross-check the current `git branch --show-current` + `pwd` against each entry:
   - **Exact match** → use that `id`.
   - **No match / multiple matches** → **STOP and `AskUserQuestion`**: is this (a) a new long-term track, (b) a sub-branch of an existing one, (c) a short ad-hoc task, or (d) you'll name it. Then propose the schema entry for the user to confirm.
3. **Never infer the work-stream** from branch name, the most recent handoff doc, or "what changed on this branch" — you might be on a stale or someone else's branch where the diff is unrelated to your task. Track identity is the user's call, not your guess.

Single-stream project (no `active-tracks.yaml`) → skip this; track is just "main" / the obvious task.

### Step 2b: Verify branch ownership

- `git log origin/main..HEAD --oneline` — commits unique to this branch
- `gh pr list --head <current-branch> --state merged` — is this branch already squash-merged?

If the unique commits don't match this turn's task, or the branch is already merged → STOP and ASK before committing more (you may be on a stale branch; usually you want `git checkout main && git checkout -b <new>`).

### Step 2c: Draft the handoff doc

Write to the project's handoff location (e.g. `docs/handoffs/YYYY-MM-DD-<topic>.md`), or pick a sensible path and tell the user.

Required sections, **this exact order**:
1. **🎯 What this session took over from / hands to** (1 paragraph + previous handoff path if any)
2. **🔴 Verbatim user signals this turn** (Step 1 output, with timestamps)
3. **📋 What shipped** (PRs + commit hashes — brief; git log has detail)
4. **⚠ Still pending / deferred** (mark `blockedBy:` where relevant; **separate "intentionally deferred" from "real gap"**)
5. **🚨 Warnings for the next session** (specific gotchas learned this turn)
6. **📌 Live state at close** (Step 0 output verbatim, with timestamp)

## Step 3: Memory / context hygiene (propose, don't auto-execute)

Scan and aggregate a **numbered proposal table** for the user to confirm per item — these have side effects (edit/move/delete files), so **never auto-execute**:

| # | Check | How |
|---|-------|-----|
| 3a | Memory/notes drift | grep your memory/notes for stale "nobody uses / deprecated / not implemented" claims → cross-validate against Step 0 ground truth |
| 3b | Context-file health + **state-pin** | (1) **canonical state lives in `active-tracks.yaml`** — update the current track's `last_updated` + `next_action` (this is mandatory, not a proposal); (2) `CLAUDE.md`/`AGENTS.md` not bloated, no dead links; **fast-changing state must NOT be inlined in CLAUDE.md** — keep it a pointer (see state-rot note below) |
| 3c | Stale handoffs | read recent handoffs; deferred items now done → propose archive |
| 3d | Junk accumulation | short-half-life `next-step-*.md` / duplicated claims across files → propose consolidate |
| 3e | (personal, cross-project only) twin sync | if you keep a `~/.claude/` copy of this skill across projects, check it hasn't drifted — single-project users skip |
| 3f | Output table | aggregate the above → wait for user confirm per item |

⚠ **State-rot is the #1 silent failure.** If you inline rapidly-changing state (HEAD hash, latest-turn, feature list) into auto-loaded `CLAUDE.md`, it silently freezes — nobody updates it and the next session is misled. Keep `CLAUDE.md` a **pointer**; let `active-tracks.yaml` + the latest handoff carry the volatile state. The Step 7 freshness check below enforces this mechanically.

## Step 4: Draft the next-session init prompt

Produce a paste-ready prompt for the next session containing:
- Which work-stream / task + type (continuation / debug / new)
- Path to the handoff doc you just wrote
- Top 3 warnings (from doc § 5)
- **An "internalize & restate" instruction** (see below)

⚠ **The generated prompt MUST include an "internalize & restate" clause**: require the next session, *before acting*, to restate in 3-5 sentences — the goal/north-star of this work-stream, current stage, **what's intentionally deferred vs a real gap**, and this turn's task. Written into its first reply, no approval needed (so the user can catch a misread instantly). This is the single highest-leverage anti-drift step: reading ≠ internalizing.

## Step 5: Self-lint the handoff doc

Grep your own doc and fix:
- ✅ / "shipped" / "done" / "完成" → MUST carry a file:line citation OR commit hash; else downgrade to 🟡 designed/pending
- "verified" / "tested" → MUST cite a command + timestamp; else "claimed, not independently verified"
- All 6 required section headers present (🎯/🔴/📋/⚠/🚨/📌)? Missing any → add it
- **Scope honesty**: don't report a partial completion (one piece / one stage) as a whole-thing "closed loop / fully done" — completion claims must be followed by "current stage + what's intentionally not done"
- **PR-environment check**: if Step 7 couldn't open a PR (no `gh` / sandboxed env), the output MUST say so explicitly — don't report "0 warnings" while silently skipping the PR

## Step 6: Output — strict format

Make paste-zone vs review-zone vs decision-zone visually distinct. Exact order, each preceded by `---` + an emoji header. **Critical**: wrap the next-session prompt (section 2) in a **4-backtick** fence so any inner 3-backtick code blocks don't break the layout.

1. 📄 **Handoff doc path** (markdown link)
2. 📋 **Next-session prompt — paste-ready** (4-backtick fenced)
3. 📊 **Self-lint result** (✅ 0 warnings, or ⚠ list)
4. 🛠 **Hygiene proposal** (Step 3 table — user confirms per item)
5. ❓ **Uncertainty** (anything unsure — list, or "none")

## Step 7: Commit + push the handoff (BLOCKING — fresh-worktree defense)

> 🔒 **Pre-gate (run before committing; paste output as evidence):**
> **State-rot guard** — if the repo has `scripts/handoff-freshness-check.sh`, run `bash scripts/handoff-freshness-check.sh <current-track-id>`. FAIL = you forgot to bump the track's `last_updated` in Step 3b → go back and fix, then commit. No script / single-stream repo → skip (not a blocker). This is the mechanical enforcement of "don't let state rot" — it just reads git + the YAML, no external dependency.

After the user confirms Step 3 items and you've made edits, the handoff doc and any confirmed hygiene edits **must be committed and pushed** — otherwise a fresh-worktree next session (the common case) won't see them and the work is lost.

| Location | Action |
|----------|--------|
| **Git-tracked** (handoff doc, CLAUDE.md, `active-tracks.yaml`, status files) | commit + push a branch + open a PR (or merge per the project's flow); report the PR # to the user |
| **User-level** (`~/.claude/...` personal files) | edit directly, no PR (per-machine, not in repo) |

**Edge cases:**
- 0 confirmed items → skip, say "no hygiene changes to commit"
- Unrelated uncommitted work in the session → commit the handoff **separately**, don't mix
- Multi-worktree env where `gh pr merge` hits a worktree conflict → merge via the API instead (`gh api -X PUT repos/<owner>/<repo>/pulls/<N>/merge -f merge_method=squash`)
- **Environment can't open a PR** (sandboxed, no `gh`, no write token) → commit + push anyway, then **explicitly output**: "⚠ Can't open a PR here — handoff is pushed to branch `<X>` but **not on main, the next session won't see it**; please open a PR from that branch and merge it." List it under § Uncertainty. **Unable is fine; silent is not.**

⚠ **Never leave the handoff edits uncommitted** — a fresh next session can't see uncommitted work, so it's effectively lost.

---

## Why these guardrails exist (battle-tested anti-patterns)

Each step traces to a real failure. The high-value ones:

1. **Skipping live-verify** because "I remember the state" → memory/task-lists drift; verify with commands first (Step 0).
2. **Inferring the work-stream from the branch/recent-handoff** → you can be on a stale branch; ASK instead (Step 2a). (A real incident: a session copied the track name from the latest handoff doc, shipped a wrong handoff + duplicate PR.)
3. **Committing on a stale/already-merged branch** → verify ownership (Step 2b).
4. **Merging without `--delete-branch`** → stale branches pile up and a later session checks out the wrong one. Always delete the branch on merge.
5. **Trusting the SessionStart resume-hook summary** as ground truth → it can be a *history* snapshot, not the current session; cross-check with `pwd` + `git branch --show-current` + `git rev-parse HEAD`.
6. **State-rot**: inlining volatile state in auto-loaded CLAUDE.md then never updating it (the classic: it silently froze for ~145 commits before anyone noticed). Keep CLAUDE.md a pointer; let `active-tracks.yaml` carry state; the freshness check enforces it (Step 3b + Step 7).
7. **Leaving hygiene edits uncommitted** → fresh-worktree next session can't see them (Step 7).
8. **Reading ≠ internalizing**: a next session that skims the design as "background" and tunnels on the next action loses the whole-stream intent. Force a restate (Step 4).
9. **Scope-inflated reporting**: reporting a partial win as a finished whole misleads the user (Step 5).
10. **Silent degradation when the environment can't do a step** (e.g. a sandbox can't open PRs, a syncer can't reach GitHub): do what you can, but **say what you couldn't** — never report success while silently skipping. Unable is fine; silent is not.
