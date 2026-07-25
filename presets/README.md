# Presets — pick your plan, install, set your model

Each preset is a **ready-to-use global `CLAUDE.md`** with the model roles already filled in — no
`<PLACEHOLDER>` editing required.

> **Installing a preset does not change which model you're in.** A `CLAUDE.md` sets *policy*, not
> your seat — nothing in Markdown can select a model. After installing, run `/model`, pick the seat
> your preset names, and run `/status` to confirm it took. Skip that and the file will confidently
> assume a model you aren't using.

## Current presets

| Preset | Pick this if… | Seat (you sit in) | Builder | Reader | Top tier |
|--------|---------------|-------------------|---------|--------|----------|
| ⭐ [`opus-5`](./opus-5) | **Start here.** Opus 5 is your best model | **Opus 5** | Sonnet 5 | Haiku 4.5 | Opus 5 (same seat) |
| [`fable-5`](./fable-5) | You have **Fable 5** access and want a tier above the seat | Opus 5 | Sonnet 5 | Haiku 4.5 | **Fable 5** (asks first) |
| [`sonnet-5`](./sonnet-5) | You sit in **Sonnet 5** (e.g. Pro) | Sonnet 5 | Sonnet 5 | Haiku 4.5 | Opus 5 (asks first, if available) |

**Previous-generation compatibility:** [`opus-4-8`](./opus-4-8) — kept so existing install commands
keep working. Opus 4.8 is still an *active* model at the same price as Opus 5, so this preset isn't
broken, just superseded. New installs should use `opus-5`.

### opus-5 or fable-5?

Opus 5 matches or beats Fable 5 on most published benchmarks at half the API price, and is the
default Opus in Claude Code 2.1.219+. Start with `opus-5`.

Choose `fable-5` if you already pay for Fable and want a dedicated escalation tier for the hardest
~20% — large migrations, long-horizon autonomous runs, and the benchmarks where Fable still leads
(DeepSWE-shaped and legal-agent-shaped work).

## Install

Requires **Claude Code 2.1.219+** for the Opus 5 presets (`claude --version`).

```bash
# opus-5 — recommended default:
curl -fsSL https://raw.githubusercontent.com/ecomvessel/claude-code-model-switch/main/quick-install.sh | bash -s -- --preset opus-5

# fable-5 — you have Fable 5 access:
curl -fsSL https://raw.githubusercontent.com/ecomvessel/claude-code-model-switch/main/quick-install.sh | bash -s -- --preset fable-5

# sonnet-5 — you sit in Sonnet 5:
curl -fsSL https://raw.githubusercontent.com/ecomvessel/claude-code-model-switch/main/quick-install.sh | bash -s -- --preset sonnet-5

# opus-4-8 — previous-generation compatibility:
curl -fsSL https://raw.githubusercontent.com/ecomvessel/claude-code-model-switch/main/quick-install.sh | bash -s -- --preset opus-4-8
```

Then: **`/model` → pick your seat → `/status` to confirm.**

Or from a clone: `./install.sh --preset <name>` (add `--repo` to also drop a per-repo template).

## Already installed an older version?

See [Upgrading](../README.md#upgrading-from-an-earlier-version). Short version:

```bash
./install.sh --preset opus-5 --update
```

It backs up your current file, shows you the diff, and asks before writing. It never merges your
custom edits automatically — if you've hand-edited your `CLAUDE.md`, you'll get the full diff and
decide yourself.

## What every preset shares

Cheap model reads, mid model builds, your seat plans and reviews, and production actions always ask
first. The names change per preset; the routing doesn't.

Token *economics* do differ slightly across presets — Opus 5 has thinking on by default, so a seat
on Opus 5 spends differently from one on Sonnet 5. Same routing, not identical bills. (The "half the
price" comparisons above are API $/token; on a Claude subscription the practical constraint is your
plan's usage limits, which is a different axis.)

Two things every preset leaves to you:
1. **Production repos** — optional but recommended: list yours under "Graduated repos" in the
   installed file, so they get the strict branch → PR → `go` flow. Unlisted repos default to Fast Lane.
2. **Enforcement** — add GitHub branch protection + CI on production repos ([SETUP.md](../SETUP.md)
   Step 5). The preset is the habit; branch protection is the wall.

**When models change** (new release, plan change): switch presets or edit the single version line in
the installed file's **Model Fallback** section — see [MODEL_TIERS.md](../MODEL_TIERS.md). Roles are
permanent; names are one line.

Prefer to hand-tune everything? Use the blank [`templates/`](../templates) instead — presets and
templates are the same rules, presets just arrive pre-filled.
