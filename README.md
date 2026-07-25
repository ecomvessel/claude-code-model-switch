# Claude Code Model Switch — one seat, auto-delegating agents, safe shipping

A drop-in **operating layer for [Claude Code](https://claude.com/claude-code)**: you sit in one
model, it **delegates cheap work down automatically**, **asks before using the expensive model or
shipping to production**, and runs every change through a safe **branch → PR → merge** flow with a
plain-English safety check.

> **This is not a plugin.** It's a portable **instruction pack** (Markdown rule files the agent
> reads and follows) **plus recommended GitHub enforcement.** The rules make the agent fast and
> disciplined; the enforcement — **branch protection + CI** on your production repos — makes the
> discipline unskippable. An LLM following prose can still misfire, so run both layers: the policy is
> the habit, branch protection is the wall.

## Upgrading from an earlier version

Already installed this pack before **v2.0.0**? Your `~/.claude/CLAUDE.md` still names Opus 4.8 and
still carries verification rules tuned for it — updating this repo does **not** update your file.

```bash
git clone https://github.com/ecomvessel/claude-code-model-switch
cd claude-code-model-switch
./install.sh --preset opus-5 --update
```

It backs up your current file, prints the full diff, and asks before writing. Custom edits are never
merged automatically — if you've hand-tuned your file, you'll see the whole diff and decide yourself.
Then run `/model`, pick Opus 5, and confirm with `/status`.

What changed and why: [`CHANGELOG.md`](./CHANGELOG.md).

## Quickstart

**Pick your preset** — model roles pre-filled for your plan, no `<PLACEHOLDER>` editing. Requires
**Claude Code 2.1.219+** (`claude --version`) for the Opus 5 presets.

⭐ **Start here** — Opus 5 is your seat, Haiku 4.5 reads, Sonnet 5 builds:
```bash
curl -fsSL https://raw.githubusercontent.com/ecomvessel/claude-code-model-switch/main/quick-install.sh | bash -s -- --preset opus-5
```

You have **Fable 5** access (e.g. Max) and want a tier above the seat for the hardest ~20%:
```bash
curl -fsSL https://raw.githubusercontent.com/ecomvessel/claude-code-model-switch/main/quick-install.sh | bash -s -- --preset fable-5
```

You sit in **Sonnet 5** (e.g. Pro), Opus 5 for the hard stuff:
```bash
curl -fsSL https://raw.githubusercontent.com/ecomvessel/claude-code-model-switch/main/quick-install.sh | bash -s -- --preset sonnet-5
```

> ### ⚠️ Installing does not set your model
> A `CLAUDE.md` is policy, not configuration — no Markdown file can select your seat. **Finish the
> install:** run `/model`, pick the model your preset names, then `/status` to confirm. Skip this and
> the rules will assume a model you aren't actually using.

Previous-generation `opus-4-8` is still installable — see [`presets/`](./presets/README.md), which
also covers `opus-5` vs `fable-5` and when to switch.

**Or install the blank template** and fill in your own model names:
```bash
curl -fsSL https://raw.githubusercontent.com/ecomvessel/claude-code-model-switch/main/quick-install.sh | bash
```
Then open the installed file and replace the `<PLACEHOLDER>`s (your model tiers + production repos).

Review first, then run (works with `--preset` too):
```bash
curl -fsSL https://raw.githubusercontent.com/ecomvessel/claude-code-model-switch/main/quick-install.sh -o quick-install.sh
less quick-install.sh
bash quick-install.sh
```

Or clone it first:
```bash
git clone https://github.com/ecomvessel/claude-code-model-switch   # or your fork
cd claude-code-model-switch
./install.sh            # safe: never overwrites an existing ~/.claude/CLAUDE.md
```
To also drop a per-repo `CLAUDE.md` template into the current directory:
```bash
curl -fsSL https://raw.githubusercontent.com/ecomvessel/claude-code-model-switch/main/quick-install.sh | bash -s -- --repo
```
To pin a fork, branch, or release tag:
```bash
CCF_REPO=ecomvessel/claude-code-model-switch CCF_REF=main bash quick-install.sh
```
- **New to this?** See filled-in [`examples/`](./examples) before writing your own.
- **Setting model roles?** See [`MODEL_TIERS.md`](./MODEL_TIERS.md).
- **Full walkthrough + the enforcement step?** See [`SETUP.md`](./SETUP.md).

