#!/usr/bin/env bash
# Install a set of Claude Code skills into the user-level skills folder, then check prerequisites.
#
# The skills themselves are not part of this repo. Point the script at wherever your team keeps them:
#
#   SKILLS_SRC=/path/to/skills bash install.sh            # a local folder with one sub-folder per skill
#   SKILLS_REPO_URL=git@host:team/skills.git bash install.sh   # or a git repo (cloned to a temp dir)
#
# Optional environment variables:
#   SKILLS_REPO_REF   branch, tag or commit to check out from SKILLS_REPO_URL (default: the repo's default branch)
#   SKILLS_SUBDIR     folder inside the source that holds the skills (default: skills, falls back to the root)
#   SKILLS_MANIFEST   file listing the skill names to install, one per line (default: ./skills.manifest)
#   SKILLS_DEST       where to install (default: ~/.claude/skills); the first positional argument also works
#   MIN_PYTHON        minimum Python version, as major.minor (default: 3.11)
#   REQUIRED_TOOLS    space-separated commands to check for (default: "docker harbor claude git")
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
DEST="${1:-${SKILLS_DEST:-$HOME/.claude/skills}}"
MANIFEST="${SKILLS_MANIFEST:-$HERE/skills.manifest}"
MIN_PYTHON="${MIN_PYTHON:-3.11}"
REQUIRED_TOOLS="${REQUIRED_TOOLS:-docker harbor claude git}"

die() { echo "ERROR: $*" >&2; exit 1; }

# 1. Resolve the skill source -------------------------------------------------------------
TMP=""
cleanup() { if [ -n "$TMP" ]; then rm -rf "$TMP"; fi; }
trap cleanup EXIT

if [ -n "${SKILLS_SRC:-}" ]; then
  SRC="$SKILLS_SRC"
elif [ -n "${SKILLS_REPO_URL:-}" ]; then
  TMP="$(mktemp -d)"
  echo "cloning skills from SKILLS_REPO_URL ..."
  git clone --quiet --recurse-submodules "$SKILLS_REPO_URL" "$TMP/src"
  if [ -n "${SKILLS_REPO_REF:-}" ]; then
    git -C "$TMP/src" checkout --quiet "$SKILLS_REPO_REF"
    git -C "$TMP/src" submodule update --quiet --init --recursive
  fi
  echo "skills source at commit $(git -C "$TMP/src" rev-parse --short HEAD)"
  SRC="$TMP/src"
else
  die "set SKILLS_SRC (a local folder) or SKILLS_REPO_URL (a git repo). See README.md."
fi

if [ -d "$SRC/${SKILLS_SUBDIR:-skills}" ]; then SRC="$SRC/${SKILLS_SUBDIR:-skills}"; fi
[ -d "$SRC" ] || die "skill source folder not found: $SRC"

# 2. Read the manifest ----------------------------------------------------------------------
[ -f "$MANIFEST" ] || die "no manifest at $MANIFEST (copy skills.manifest.example to skills.manifest and edit it)"
SKILLS=()
while IFS= read -r line; do
  line="${line%%#*}"; line="$(echo "$line" | tr -d '[:space:]')"
  [ -n "$line" ] && SKILLS+=("$line")
done < "$MANIFEST"
[ "${#SKILLS[@]}" -gt 0 ] || die "manifest $MANIFEST lists no skills"

# 3. Copy each skill (replace, never merge, so a removed file does not linger) --------------
mkdir -p "$DEST"
missing=0
for s in "${SKILLS[@]}"; do
  if [ ! -f "$SRC/$s/SKILL.md" ]; then
    echo "MISSING  $s (no SKILL.md under the source)"; missing=$((missing + 1)); continue
  fi
  rm -rf "${DEST:?}/$s"
  cp -R "$SRC/$s" "$DEST/$s"
  # never carry a token file along with a skill
  find "$DEST/$s" \( -name '.env' -o -name '*.env' -o -name 'claude.env' \) -type f -delete
  echo "installed $s -> $DEST/$s"
done

# 4. Prerequisites (warn, do not fail: an annotator may only need some steps today) --------
python3 - "$MIN_PYTHON" <<'PY' || echo "WARNING: python3 is older than $MIN_PYTHON; install it before running the skills."
import sys
want = tuple(int(x) for x in sys.argv[1].split("."))
sys.exit(0 if sys.version_info[:len(want)] >= want else 1)
PY
for tool in $REQUIRED_TOOLS; do
  command -v "$tool" >/dev/null 2>&1 || echo "WARNING: '$tool' not found on PATH."
done

# 5. Token check (names only, never values) ---------------------------------------------------
bash "$HERE/check_token.sh" || true

[ "$missing" -eq 0 ] || die "$missing skill(s) in the manifest were not found in the source."
echo "Done. Restart Claude Code so it picks up the new skills."
