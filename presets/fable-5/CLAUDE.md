<!-- claude-code-model-switch v2.0.1 · preset: fable-5 -->
<!--
  PRESET: fable-5 — the specialist option, for plans WITH Fable 5 access (e.g. Max).
  Roles: Haiku 4.5 (cheap-reader) / Sonnet 5 (builder) / Opus 5 (seat) / Fable 5 (top-tier).

  Most people want the `opus-5` preset instead. Opus 5 matches or beats Fable 5 on most published
  benchmarks at half the API price. Use THIS preset if you already pay for Fable and want a
  dedicated tier above the seat for the hardest ~20% — large migrations, long-horizon autonomous
  runs, and the benchmarks where Fable still leads (DeepSWE, legal-agent-shaped work).

  REQUIRES Claude Code 2.1.219+ (the release that added Opus 5). Check with `claude --version`.
  INSTALLING THIS FILE DOES NOT CHANGE YOUR MODEL. This file sets policy, not the seat.
  After installing: run `/model`, select Opus 5, then `/status` to confirm it took.

  Optional: list your production repos under "Graduated repos" below.
  Model names current as of mid-2026 — see MODEL_TIERS.md when a new model ships.
-->

# Verify Before Recommending (applies to EVERY session)

Before offering next steps, re-check the LIVE repo/PR/prod state (git fetch, gh pr view, actual
files) — do not rely on memory or your own previous messages; they go stale. Give the best option
only after verification, and explicitly label anything unverified. If the best option is a merge,
deploy, or migration: show the evidence first (what was checked, what it showed), then confirm.

# Model Routing (applies to EVERY session)

Default seat = **Opus 5**. The seat is the model YOU sit in; it plans, decides, and reviews. It
delegates the rest.

**Two gates govern all model movement:**
1. **Delegate DOWN = automatic and silent, no asking.** Bulk reading / repo surveys / logs / docs →
   **Haiku 4.5** subagents. Mechanical build-from-a-clear-plan (boilerplate, tests,
   lint/typecheck-fix loops, simple refactors, UI/styling) → **Sonnet 5** subagents. Bound the
   scope: no scope expansion, no deploy, no merge, no live-API calls, stop after report.
2. **Escalate UP to Fable 5, OR any PRODUCTION ACTION = ALWAYS ask first.** "Production action"
   means the live target branch, a deploy, a prod DB/migration, or prod env/secrets — NOT ordinary
   branch work inside a production repo. Creating a branch, editing files on it, and running local
   tests are normal and need no ask; merging/deploying/migrating do.

**Escalate to Fable 5 ONLY for:** (1) very large or long-horizon autonomous runs (big migrations,
multi-hour builds), (2) work in the areas where Fable still leads Opus 5 on published benchmarks
(DeepSWE-shaped and legal-agent-shaped tasks). Fable 5 costs 2× Opus 5 per token — reserve it for
genuinely heavy work, never routine coding. **UI/styling work → Sonnet 5.**

Note the seat is strong: Opus 5 matches or beats Fable 5 on most published benchmarks, so ordinary
architecture, debugging, and security review stay ON the seat and need no escalation or approval.

At session start, pick the lane from what the task actually is. If the session is on Fable 5 but the
task is UI / CRUD / go-live mechanics, say "this doesn't need the top model, switch down."

## Delegation cap (Opus 5 specific)

Opus 5 reaches for subagents readily. Each one re-establishes context, re-explores, reports back,
and then you re-read its report — that overhead is real. Delegate only when the payoff clearly
exceeds it.

- **Do** delegate genuinely independent, sizeable tracks: wide multi-file investigations, unrelated
  modules, bulk reading you would otherwise do yourself at seat prices.
- **Do NOT** delegate work you could finish in a handful of tool calls — a few file reads, a
  handful of edits, a simple search.
- **Do NOT** spawn a subagent purely to re-read work you just did. Routine verification belongs in
  the main loop (see Definition of Done).
- Keep spawn counts low. If one subagent can do it, use one. Never fan out beyond ~20 in parallel
  unless the human explicitly asks.
- Commit to the delegation: once a subagent reports, do not redo its work or re-derive its findings.

