#!/usr/bin/env bash
# test-install.sh — behavioral tests for install.sh, especially the --update overwrite machinery.
# Every test runs against a throwaway $HOME so nothing touches the real ~/.claude.
set -uo pipefail

cd "$(dirname "$0")/.."
REPO="$PWD"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
fail() { FAIL=$((FAIL + 1)); printf '  FAIL %s\n' "$1"; [ -n "${2:-}" ] && printf '       %s\n' "$2"; }

# Run install.sh with a sandboxed HOME. Usage: run_install <home> [args...]
run_install() {
  local home="$1"; shift
  HOME="$home" bash "$REPO/install.sh" "$@" 2>&1
}

# Run install.sh attached to a REAL PTY and feed it an answer, so the interactive
# /dev/tty confirmation path is genuinely exercised (not just the --yes bypass).
# Piping into `script` is not portable — on BSD/macOS the bytes never reach the
# child's terminal — so a small Python PTY driver does it instead.
have_pty() { command -v python3 >/dev/null 2>&1; }
run_install_pty() {
  local home="$1" answer="$2"; shift 2
  HOME="$home" python3 "$REPO/scripts/_pty_run.py" "$answer" bash "$REPO/install.sh" "$@" 2>&1
}

new_home() {
  local d; d="$(mktemp -d)"
  mkdir -p "$d/.claude"
  printf '%s' "$d"
}

echo "install.sh behavioral tests"
echo

# ── 1. Fresh install writes the global file ──────────────────────────────────
H="$(new_home)"
out="$(run_install "$H" --preset opus-5)"
if [ -f "$H/.claude/CLAUDE.md" ] && grep -q "preset: opus-5" "$H/.claude/CLAUDE.md"; then
  pass "fresh install writes ~/.claude/CLAUDE.md"
else
  fail "fresh install writes ~/.claude/CLAUDE.md" "$out"
fi
if printf '%s' "$out" | grep -q "/model"; then
  pass "fresh install tells the user to run /model"
else
  fail "fresh install tells the user to run /model" "$out"
fi
rm -rf "$H"

# ── 2. Existing main file is never touched; sidecar is written ───────────────
H="$(new_home)"
printf 'MY OWN CONFIG\n' > "$H/.claude/CLAUDE.md"
run_install "$H" --preset opus-5 >/dev/null
if [ "$(cat "$H/.claude/CLAUDE.md")" = "MY OWN CONFIG" ]; then
  pass "existing CLAUDE.md left untouched"
else
  fail "existing CLAUDE.md left untouched"
fi
if grep -q "preset: opus-5" "$H/.claude/claude-code-model-switch.md" 2>/dev/null; then
  pass "sidecar written when main file exists"
else
  fail "sidecar written when main file exists"
fi
rm -rf "$H"

# ── 3. Existing DIFFERING sidecar is not silently clobbered ─────────────────
H="$(new_home)"
printf 'MY OWN CONFIG\n' > "$H/.claude/CLAUDE.md"
printf 'CUSTOM SIDECAR CONTENT\n' > "$H/.claude/claude-code-model-switch.md"
out="$(run_install "$H" --preset opus-5)"; rc=$?
if [ "$rc" -eq 3 ]; then
  pass "refusing a differing sidecar exits 3 (does not fake success)"
else
  fail "refusing a differing sidecar exits 3 (does not fake success)" "rc=$rc"
fi
if ! printf '%s' "$out" | grep -q "REQUIRED — installing this file"; then
  pass "refusing a differing sidecar does not print the success banner"
else
  fail "refusing a differing sidecar does not print the success banner"
fi
if [ "$(cat "$H/.claude/claude-code-model-switch.md")" = "CUSTOM SIDECAR CONTENT" ]; then
  pass "differing sidecar NOT overwritten (regression guard)"
else
  fail "differing sidecar NOT overwritten (regression guard)" "sidecar was clobbered"
fi
if printf '%s' "$out" | grep -q -- "--update"; then
  pass "differing sidecar points user at --update"
else
  fail "differing sidecar points user at --update" "$out"
fi
rm -rf "$H"

