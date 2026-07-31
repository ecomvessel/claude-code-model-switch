#!/usr/bin/env bash
# validate.sh — the same check CI runs, runnable locally.
# 1) required files exist  2) every relative Markdown link resolves to a real file.
# Docs-only repo, so "CI" here is link + structure integrity — deterministic, no network.
set -euo pipefail

cd "$(dirname "$0")/.."
fail=0
LINK_FAIL=$(mktemp)              # fresh each run — no stale-file false failures
trap 'rm -f "$LINK_FAIL"' EXIT

echo "==> Required files"
required=(
  README.md
  SETUP.md
  LICENSE
  CHANGELOG.md
  MODEL_TIERS.md
  install.sh
  quick-install.sh
  scripts/test-install.sh
  scripts/_pty_run.py
  templates/CLAUDE.global.md
  templates/CLAUDE.repo.md
  presets/README.md
  presets/opus-5/CLAUDE.md
  presets/fable-5/CLAUDE.md
  presets/opus-4-8/CLAUDE.md
  presets/sonnet-5/CLAUDE.md
)
for f in "${required[@]}"; do
  if [ -e "$f" ]; then
    echo "  ok  $f"
  else
    echo "  MISSING  $f"; fail=1
  fi
done

echo "==> Presets are fully filled in (no leftover <PLACEHOLDER>s)"
# <TARGET_BRANCH> in shell examples is illustrative, not a config placeholder — allow it.
if grep -rn "PLACEHOLDER\|<YOUR" presets/*/CLAUDE.md 2>/dev/null; then
  echo "  a preset still contains a placeholder — presets must work as installed"; fail=1
else
  echo "  ok  presets contain no placeholders"
fi

echo "==> Every preset carries a version stamp matching the CHANGELOG"
# The newest "## vX.Y.Z" heading in CHANGELOG.md is the release being shipped.
# Every preset stamp must match it — otherwise a patched file is indistinguishable
# from the version it patched, which defeats the point of stamping.
CHANGELOG_VERSION="$(grep -m1 -oE '^## v[0-9]+\.[0-9]+\.[0-9]+' CHANGELOG.md | sed 's/^## v//')"
if [ -z "$CHANGELOG_VERSION" ]; then
  echo "  could not read a version from the top of CHANGELOG.md"; fail=1
else
  echo "  CHANGELOG says: v$CHANGELOG_VERSION"
fi
for p in presets/*/CLAUDE.md; do
  name="$(basename "$(dirname "$p")")"
  if head -n 1 "$p" | grep -q "^<!-- claude-code-model-switch v${CHANGELOG_VERSION} .* preset: $name -->$"; then
    echo "  ok  $p"
  else
    echo "  WRONG/MISSING STAMP  $p"
    echo "      expected line 1: <!-- claude-code-model-switch v${CHANGELOG_VERSION} · preset: $name -->"
    echo "      got:             $(head -n 1 "$p")"
    fail=1
  fi
done

echo "==> No stale model assigned to a ROLE in active configs"
# Mentioning Opus 4.8 in prose (upgrade notes, comparisons, changelog) is fine and wanted.
# What must never go stale is Opus 4.8 sitting in a ROLE SLOT — seat / top-tier / builder /
# cheap-reader / escalation target — anywhere except the compatibility preset that is meant
# to name it. That is the exact signature of a half-finished migration.
ROLE_CONTEXT='Default seat|Escalate (UP )?to|\(seat|\(top-tier|\(builder|\(cheap-reader|seat AND top-tier|seat \+ top-tier'
STALE_HITS=$(grep -rnE "($ROLE_CONTEXT)" \
    presets templates examples 2>/dev/null \
  | grep -E 'Opus[ -]?4\.?8' \
  | grep -v '^presets/opus-4-8/CLAUDE.md:' \
  || true)
if [ -n "$STALE_HITS" ]; then
  echo "  Opus 4.8 is still assigned to a role outside the compatibility preset:"
  printf '%s\n' "$STALE_HITS" | sed 's/^/    /'
  fail=1
else
  echo "  ok  no stale model in any role slot"
fi

echo "==> Relative Markdown links resolve"
while IFS= read -r -d '' md; do
  dir=$(dirname "$md")
  # pull each ](target) target out of the file
  { grep -oE '\]\([^)]+\)' "$md" 2>/dev/null || true; } | sed -E 's/^\]\(//; s/\)$//' | while IFS= read -r link; do
    # skip external / anchors / mailto etc.
    case "$link" in
      http://*|https://*|mailto:*|tel:*|\#*) continue ;;
    esac
    target="${link%%#*}"          # strip #anchor
    [ -z "$target" ] && continue
    resolved="$dir/$target"
    if [ ! -e "$resolved" ]; then
      echo "  BROKEN  $md -> $link"
      echo "broken" >> "$LINK_FAIL"
    fi
  done
done < <(find . -name '*.md' -not -path './.git/*' -print0)

if [ -s "$LINK_FAIL" ]; then
  fail=1
else
  echo "  ok  no broken relative links"
fi

echo "==> install.sh is valid bash"
if bash -n install.sh; then
  echo "  ok  install.sh parses"
else
  echo "  install.sh has a syntax error"; fail=1
fi

echo "==> quick-install.sh is valid bash"
if bash -n quick-install.sh; then
  echo "  ok  quick-install.sh parses"
else
  echo "  quick-install.sh has a syntax error"; fail=1
fi

echo "==> install.sh behavioral tests (fresh install, sidecar, --update, backups, refusals)"
if bash scripts/test-install.sh; then
  echo "  ok  install.sh behaves correctly"
else
  echo "  install.sh behavioral tests failed"; fail=1
fi

if [ "$fail" -eq 0 ]; then
  echo "PASS"
else
  echo "FAIL"; exit 1
fi
