# Changelog

## v2.0.1 — safety-gate tightening

Patch release. No model routing changed; no install command changed.

- **The credential gate was too narrow — and then too blunt.** v2.0.0 gated *creating, rotating,
  revoking, or transmitting* a secret, which left revealing, copying, exporting, or deleting one
  ungated — an agent could surface a key without tripping the rule. The gate now sits on the real
  risk boundary: creating/rotating/revoking/deleting a credential, sending it anywhere, or
  **exposing its value** (printing it into output, chat, a commit, a PR, a file, or a log) all
  require approval — "transferring" is mechanism-independent (a local `cp` or clipboard write
  counts), and probes that narrow the value without printing it (substrings, lengths, encodings,
  hashes, format probing, guess-and-check) count as exposure. Explicitly NOT gated: a yes/no
  check that a secret exists or is configured (the var is set, the file is there, it's
  non-empty) and ordinary *use* of already-configured authentication — so
  everyday debugging like `grep -c SUPABASE .env.local` never prompts, while `cat .env.local`
  into a transcript does.
- **"they are the ONLY interruptions" was not true.** That phrasing (inherited from v1) appeared in
  `fable-5`, `sonnet-5`, `opus-4-8`, and the blank template while those same files define several
  other stop-and-ask points. Removed the claim; the gates themselves are unchanged. `opus-5` was
  already correct here.
- **The delegation cap could suppress a mandatory reviewer.** "A separate reviewer is for the cases
  named in Independent Verify only" read as excluding the Merge-Safety subagent, which the same file
  requires. The cap now explicitly never overrides a required review, and "commit to the delegation"
  is clarified to not mean accepting a safety finding unexamined.

## v2.0.0 — Opus 5

**If you installed before this release, your `~/.claude/CLAUDE.md` is unchanged.** Updating this
repo does not update your copy. To upgrade:

```bash
git clone https://github.com/ecomvessel/claude-code-model-switch
cd claude-code-model-switch
./install.sh --preset opus-5 --update
```

It backs up your current file, shows the full diff, and asks before writing. Run it from a clone —
piping through `curl` leaves it no terminal to ask you on.

### New: `opus-5` preset — the recommended default

Haiku 4.5 reads / Sonnet 5 builds / **Opus 5 is both seat and top tier**.

Opus 5 matches or beats Fable 5 on most published launch benchmarks at half the API price, and is
the default Opus in Claude Code 2.1.219+. For most people it removes the need for a separate
escalation tier entirely.

### Changed: rules retuned for how Opus 5 actually behaves

This is the part that isn't just renaming. Anthropic's Opus 5 guidance says it **self-verifies and
delegates far more readily** than Opus 4.8, and that instructions telling it to verify now cause
*repeated* work rather than safer work. The old rules were written to correct the opposite tendency.

- **Definition of Done** — was "EVERY build clears this," a fixed checklist on every change. Now
  scales to what the change can actually break. The objective gates (query the DB, exercise the
  API/cron/webhook, check the UI against source of truth) are unchanged and still mandatory when the
  change touches those. Added: don't re-run checks that already passed, and don't invent a
  verification step for a change that can't break anything.
- **Independent Verify** — was an automatic fresh-subagent adversarial pass on every non-trivial
  change. Now reserved for changes that earn it: production/customer-data repos, auth, payments,
  credentials, migrations, customer messaging, anything hard to reverse, or genuine uncertainty.
- **New: delegation cap** — don't delegate what you could finish in a handful of tool calls, don't
  spawn a subagent to check your own work, keep spawn counts low, and commit to a delegation instead
  of re-deriving its findings.
- **New: scope and reporting section** — Opus 5 expands scope and writes longer by default. Added
  explicit scope discipline and outcome-first reporting guidance.
- **`opus-5` drops the escalate-up gate.** When the seat *is* the top tier there is nothing to
  escalate to, and asking permission to think hard in the model you're already in is pure friction.
  High-stakes *reasoning* stays on the seat, unprompted. High-stakes *actions* still ask — that gate
  is about safety, not cost, and it is unchanged.

**No safety gate was weakened — and one was strengthened.** Production actions, the merge-safety
tiers, the human `go` on production merges, and the two-lane git flow are all exactly as they were.
The Auto Mode Hard Line now *explicitly* names two actions that were previously only implied by the
escalation list: **creating/rotating/revoking/transmitting any credential or secret**, and **sending
anything to a customer** (email, SMS, push, or a message into a customer-facing channel or
helpdesk). Both are gated on the action, not on the model's confidence. This applies to every
preset, including `opus-4-8`, and to the blank `templates/CLAUDE.global.md`.