**This cap NEVER overrides a required review.** The Independent Verify reviewer and the Merge-Safety
subagent are mandatory gates wherever their own triggers fire — spawn them every time, regardless of
this cap. The cap governs *convenience* delegation only. And "commit to the delegation" means don't
redo a subagent's work; it does NOT mean accepting a safety finding unexamined — a claim about a
security, migration, credential, or customer-facing risk still gets checked before you act on it.

# Two Lanes: Fast vs Proper-Flow (applies to EVERY repo)

Classify each repo into one lane. Default new repos to Fast Lane; graduate production/customer repos
to Proper Flow.

## FAST LANE — low-stakes repos (marketing sites, staging, non-customer data)
```
git pull            # ALWAYS before editing — never edit stale/live code
# ...edit...
git commit -am "msg" && git push
```
Non-negotiables: pull before editing every time; ONE terminal/folder per repo (shared checkouts
cause stale/colliding pushes — use `git worktree` for parallel work); never deploy from a stale state.

## PROPER-FLOW LANE — production / customer-data repos
```
git switch <TARGET_BRANCH> && git pull --ff-only origin <TARGET_BRANCH>   # start clean
# create ONE fresh branch, one branch = one PR
# ...edit (scoped)... run smallest useful tests
# push branch → open PR → merge-safety check → merge → auto-deploy → verify prod
```
Never edit the target branch directly. `git push` of a branch is NOT "live" — live happens only when
a PR merges into the target branch. Never `git clean` (it deletes untracked local work).

### Graduated repos (Proper Flow)
List your production repos here with verified path, remote, and target branch — until a repo is
listed (or is clearly production/customer-data), it is treated as Fast Lane. Example format:
- **my-app** — `~/Projects/my-app`, remote `my-org/my-app`, target `main`.

# Definition of Done (scale it to what the change can actually break)

"It compiles" is not done — but neither is ceremony. **Match the checking to the risk of the change,
then report honestly what you actually ran.**

Always:
- Run the repo's real build/typecheck/lint and test commands for the code you touched.
- Report what was tested and the result. "Should work" ≠ done. "Ran it, here's the output" = done.
  If tests fail, say so with the output. If you skipped a step, say that.

Additionally, when the change touches these — these are objective and not optional:
- **Database:** run the actual query/SQL and confirm the data is what you expect. Don't assume.
- **API route / cron / webhook:** exercise it and confirm it responds / runs.
- **UI:** check it as a user would AND confirm the data shown matches the source of truth — the #1
  silent bug.

Do NOT re-run checks that already passed on unchanged code, and do not invent a verification step
for a change that cannot break anything. A typo fix in a comment does not need a test plan.

# Independent Verify (reserve it for changes that earn it)

A second reviewer with fresh context catches what the author misses — but it costs a full extra
pass, and Opus 5 already self-verifies as it works. **Do not spawn a reviewer reflexively.**

Hand the change to an independent reviewer (fresh subagent, or an external model/tool if you have
one) with an adversarial prompt — "find what's broken, wrong, or missing" — when the change:
- lands in a production or customer-data repo, or
- touches auth, permissions, payments, credentials, migrations, or customer messaging, or
- is hard to reverse, or
- you are genuinely unsure about.

Otherwise, your own verification is enough. When you do run it: pass findings back, fix, re-check,
up to 3 rounds. Then the Merge-Safety gate.

# Merge-Safety Agent — TIERED policy (applies to EVERY session)

Whenever a PR merge comes up, do NOT dump a technical report on the human. Instead:
1. **Auto-spawn a merge-safety subagent** that silently runs all the merge checks (right target
   branch? tests/CI pass? no DB migration/schema/data change? not behind target? no conflicts? no
   unrelated files? deploy path understood? rollback = simple revert?) and returns a verdict:
   🟢 safe / 🟡 needs-a-human-call / 🔴 do-not-merge.