# ── 4. Identical sidecar is a clean no-op ───────────────────────────────────
H="$(new_home)"
printf 'MY OWN CONFIG\n' > "$H/.claude/CLAUDE.md"
cp "$REPO/presets/opus-5/CLAUDE.md" "$H/.claude/claude-code-model-switch.md"
out="$(run_install "$H" --preset opus-5)"
if printf '%s' "$out" | grep -qi "already up to date"; then
  pass "identical sidecar reported as up to date"
else
  fail "identical sidecar reported as up to date" "$out"
fi
rm -rf "$H"

# ── 5. --update on a stamped file replaces it and leaves a backup ───────────
H="$(new_home)"
cp "$REPO/presets/opus-4-8/CLAUDE.md" "$H/.claude/CLAUDE.md"
out="$(run_install "$H" --preset opus-5 --update --yes)"
if grep -q "preset: opus-5" "$H/.claude/CLAUDE.md"; then
  pass "--update replaces a stamped file"
else
  fail "--update replaces a stamped file" "$out"
fi
if ls "$H/.claude/"CLAUDE.md.bak.* >/dev/null 2>&1; then
  pass "--update leaves a timestamped backup"
else
  fail "--update leaves a timestamped backup" "$out"
fi
if grep -q "preset: opus-4-8" "$H/.claude/"CLAUDE.md.bak.* 2>/dev/null; then
  pass "backup contains the ORIGINAL content"
else
  fail "backup contains the ORIGINAL content"
fi
rm -rf "$H"

# ── 6. --update on an UNSTAMPED (v1) file warns about full replacement ──────
H="$(new_home)"
printf 'OLD V1 CONFIG WITH NO STAMP\n' > "$H/.claude/CLAUDE.md"
out="$(run_install "$H" --preset opus-5 --update --yes)"
if printf '%s' "$out" | grep -qi "no version stamp"; then
  pass "unstamped file warns it has no stamp"
else
  fail "unstamped file warns it has no stamp" "$out"
fi
if printf '%s' "$out" | grep -qi "will NOT be merged"; then
  pass "unstamped file warns edits are not merged"
else
  fail "unstamped file warns edits are not merged" "$out"
fi
rm -rf "$H"

# ── 7. --update refuses when BOTH candidates are stamped (ambiguous) ────────
H="$(new_home)"
cp "$REPO/presets/opus-4-8/CLAUDE.md" "$H/.claude/CLAUDE.md"
cp "$REPO/presets/fable-5/CLAUDE.md" "$H/.claude/claude-code-model-switch.md"
out="$(run_install "$H" --preset opus-5 --update --yes)"; rc=$?
if [ "$rc" -ne 0 ] && printf '%s' "$out" | grep -qi "more than one"; then
  pass "ambiguous target refuses instead of guessing"
else
  fail "ambiguous target refuses instead of guessing" "$out"
fi
if grep -q "preset: opus-4-8" "$H/.claude/CLAUDE.md"; then
  pass "ambiguous refusal changed nothing"
else
  fail "ambiguous refusal changed nothing"
fi
rm -rf "$H"

# ── 8. --target disambiguates ───────────────────────────────────────────────
H="$(new_home)"
cp "$REPO/presets/opus-4-8/CLAUDE.md" "$H/.claude/CLAUDE.md"
cp "$REPO/presets/fable-5/CLAUDE.md" "$H/.claude/claude-code-model-switch.md"
run_install "$H" --preset opus-5 --update --yes --target "$H/.claude/claude-code-model-switch.md" >/dev/null
if grep -q "preset: opus-5" "$H/.claude/claude-code-model-switch.md" && \
   grep -q "preset: opus-4-8" "$H/.claude/CLAUDE.md"; then
  pass "--target updates only the named file"
else
  fail "--target updates only the named file"
fi
rm -rf "$H"

