<!--
  EXAMPLE — global ~/.claude/CLAUDE.md filled in for a multi-tier plan.
  Roles are mapped to specific model versions; swap in your own.
  If you do not have Fable access, make Opus 5 (or your strongest available model) the top tier —
  on most plans Opus 5 is both the seat and the top tier, and nothing escalates.
-->

# Verify Before Recommending (applies to EVERY session)

Before offering next steps, re-check the LIVE repo/PR/prod state (git fetch, gh pr view, actual
files) — do not rely on memory or your own previous messages; they go stale. Give the best option
only after verification, and explicitly label anything unverified. If the best option is a merge,
deploy, or migration: show the evidence first (what was checked, what it showed), then confirm.

# Model Routing (applies to EVERY session)

Default seat = **Opus 5**. The seat is the model I sit in; it plans, decides, and reviews. It
delegates the rest.

**Two gates govern all model movement:**
1. **Delegate DOWN = automatic and silent.** Bulk reading / repo surveys / logs → **Haiku 4.5**.
   Mechanical build-from-a-clear-plan (boilerplate, tests, lint/typecheck fixes, simple refactors,
   UI/styling) → **Sonnet 5**. As subagents, scoped: no deploy, no merge, no live-API calls.
2. **Escalate UP to the top-tier model, OR any PRODUCTION ACTION = ALWAYS ask first.**

**Escalate to the top-tier model (Fable 5, if available) ONLY for:** very large or long-horizon
autonomous runs, and the task shapes where Fable still leads Opus 5. **UI/styling → Sonnet 5.**
Reserve the top tier for genuinely heavy work (~20%), never routine coding.

If your top tier IS your seat (no Fable), high-stakes reasoning stays on the seat and needs no
approval — only production actions ask.

**Delegation cap:** Opus 5 reaches for subagents readily. Don't delegate what you could finish in a
handful of tool calls, don't spawn a subagent purely to re-read work you just did, and keep spawn
counts low. This cap NEVER overrides a required review — Independent Verify and the Merge-Safety
subagent are mandatory wherever their triggers fire.

# Model Fallback (applies to EVERY session)

Current versions (roles → models):
`Haiku 4.5 (cheap-reader) / Sonnet 5 (builder) / Opus 5 (seat) / Fable 5 if available, otherwise Opus 5 (top-tier)`

If a model is unavailable (outage, deprecated, rate-limited):
1. Fall back exactly one tier down (top-tier → seat → builder → cheap-reader) and say so out loud.
2. If the missing model was the top-tier gated behind "ask first" (security, migrations, prod
   debugging): STOP and ask whether to proceed on the fallback tier or wait.
3. Routine delegate-down work (Sonnet/Haiku down): fall back to the seat model, note it, keep going.

# Two Lanes: Fast vs Proper-Flow, Definition of Done, Independent Verify, Merge-Safety Agent,
# Auto Mode Hard Line
# → identical to templates/CLAUDE.global.md; copy those sections in verbatim.
