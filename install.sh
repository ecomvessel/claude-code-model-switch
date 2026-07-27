#!/usr/bin/env bash
# install.sh — set up Claude Code Model Switch WITHOUT clobbering your existing config.
#
#   ./install.sh                       # blank template: edit <PLACEHOLDER>s after install
#   ./install.sh --preset opus-5       # pre-filled config for your plan (see presets/)
#   ./install.sh --repo                # also drop a per-repo template into the current directory
#   ./install.sh --preset opus-5 --update
#                                      # upgrade a file this installer previously wrote:
#                                      # backs up, shows the diff, asks before writing
#
# Options:
#   --target <path>   with --update: name the file to update (skips auto-detection)
#   --yes             assume yes for confirmations (for CI / non-interactive use)
#
# INSTALLING DOES NOT CHANGE YOUR MODEL. These files set policy, not your seat.
# Finish up with:  /model  → pick your seat → /status to confirm.
#
# Without --update this NEVER overwrites an existing file. If you already have a global
# ~/.claude/CLAUDE.md, it installs alongside and prints one line for you to add.
set -euo pipefail

CALLER_DIR="$PWD"                 # where the user ran the command (for --repo)
cd "$(dirname "$0")"             # repo dir, so template paths resolve
CLAUDE_DIR="$HOME/.claude"
GLOBAL_SRC="templates/CLAUDE.global.md"
SIDE_FILE="$CLAUDE_DIR/claude-code-model-switch.md"
MAIN_FILE="$CLAUDE_DIR/CLAUDE.md"

list_presets() {
  find presets -mindepth 1 -maxdepth 1 -type d -exec basename {} \; 2>/dev/null | sort
}

# Prints "version<TAB>preset" if the file carries our version stamp, else nothing.
read_stamp() {
  [ -f "$1" ] || return 0
  head -n 3 "$1" 2>/dev/null \
    | sed -n 's/^<!-- claude-code-model-switch v\([^ ]*\) .* preset: \([^ ]*\) -->.*/\1\t\2/p' \
    | head -n 1
}

# Ask a yes/no question. Reads from /dev/tty so it still works under `curl | bash`,
# where stdin is the script itself. No TTY and no --yes => refuse (never assume yes).
assume_yes=0
confirm() {
  if [ "$assume_yes" -eq 1 ]; then
    echo "  (--yes given — proceeding)"
    return 0
  fi
  # Actually try to OPEN the controlling terminal. `[ -r /dev/tty ]` is not a valid
  # check: the node can exist and still fail to open ("Device not configured") when
  # the process has no controlling terminal.
  if ! { : < /dev/tty; } 2>/dev/null; then
    echo
    echo "✗ Need a yes/no answer but there is no terminal to ask on." >&2
    echo "  You are probably piping this script (curl | bash)." >&2
    echo "  Re-run from a clone, or pass --yes if you have already reviewed the diff." >&2
    return 1
  fi
  local reply=""
  printf '%s' "$1" > /dev/tty
  read -r reply < /dev/tty || reply=""
  case "$reply" in
    y|Y|yes|YES|Yes) return 0 ;;
    *) return 1 ;;
  esac
}