# ── 9. Declining at a REAL terminal changes nothing ─────────────────────────
if have_pty; then
  H="$(new_home)"
  cp "$REPO/presets/opus-4-8/CLAUDE.md" "$H/.claude/CLAUDE.md"
  before="$(shasum "$H/.claude/CLAUDE.md" | awk '{print $1}')"
  out="$(run_install_pty "$H" "n" --preset opus-5 --update)"; rc=$?
  after="$(shasum "$H/.claude/CLAUDE.md" | awk '{print $1}')"
  if [ "$before" = "$after" ] && [ "$rc" -ne 0 ]; then
    pass "[pty] declining leaves the file unchanged and exits non-zero"
  else
    fail "[pty] declining leaves the file unchanged and exits non-zero" "$out"
  fi
  if ! ls "$H/.claude/"CLAUDE.md.bak.* >/dev/null 2>&1; then
    pass "[pty] declining creates no backup"
  else
    fail "[pty] declining creates no backup"
  fi
  rm -rf "$H"

  # 9b. Accepting at a real terminal DOES write — proves the prompt path works,
  #     not just the --yes bypass.
  H="$(new_home)"
  cp "$REPO/presets/opus-4-8/CLAUDE.md" "$H/.claude/CLAUDE.md"
  out="$(run_install_pty "$H" "y" --preset opus-5 --update)"; rc=$?
  if [ "$rc" -eq 0 ] && grep -q "preset: opus-5" "$H/.claude/CLAUDE.md"; then
    pass "[pty] accepting at the prompt writes the update"
  else
    fail "[pty] accepting at the prompt writes the update" "$out"
  fi
  if ls "$H/.claude/"CLAUDE.md.bak.* >/dev/null 2>&1; then
    pass "[pty] accepting leaves a backup"
  else
    fail "[pty] accepting leaves a backup"
  fi
  rm -rf "$H"
else
  echo "  skip  PTY tests (no 'script' command available)"
fi

# ── 10. Non-interactive with no TTY and no --yes must REFUSE, not assume yes ─
H="$(new_home)"
cp "$REPO/presets/opus-4-8/CLAUDE.md" "$H/.claude/CLAUDE.md"
before="$(shasum "$H/.claude/CLAUDE.md" | awk '{print $1}')"
out="$(run_install "$H" --preset opus-5 --update < /dev/null)"; rc=$?
after="$(shasum "$H/.claude/CLAUDE.md" | awk '{print $1}')"
if [ "$before" = "$after" ] && [ "$rc" -ne 0 ]; then
  pass "no-TTY + no --yes refuses (does not assume yes)"
else
  fail "no-TTY + no --yes refuses (does not assume yes)" "$out"
fi
rm -rf "$H"

# ── 11. Re-running --update on an identical file is a clean no-op ───────────
H="$(new_home)"
cp "$REPO/presets/opus-5/CLAUDE.md" "$H/.claude/CLAUDE.md"
out="$(run_install "$H" --preset opus-5 --update --yes)"; rc=$?
if [ "$rc" -eq 0 ] && printf '%s' "$out" | grep -qi "already identical"; then
  pass "identical --update is a no-op, exit 0"
else
  fail "identical --update is a no-op, exit 0" "$out"
fi
if ! ls "$H/.claude/"CLAUDE.md.bak.* >/dev/null 2>&1; then
  pass "no-op --update creates no backup"
else
  fail "no-op --update creates no backup"
fi
rm -rf "$H"

# ── 12. --update preserves file permissions ─────────────────────────────────
H="$(new_home)"
cp "$REPO/presets/opus-4-8/CLAUDE.md" "$H/.claude/CLAUDE.md"
chmod 600 "$H/.claude/CLAUDE.md"
run_install "$H" --preset opus-5 --update --yes >/dev/null
mode="$(ls -l "$H/.claude/CLAUDE.md" | cut -c1-10)"
if [ "$mode" = "-rw-------" ]; then
  pass "--update preserves permissions (600)"
else
  fail "--update preserves permissions (600)" "got $mode"
fi
# The BACKUP must be just as restrictive — it holds the same content.
bmode="$(ls -l "$H/.claude/"CLAUDE.md.bak.* 2>/dev/null | head -1 | cut -c1-10)"
if [ "$bmode" = "-rw-------" ]; then
  pass "--update backup is as restrictive as the original (600)"
else
  fail "--update backup is as restrictive as the original (600)" "got $bmode"
fi
rm -rf "$H"

# ── 13. --update with nothing installed exits non-zero ──────────────────────
H="$(new_home)"
out="$(run_install "$H" --preset opus-5 --update --yes)"; rc=$?
if [ "$rc" -ne 0 ] && printf '%s' "$out" | grep -qi "nothing to update"; then
  pass "--update with no existing config exits non-zero"
else
  fail "--update with no existing config exits non-zero" "$out"
fi
rm -rf "$H"