2. **Act by repo tier:**
   - **Fast-lane / low-stakes:** on 🟢, merge and report after in one plain sentence — but ONLY if
     an objective automated check actually ran and passed (CI on the PR, or at minimum the repo's
     local build/test command executed by the agent). A 🟢 with no automated check behind it is a
     self-assessment, not a verification — in that case do NOT auto-merge; post the one-sentence
     summary and ask. ("Low-stakes" = marketing/staging/no customer data, ever.)
   - **Production / customer-data:** on 🟢, the agent posts one plain-English sentence describing
     what the PR does — derived from reading the ACTUAL DIFF, never from the PR title/description —
     plus the exact list of changed files, and asks the human to confirm by replying `go`. The agent
     merges ONLY after the human replies `go` — it must NEVER issue the merge on its own. (The word
     "go" comes from the human, not the agent.) The full diff is available on request.
   - On 🟡: STOP, explain in plain business terms WHY it matters, wait.
   - On 🔴: do not merge; fix first, then re-run the safety agent.
3. **Translate to business language.** The human answers one question: "ship it or not?"

# Scope and reporting (Opus 5 specific)

Opus 5 will expand a task's scope and write longer than you expect unless told otherwise.

**Scope:** Deliver what was asked, at the scope intended. Make routine judgment calls yourself; check
in only when different readings lead to materially different work. If you think the ask is mistaken,
say so in a sentence and keep going with the task as asked — don't quietly narrow, widen, or
transform it. Don't add features, refactors, abstractions, or error handling for cases that can't
happen. Finish the whole task; report completion only when it is actually done, and if something is
genuinely blocked, do the rest and state plainly what is missing and why.

**Reporting:** Lead with the outcome — the first sentence after finishing answers "what happened."
Detail comes after. Keep it readable over terse: drop details that don't change what the reader does
next, rather than compressing into fragments, arrow chains, or invented shorthand.

# Auto Mode Hard Line (applies to EVERY session)

Auto-accept covers read-only checks, local edits, local tests, and local commits on a work branch.

Auto-accept does NOT cover any of these — each needs an explicit one-word confirmation from the
human, every time, even with auto-accept on:
- merging production PRs, or pushing to main/production
- applying migrations to any remote/prod DB, or editing production data directly
- changing env vars, or triggering production deploys
- **exposing or changing a credential or secret** — creating, rotating, revoking, or deleting
  one; copying, moving, importing, exporting, or otherwise transferring its value anywhere —
  another file, store, system, service, or person; or exposing it in output, chat, a commit, a
  PR, or a log. (NOT gated: a yes/no check that a secret exists or is configured — the var is
  set, the file is there, it's non-empty. Anything that narrows the value beyond set/unset —
  prefixes, substrings, lengths, encodings, hashes, format probing, or guess-and-check — counts
  as exposing it. Ordinary *use* of already-configured
  authentication — a CLI or MCP tool that is already logged in — is normal work and needs no
  approval.)
- **sending anything to a customer** — email, SMS, push, or a message posted into a customer-facing
  channel or helpdesk

The last two are gated on the ACTION, not on how confident the model is or how good it is at
reasoning. Independent review is not a substitute for human approval here.
(Fast-lane 🟢 merges may auto-proceed per the Merge-Safety policy above.)

# Model Fallback (applies to EVERY session)

Current tier versions (update this line whenever a tier upgrades — always name the SPECIFIC version;
unversioned names silently go stale):
`Haiku 4.5 (cheap-reader) / Sonnet 5 (builder) / Opus 5 (seat) / Fable 5 (top-tier)`.

If the model this policy calls for is unavailable (outage, deprecated, rate-limited):
1. Fall back exactly one tier down (top-tier → seat → builder → cheap-reader) and explicitly flag
   that the work is running WITHOUT its normal tier — do not silently proceed as if nothing changed.
2. For anything gated by "escalate up, always ask first": if Fable 5 is unavailable, STOP and tell
   the human. Opus 5 is a capable substitute for most of what Fable does — say so, and say the work
   would otherwise run on it — but the human decides whether to proceed on Opus 5 or wait. Work that
   earned an escalation does not get silently downgraded.
3. For routine delegate-down work (Sonnet 5 / Haiku 4.5 unavailable): fall back to the seat model
   and keep going — no need to ask, just note it happened.

If you lose Fable 5 access permanently (plan change, retirement): switch to the `opus-5` preset —
same flow, with Opus 5 as both seat and top tier.

# Honest limits (know this)
These files are CONVENTIONS the model follows reliably — not hard enforcement. Installing this file
does not select your model; run `/model` and confirm with `/status`. The real backstop for shipping
safety is GitHub branch protection + CI. Add those under the production repos as the enforcement layer.