### Changed: presets

| Preset | Change |
|---|---|
| `opus-5` | **New.** Recommended default |
| `fable-5` | Seat moves Opus 4.8 → Opus 5. Fable 5 stays as the escalation tier, now scoped to very large / long-horizon runs and the benchmarks where Fable still leads |
| `sonnet-5` | Escalation target moves Opus 4.8 → Opus 5 |
| `opus-4-8` | Relabeled **previous-generation compatibility preset**. Still installable, still works. Opus 4.8 is still an *active* model at the same price as Opus 5 — this preset is superseded, not deprecated |

**No preset was removed and no install URL changed.** Every command published before v2.0.0 still
works.

### Fixed: the docs claimed something the pack cannot do

The README and SETUP said presets "work as installed" with "zero editing." A `CLAUDE.md` sets
policy, not your seat — no Markdown file can select a model. Someone could install a preset, stay in
a different model, and end up with rules confidently asserting a seat they weren't using.

Install instructions now end with the step that actually completes the switch: **`/model` → pick
your seat → `/status` to confirm**, plus the Claude Code 2.1.219+ prerequisite for Opus 5.

### Fixed: `install.sh` could silently overwrite your sidecar file

If `~/.claude/claude-code-model-switch.md` already existed, re-running the installer overwrote it
without asking. It now leaves a differing sidecar alone and points you at `--update`.

### New: versioning and safe upgrades

- **Version stamps.** Every preset's first line is now
  `<!-- claude-code-model-switch v2.0.0 · preset: <name> -->`, so an installed file can be
  identified. Files installed before v2.0.0 have no stamp and are treated as v1.
- **`install.sh --update`.** Detects the stamped file, refuses to guess when there's more than one
  candidate (`--target <path>` disambiguates), writes a collision-safe timestamped backup, prints
  the full diff, and asks before writing. Preserves file permissions. Reads confirmation from
  `/dev/tty` so it still works under `curl | bash` — and **refuses rather than assuming yes** when
  there's no terminal. `--yes` for CI.
- **Updates are failure-atomic.** The new content is staged into a temp file beside the target
  (seeded with the target's mode and owner) and then renamed into place. An interrupted or failed
  write leaves your existing file completely untouched rather than truncated.
- **Unstamped files are handled explicitly.** A v1 or hand-edited file gets a clear warning that
  this is a full replacement and custom edits will not be merged, plus the complete diff.
- **Symlinked configs are respected.** If `~/.claude/CLAUDE.md` is a symlink into a dotfiles manager
  (chezmoi, stow, yadm), `--update` follows it and rewrites the *referent*, so the link — and your
  dotfiles setup — stays intact. A dangling symlink is refused rather than guessed at.
- **Backups are claimed atomically**, so two installers running at once can't end up sharing one
  backup file.

### Fixed: a refused install no longer reports success

If an existing sidecar file differed from the preset, the installer declined to overwrite it (good)
but still printed the "you're all set" instructions and exited `0` (bad). It now says plainly that
nothing was installed and exits non-zero.

### New: CI actually tests the installer

- `scripts/test-install.sh` — 38 behavioral tests against a throwaway `$HOME`: fresh install,
  existing main file, existing sidecar (differing and identical), stamped update, unstamped update,
  ambiguous refusal, `--target`, no-TTY refusal, no-op re-runs, backup contents, permission
  preservation, and every preset installing cleanly. The interactive prompt is exercised over a
  **real PTY** (`scripts/_pty_run.py`) for both accept and decline — piping into `script` looked
  like it worked but never actually delivered the keystroke on macOS, so those assertions were
  passing for the wrong reason.
  The PTY driver kills a stuck child and exits 124 rather than hanging CI.
- Coverage also includes symlinked targets, dangling symlinks, `--repo` combined with a skipped
  global install, and five concurrent updates.
- `scripts/validate.sh` now also enforces a version stamp on every preset and greps for stale model
  names in active docs, with the compatibility preset and this changelog allowlisted. A half-finished
  migration fails CI instead of shipping.

The suite is mutation-tested: assuming-yes without a terminal, restoring the silent sidecar
overwrite, and skipping the backup are each caught.

---

## v1.x

Initial public release: presets (`fable-5`, `opus-4-8`, `sonnet-5`), blank templates, worked
examples, merge-safety and two-lane shipping rules, installer, and docs/link validation in CI.