# ── 15. --update through a SYMLINK updates the referent, keeping the link ────
H="$(new_home)"
mkdir -p "$H/dotfiles"
cp "$REPO/presets/opus-4-8/CLAUDE.md" "$H/dotfiles/claude.md"
ln -s "$H/dotfiles/claude.md" "$H/.claude/CLAUDE.md"
out="$(run_install "$H" --preset opus-5 --update --yes)"
if [ -L "$H/.claude/CLAUDE.md" ]; then
  pass "[symlink] the symlink itself survives the update"
else
  fail "[symlink] the symlink itself survives the update" "it became a regular file"
fi
if grep -q "preset: opus-5" "$H/dotfiles/claude.md" 2>/dev/null; then
  pass "[symlink] the referent received the new content"
else
  fail "[symlink] the referent received the new content" "$out"
fi
if ls "$H/dotfiles/"claude.md.bak.* >/dev/null 2>&1; then
  pass "[symlink] backup written next to the referent"
else
  fail "[symlink] backup written next to the referent"
fi
rm -rf "$H"

# ── 16. A dangling symlink is refused, not guessed at ───────────────────────
H="$(new_home)"
ln -s "$H/nope/missing.md" "$H/.claude/CLAUDE.md"
out="$(run_install "$H" --preset opus-5 --update --yes)"; rc=$?
if [ "$rc" -ne 0 ] && printf '%s' "$out" | grep -qi "not a regular file"; then
  pass "[symlink] dangling symlink is refused"
else
  fail "[symlink] dangling symlink is refused" "$out"
fi
rm -rf "$H"

# ── 17. --repo still reports the repo file even when the global install is skipped ─
H="$(new_home)"
D="$(mktemp -d)"
printf 'MY OWN CONFIG\n' > "$H/.claude/CLAUDE.md"
printf 'CUSTOM SIDECAR\n' > "$H/.claude/claude-code-model-switch.md"
out="$(cd "$D" && HOME="$H" bash "$REPO/install.sh" --preset opus-5 --repo 2>&1)"; rc=$?
if [ -f "$D/CLAUDE.md" ] && printf '%s' "$out" | grep -qi "per-repo template above was written"; then
  pass "[--repo] does not claim 'nothing installed' after writing the repo template"
else
  fail "[--repo] does not claim 'nothing installed' after writing the repo template" "$out"
fi
if [ "$rc" -eq 3 ]; then
  pass "[--repo] still signals the skipped global install via exit 3"
else
  fail "[--repo] still signals the skipped global install via exit 3" "rc=$rc"
fi
rm -rf "$H" "$D"

# ── 18. Concurrent updates each get their OWN backup ────────────────────────
H="$(new_home)"
cp "$REPO/presets/opus-4-8/CLAUDE.md" "$H/.claude/CLAUDE.md"
for i in 1 2 3 4 5; do
  ( HOME="$H" bash "$REPO/install.sh" --preset opus-5 --update --yes >/dev/null 2>&1 ) &
done
wait
n_backups=$(ls "$H/.claude/" 2>/dev/null | grep -c 'CLAUDE\.md\.bak\.' || true)
n_tmp=$(ls "$H/.claude/" 2>/dev/null | grep -c 'CLAUDE\.md\.tmp\.' || true)
if [ "$n_backups" -ge 1 ] && [ "$n_tmp" -eq 0 ]; then
  pass "[concurrent] backups created ($n_backups), no temp files left behind"
else
  fail "[concurrent] backups created, no temp files left behind" "backups=$n_backups tmp=$n_tmp"
fi
if grep -q "preset: opus-5" "$H/.claude/CLAUDE.md"; then
  pass "[concurrent] final file is complete and correct"
else
  fail "[concurrent] final file is complete and correct"
fi
rm -rf "$H"

# ── 14. Every preset installs cleanly and carries a stamp ───────────────────
for p in $(find "$REPO/presets" -mindepth 1 -maxdepth 1 -type d -exec basename {} \; | sort); do
  H="$(new_home)"
  run_install "$H" --preset "$p" >/dev/null 2>&1
  if grep -q "preset: $p" "$H/.claude/CLAUDE.md" 2>/dev/null; then
    pass "preset '$p' installs and is stamped"
  else
    fail "preset '$p' installs and is stamped"
  fi
  rm -rf "$H"
done

echo
printf 'passed: %d   failed: %d\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ] || exit 1