# Follow a symlink chain to the real file. Dotfiles managers (chezmoi, stow, yadm)
# symlink ~/.claude/CLAUDE.md into their own store; writing the LINK instead of its
# referent would silently detach the file from the manager. No `readlink -f` here —
# it is not portable to older BSD/macOS.
resolve_symlink() {
  local path="$1" depth=0 link dir
  while [ -L "$path" ] && [ "$depth" -lt 10 ]; do
    link="$(readlink "$path")"
    case "$link" in
      /*) path="$link" ;;
      *)  dir="$(dirname "$path")"; path="$dir/$link" ;;
    esac
    depth=$((depth + 1))
  done
  printf '%s' "$path"
}

# Claim a backup path ATOMICALLY. Two installers running at once must not agree on
# the same filename and end up sharing one backup.
backup_path_for() {
  local base="$1.bak.$(date +%Y%m%d%H%M%S)"
  local candidate="$base" n=1
  while :; do
    # `set -C` makes `>` fail rather than truncate if the file already exists —
    # the create is atomic, so only one racer can win a given name. `umask 077`
    # means the placeholder is never briefly world-readable; the caller then
    # `cp -p`s over it, which applies the ORIGINAL file's mode.
    if (umask 077; set -C; : > "$candidate") 2>/dev/null; then
      printf '%s' "$candidate"
      return 0
    fi
    candidate="$base.$n"
    n=$((n + 1))
    if [ "$n" -gt 100 ]; then
      echo "✗ Could not create a backup file next to $1" >&2
      return 1
    fi
  done
}

# Replace $2 with the contents of $1 atomically, preserving $2's permissions and owner.
# Staged through a temp file in the same directory, then renamed — so a failed or
# interrupted write can never leave the live config truncated or half-written.
write_atomically() {
  local src="$1" target="$2"
  local tmp="${target}.tmp.$$"
  # cp -p seeds tmp with the target's mode/owner; the redirect then replaces the
  # CONTENT without disturbing that metadata.
  if ! cp -p "$target" "$tmp" 2>/dev/null; then
    echo "✗ Could not stage the update next to $target" >&2
    return 1
  fi
  if ! cat "$src" > "$tmp"; then
    rm -f "$tmp"
    echo "✗ Write failed — $target left untouched." >&2
    return 1
  fi
  if ! mv -f "$tmp" "$target"; then
    rm -f "$tmp"
    echo "✗ Could not replace $target — it is untouched." >&2
    return 1
  fi
}

want_repo=0
do_update=0
nothing_installed=0
preset=""
explicit_target=""
while [ $# -gt 0 ]; do
  case "$1" in
    --repo) want_repo=1 ;;
    --update) do_update=1 ;;
    --yes) assume_yes=1 ;;
    --target)
      explicit_target="${2:-}"
      if [ -z "$explicit_target" ]; then
        echo "--target needs a file path" >&2
        exit 1
      fi
      shift ;;
    --preset)
      preset="${2:-}"
      if [ -z "$preset" ]; then
        echo "--preset needs a name. Available presets:" >&2
        list_presets >&2
        exit 1
      fi
      shift ;;
    *) echo "Unknown option: $1 (supported: --preset <name>, --repo, --update, --target <path>, --yes)" >&2; exit 1 ;;
  esac
  shift
done

if [ -n "$preset" ]; then
  if [ ! -f "presets/$preset/CLAUDE.md" ]; then
    echo "Unknown preset: '$preset'. Available presets:" >&2
    list_presets >&2
    exit 1
  fi
  GLOBAL_SRC="presets/$preset/CLAUDE.md"
fi

echo "Claude Code Model Switch — installer"
[ -n "$preset" ] && echo "Using preset: $preset"
echo

mkdir -p "$CLAUDE_DIR"

# ─────────────────────────────────────────────────────────────────────────────
# UPDATE MODE — replace a file this installer previously wrote.
# ─────────────────────────────────────────────────────────────────────────────
if [ "$do_update" -eq 1 ]; then
  if [ "$want_repo" -eq 1 ]; then
    echo "✗ --update and --repo do nothing together; run them separately." >&2
    exit 1
  fi

  target=""
  if [ -n "$explicit_target" ]; then
    if [ ! -f "$explicit_target" ]; then
      echo "✗ --target '$explicit_target' does not exist." >&2
      exit 1
    fi
    target="$explicit_target"
  else
    # Auto-detect: prefer a file carrying our stamp. Refuse if that is ambiguous.
    stamped=()
    [ -n "$(read_stamp "$MAIN_FILE")" ] && stamped+=("$MAIN_FILE")
    [ -n "$(read_stamp "$SIDE_FILE")" ] && stamped+=("$SIDE_FILE")

    if [ "${#stamped[@]}" -eq 1 ]; then
      target="${stamped[0]}"
    elif [ "${#stamped[@]}" -gt 1 ]; then
      echo "✗ Found more than one file written by this installer:" >&2
      printf '    %s\n' "${stamped[@]}" >&2
      echo "  Refusing to guess. Re-run with --target <path> naming the one to update." >&2
      exit 1
    else
      # Nothing stamped — pre-v2.0.0 install, or hand-written files.
      # -L as well as -f: a DANGLING symlink is still a candidate we must report
      # on rather than silently claim nothing is installed.
      existing=()
      { [ -f "$MAIN_FILE" ] || [ -L "$MAIN_FILE" ]; } && existing+=("$MAIN_FILE")
      { [ -f "$SIDE_FILE" ] || [ -L "$SIDE_FILE" ]; } && existing+=("$SIDE_FILE")
      if [ "${#existing[@]}" -eq 0 ]; then
        echo "Nothing to update — no existing config found." >&2
        echo "Run without --update to install fresh." >&2
        exit 1
      fi
      if [ "${#existing[@]}" -gt 1 ]; then
        echo "✗ No version stamp found, and there is more than one candidate:" >&2
        printf '    %s\n' "${existing[@]}" >&2
        echo "  Refusing to guess. Re-run with --target <path>." >&2
        exit 1
      fi
      target="${existing[0]}"
      if [ -L "$target" ] && [ ! -e "$target" ]; then
        echo "✗ $target is a symlink pointing at '$(resolve_symlink "$target")'," >&2
        echo "  which is not a regular file. Refusing to guess." >&2
        echo "  Fix the link, or pass --target with the real path." >&2
        exit 1
      fi
      echo "! $target has no version stamp."
      echo "  That means it predates v2.0.0 or has been edited by hand."
      echo "  This is a FULL REPLACEMENT — your custom edits will NOT be merged in."
      echo "  Read the diff below carefully; your current file is backed up either way."
      echo
    fi
  fi

  if [ -z "$preset" ]; then
    echo "✗ --update needs --preset <name> so it knows what to install." >&2
    echo "  Available presets:" >&2
    list_presets >&2
    exit 1
  fi

  if [ -L "$target" ]; then
    resolved="$(resolve_symlink "$target")"
    if [ ! -f "$resolved" ]; then
      echo "✗ $target is a symlink pointing at '$resolved', which is not a regular file." >&2
      echo "  Refusing to guess. Point --target at the real file." >&2
      exit 1
    fi
    echo "! $target is a symlink (probably a dotfiles manager)."
    echo "  Updating the file it points at, so the link stays intact:"
    echo "      $resolved"
    echo
    target="$resolved"
  fi

  if cmp -s "$GLOBAL_SRC" "$target"; then
    echo "✓ $target is already identical to preset '$preset' — nothing to do."
    exit 0
  fi

  current_stamp="$(read_stamp "$target" || true)"
  if [ -n "$current_stamp" ]; then
    echo "Current: $target"
    printf '  version %s, preset %s\n' "$(printf '%s' "$current_stamp" | cut -f1)" \
                                       "$(printf '%s' "$current_stamp" | cut -f2)"
  fi
  new_stamp="$(read_stamp "$GLOBAL_SRC" || true)"
  [ -n "$new_stamp" ] && printf 'Incoming: version %s, preset %s\n' \
      "$(printf '%s' "$new_stamp" | cut -f1)" "$(printf '%s' "$new_stamp" | cut -f2)"
  echo
  echo "───────────────── diff (current → incoming) ─────────────────"
  diff -u "$target" "$GLOBAL_SRC" || true
  echo "─────────────────────────────────────────────────────────────"
  echo

  if ! confirm "Replace $target with preset '$preset'? [y/N] "; then
    echo
    echo "Aborted — nothing was changed."
    exit 1
  fi

  if ! backup="$(backup_path_for "$target")"; then
    exit 1
  fi
  # cp -p onto the already-claimed name copies the content AND applies the source's
  # mode, so a 0600 config never yields a 0644 backup.
  cp -p "$target" "$backup"
  if ! write_atomically "$GLOBAL_SRC" "$target"; then
    echo "  Your file is unchanged. A copy is also at: $backup" >&2
    exit 1
  fi
  echo
  echo "✓ Updated $target"
  echo "  Backup of your previous file: $backup"
  echo
  echo "Now finish the switch in Claude Code:"
  echo "  1. /model   → select the seat this preset names"
  echo "  2. /status  → confirm it took"
  echo "  (Opus 5 presets need Claude Code 2.1.219+ — check with: claude --version)"
  exit 0
fi

# ─────────────────────────────────────────────────────────────────────────────
# INSTALL MODE — never overwrites anything.
# ─────────────────────────────────────────────────────────────────────────────
if [ ! -f "$MAIN_FILE" ]; then
  # Fresh machine, no existing global config → safe to make our rules the global file.
  cp "$GLOBAL_SRC" "$MAIN_FILE"
  echo "✓ No existing ~/.claude/CLAUDE.md — installed the global rules there."
  target_to_edit="$MAIN_FILE"
else
  # Existing config present → DO NOT touch it. Install alongside.
  if [ -f "$SIDE_FILE" ]; then
    if cmp -s "$GLOBAL_SRC" "$SIDE_FILE"; then
      echo "• $SIDE_FILE is already up to date — left it alone."
    else
      echo "• You already have $SIDE_FILE and it differs from this preset."
      echo "  NOT overwriting it. To replace it, review the change first:"
      echo "      ./install.sh --preset ${preset:-<name>} --update --target \"$SIDE_FILE\""
      nothing_installed=1
    fi
  else
    cp "$GLOBAL_SRC" "$SIDE_FILE"
    echo "• You already have ~/.claude/CLAUDE.md — left it untouched."
    echo "  Installed the flow rules alongside it at:"
    echo "      $SIDE_FILE"
    echo
    echo "  To activate, add this line near the top of your ~/.claude/CLAUDE.md:"
    echo "      > See ./claude-code-model-switch.md for model-routing + safe-shipping rules."
    echo "  (Or copy the sections you want out of that file by hand.)"
  fi
  target_to_edit="$SIDE_FILE"
fi

if [ "$want_repo" -eq 1 ]; then
  repo_target="$CALLER_DIR/CLAUDE.md"
  if [ -f "$repo_target" ]; then
    echo
    echo "• A CLAUDE.md already exists in $CALLER_DIR — not overwriting it."
    echo "  Compare against templates/CLAUDE.repo.md if you want the per-repo rules."
  else
    cp templates/CLAUDE.repo.md "$repo_target"
    echo
    echo "✓ Dropped a per-repo template at $repo_target (edit its <PLACEHOLDER>s)."
  fi
fi

if [ "$nothing_installed" -eq 1 ]; then
  echo
  if [ "$want_repo" -eq 1 ]; then
    echo "✗ The GLOBAL rules were not installed — your existing files were left as they are."
    echo "  (The per-repo template above was written; only the global install was skipped.)"
  else
    echo "✗ Nothing was installed — your existing files were left as they are."
  fi
  echo "  Use --update (shown above) if you actually want to replace one."
  exit 3
fi

echo
echo "───────────────────────────────────────────────────────────────"
echo "REQUIRED — installing this file did NOT change your model."
echo "It sets policy, not your seat. Finish in Claude Code:"
echo "  1. /model   → select the seat this preset names"
echo "  2. /status  → confirm it took"
echo "  (Opus 5 presets need Claude Code 2.1.219+ — check: claude --version)"
echo "───────────────────────────────────────────────────────────────"
echo
if [ -n "$preset" ]; then
  echo "Two optional upgrades:"
  echo "  • list your production repos under 'Graduated repos' in the installed file"
  echo "  • add branch protection + CI on production repos (SETUP.md Step 5) — the real enforcement"
else
  echo "Next: open the file(s) above and replace every <PLACEHOLDER>:"
  echo "  • your seat / builder / cheap-reader / top-tier model versions"
  echo "  • your list of production repos (path, remote, target branch)"
  echo "Tip: prefer a pre-filled file? Re-run with --preset <name> (see presets/README.md):"
  list_presets | sed 's/^/  • /'
fi
echo "See MODEL_TIERS.md for how model roles work, and SETUP.md for the rest."