---

## The flow

### 1. Rules load as files, not memory
```
~/.claude/CLAUDE.md      → global rules, every session, every repo
<repo>/CLAUDE.md         → this repo's workflow + its model lane
```
Rules live in version-controllable files, so every session already knows the flow, the gates, and
which model to use where. The "intelligence" is portable text — not magic, not memory.

### 2. Work routes to the right model automatically
```
        ┌─ DELEGATE DOWN  → builder model writes code, cheap model reads   [silent, automatic]
SEAT ───┼─ STAY ON SEAT   → planning, judgment, review, high-stakes work   [default]
        └─ ESCALATE UP    → top-tier model, if your preset has one above   [ALWAYS asks first]
                              the seat                                      
```
**Down is silent. Up asks. Production always asks.**

On `opus-5` the seat *is* the top tier, so there's nothing to escalate to — high-stakes reasoning
stays on the seat and needs no approval, leaving exactly one interruption: **"ship this to
production?"** On `fable-5` and `sonnet-5` there's a model above the seat, so you get two.

### 3. When it escalates (presets with a tier above the seat)
```
  fable-5   → Fable 5 for very large / long-horizon runs, and the
              task shapes where Fable still leads Opus 5
  sonnet-5  → Opus 5 for architecture, hard debugging, security review,
              migrations / credentials / customer messaging
```
Never for routine coding. ~20% of work, tops.

### 4. Verification scaled to risk
A build isn't done because it compiled. It runs the repo's real build/lint/test commands, and when
the change touches a **database, an API route/cron/webhook, or the UI**, those get exercised for
real — query run, endpoint hit, UI checked against the source of truth. Then it reports what it
actually ran, including failures.

An **independent reviewer** with fresh context — a subagent that didn't write the code — runs
adversarially on changes that earn it: production repos, auth/payments/credentials/migrations,
anything hard to reverse. Not on every diff. Opus 5 already self-verifies as it works, so a
reflexive second pass on a typo fix buys repeated work, not safety.

### 5. Safety rails on every change
```
PROPER-FLOW (production repos):  branch → PR → merge → auto-deploy → verify
FAST LANE  (marketing/staging):  smaller, quicker, lower stakes
```
**Merge-Safety Agent** — no git-speak reaches you:
```
A subagent runs the merge checks → 🟢 safe / 🟡 needs you / 🔴 stop
   🟢 production: plain-English summary READ FROM THE ACTUAL DIFF + changed-file list
                  → you reply "go" (the agent can never merge on its own)
   🟢 low-stakes: auto-merge + report after — ONLY if CI or a local build/test
                  actually ran and passed; no automated check = no auto-merge
```
You answer one question: **"ship it or not?"** — with the evidence attached.

---

## Honest limits (read before you rely on it)
- These files are **conventions the model follows reliably — not hard enforcement.** The real
  backstop is **GitHub branch protection + CI** ([SETUP.md](./SETUP.md) Step 5). Add it on production repos.
- **This repo demonstrates the pattern, it doesn't do it for you.** The `validate` workflow here just
  checks these docs; *your* production repos need their own branch protection + CI running *your*
  tests. Copy the habit, not this repo's checks.
- Auto-merge exists only on low-stakes repos AND only behind a passed automated check (CI or local
  build/test). No check = no auto-merge. Production always needs an explicit human `go`, given
  against a diff-derived summary and file list — not the model's unverified opinion.
- Multi-tier routing only helps if your Claude plan has more than one model. With one model it still
  enforces the safe flow; it just won't switch.

## License
MIT — take it, fork it, make it yours.
