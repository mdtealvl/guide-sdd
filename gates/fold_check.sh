#!/usr/bin/env bash
# fold_check — the fold is committed by itself, names a resolving unit, and puts no provenance in the spec.
#
# Generic, MODE-BLIND gate (Mode A external tracker and Mode B on-disk backlog alike). Enforces
# invariant 7: at ship the unit folds into the canonical spec as terse current-state text; the spec
# change is committed by itself, and its message names the unit and says why. Provenance lives in
# git (log / blame on the shard) and on the changelog item, never in the spec text.
#
# Every non-merge commit in <base>..HEAD that changes a live spec shard (paths.spec minus
# paths.archive) is judged. It FAILs when:
#   MIXED        it also changes a file outside the spec home - paths.spec, paths.archive,
#                structureGlobs, buildPlan.glob, foldCheck.backlogRoot, foldCheck.allowGlobs (default
#                spec/index.html, the compiled view). Code, tests and config ride in their own commits.
#   NO-UNIT      its message names no unit-id (unitIdRegex).
#   UNRESOLVED   it names unit-ids, but none resolves.
#   PROVENANCE   a line it adds to a shard carries a pin "per <unit-id>, YYYY-MM-DD". History goes in
#                the commit message; a pin already in the spec is stripped when its clause changes.
# The run also FAILs on UNCOMMITTED live spec shards (modified or untracked): commit the fold first.
#
# Resolution of a <unit-id>:
#   * Mode B (default): under foldCheck.backlogRoot, a file or dir named <unit-id>*, or a
#     heading / anchor (id=, name=, {#..}) naming the unit inside any file. backlogRoot may
#     also name a single backlog file (one heading per item).
#   * Mode A: if foldCheck.resolveCmd is set ({unit} substituted) it is run; exit 0 = resolves.
#   * Neither a resolver nor backlogRoot on disk -> "syntactically valid unit-id" + a NOTE.
# One resolving unit-id in the message is enough (a message may also name SHA-256 or UTF-8).
#
# FAIL CLOSED: no git, or a base that does not resolve, is exit 2. Exit 0 PASS, 1 FAIL, 2 config/usage.
#
# --strict: when a resolver IS configured (foldCheck.resolveCmd) but ERRORS or returns non-zero,
# treat the unit as UNRESOLVED instead of degrading to "syntactic unit-id + NOTE". CI MUST run with
# --strict so an offline/broken resolver cannot fail open.
#
# Usage:  sh gates/fold_check.sh [--config gates/gates.config.json] [--base <ref>] [--strict]

set -u

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
. "$HERE/_common.sh"

GATE=fold_check
require_jq "$GATE"

CFG="gates/gates.config.json"
BASE=""
STRICT=0
while [ $# -gt 0 ]; do
  case "$1" in
    --config) CFG="$2"; shift 2 ;;
    --config=*) CFG="${1#--config=}"; shift ;;
    --base) BASE="$2"; shift 2 ;;
    --base=*) BASE="${1#--base=}"; shift ;;
    --strict) STRICT=1; shift ;;
    *) BASE="$1"; shift ;;
  esac
done

[ -f "$CFG" ] || { echo "FAIL $GATE: cannot read config $CFG: no such file"; exit 2; }
[ -n "$BASE" ] || BASE=$(read_cfg "$CFG" '.baseRef' 'main')

command -v git >/dev/null 2>&1 || { echo "FAIL $GATE: git unavailable - the fold is judged by its commits."; exit 2; }
git rev-parse --verify --quiet "$BASE^{commit}" >/dev/null 2>&1 || {
  echo "FAIL $GATE: baseRef '$BASE' does not resolve - set baseRef to the ship base."
  exit 2
}

TMP=$(mktemp -d 2>/dev/null || mktemp -d -t fold_check)
trap 'rm -rf "$TMP"' EXIT

# Live spec shards: paths.spec minus paths.archive.
SPEC_GLOBS=$(cfg_list "$CFG" '.paths.spec'); [ -n "$SPEC_GLOBS" ] || SPEC_GLOBS='spec/**/*.body.md'
SPEC_ALT=$(printf '%s\n' "$SPEC_GLOBS" | while IFS= read -r g; do glob_to_regex "$g"; done | paste -sd '|' -)
live_spec() { grep -E "$SPEC_ALT" | drop_archived "$CFG"; }

# The spec home: what a fold commit may touch.
ARC=$(cfg_list "$CFG" '.paths.archive'); [ -n "$ARC" ] || ARC='spec/archive/**'
STRUCT=$(cfg_list "$CFG" '.structureGlobs'); [ -n "$STRUCT" ] || STRUCT='**/*.structure.body.md'
BUILDPLAN=$(read_cfg "$CFG" '.buildPlan.glob' '**/*.buildplan.md')
if jq -e '.foldCheck | has("allowGlobs")' "$CFG" >/dev/null 2>&1; then ALLOW=$(cfg_list "$CFG" '.foldCheck.allowGlobs'); else ALLOW='spec/index.html'; fi
BACKLOG_ROOT=$(read_cfg "$CFG" '.foldCheck.backlogRoot' 'backlog')
HOME_ALT=$(printf '%s\n' "$SPEC_GLOBS" "$ARC" "$STRUCT" "$BUILDPLAN" "$ALLOW" "$BACKLOG_ROOT" "$BACKLOG_ROOT/**" \
  | sed '/^$/d' | while IFS= read -r g; do glob_to_regex "$g"; done | paste -sd '|' -)

UNIT_RE=$(to_ere "$(read_cfg "$CFG" '.unitIdRegex' '\b[A-Z]+-\d+\b')")
PIN_RE="per[[:space:]]+(${UNIT_RE})[[:space:]]*,[[:space:]]*[0-9]{4}-[0-9]{2}-[0-9]{2}"
RESOLVE_CMD=$(read_cfg "$CFG" '.foldCheck.resolveCmd' '')

# names_unit <unit> <path>: some file at/under <path> has a heading or anchor naming <unit>.
names_unit() {
  find "$2" -type f -exec awk -v u="$1" -v SQ="'" '
    function hasword(s,   off, p, b, a) {
      off = 0
      while ((p = index(substr(s, off + 1), u)) > 0) {
        p += off; b = (p > 1) ? substr(s, p - 1, 1) : ""; a = substr(s, p + length(u), 1)
        if (b !~ /[A-Za-z0-9_]/ && a !~ /[A-Za-z0-9_]/) return 1
        off = p
      }
      return 0
    }
    (/^[ \t]*#+[ \t]/ && hasword($0)) ||
    index($0, "id=\"" u "\"") || index($0, "id=" SQ u SQ) ||
    index($0, "name=\"" u "\"") || index($0, "name=" SQ u SQ) ||
    index($0, "{#" u "}") { print "HIT"; exit }' {} + 2>/dev/null | grep -q HIT
}

# resolve_unit <unit>: prints nothing when it resolves, else the reason; NOTE lines go to $TMP/notes.
# Results are cached in $TMP/res.<unit> so each unit resolves (and NOTEs) once.
resolve_unit() {
  if [ -f "$TMP/res.$1" ]; then cat "$TMP/res.$1"; return; fi
  _why=""
  if [ -n "$RESOLVE_CMD" ]; then
    _cmd=$(printf '%s' "$RESOLVE_CMD" | sed "s/{unit}/$1/g")
    if sh -c "$_cmd" >/dev/null 2>&1; then :
    elif [ "$STRICT" = 1 ]; then _why="resolveCmd did not resolve it (strict)"
    else echo "NOTE $GATE: resolveCmd failed for $1 - accepting the syntactic unit-id." >> "$TMP/notes"
    fi
  elif [ -d "$BACKLOG_ROOT" ]; then
    ls -d "$BACKLOG_ROOT/$1"* >/dev/null 2>&1 || names_unit "$1" "$BACKLOG_ROOT" \
      || _why="no $BACKLOG_ROOT/$1* file and no heading or anchor naming it under $BACKLOG_ROOT/"
  elif [ -f "$BACKLOG_ROOT" ]; then
    names_unit "$1" "$BACKLOG_ROOT" || _why="no heading or anchor naming it in $BACKLOG_ROOT"
  else
    echo "NOTE $GATE: no resolver and no $BACKLOG_ROOT/ - accepting the syntactic unit-id $1." >> "$TMP/notes"
  fi
  printf '%s' "$_why" > "$TMP/res.$1"
  printf '%s' "$_why"
}

: > "$TMP/notes"; : > "$TMP/fails"
N_SPEC=0
git -c core.quotePath=false rev-list --no-merges --reverse "$BASE..HEAD" > "$TMP/commits"
while IFS= read -r C; do
  [ -n "$C" ] || continue
  git -c core.quotePath=false diff-tree --root --no-commit-id --name-only -r --no-renames "$C" | sed '/^$/d' > "$TMP/files"
  live_spec < "$TMP/files" > "$TMP/live"
  [ -s "$TMP/live" ] || continue
  N_SPEC=$((N_SPEC + 1))
  SHORT=$(git rev-parse --short=12 "$C")
  # MIXED: anything outside the spec home.
  OTHER=$(grep -v -E "$HOME_ALT" "$TMP/files" | awk 'NR==1{printf "%s",$0; next}{printf ", %s",$0}')
  [ -n "$OTHER" ] && echo "  MIXED $SHORT: also changes $OTHER - commit the spec change by itself" >> "$TMP/fails"
  # NO-UNIT / UNRESOLVED: one named unit-id must resolve.
  UNITS=$(git log -1 --format=%B "$C" | tr -d '\r' | grep -oE "$UNIT_RE" | sort -u)
  if [ -z "$UNITS" ]; then
    echo "  NO-UNIT $SHORT: the message names no unit-id - name the item and say why" >> "$TMP/fails"
  else
    OK=0; WHYS=""
    for U in $UNITS; do
      W=$(resolve_unit "$U")
      if [ -z "$W" ]; then OK=1; break; fi
      WHYS="$WHYS$U ($W); "
    done
    [ "$OK" = 1 ] || echo "  UNRESOLVED $SHORT: ${WHYS%; }" >> "$TMP/fails"
  fi
  # PROVENANCE: an added shard line carrying a pin.
  # shellcheck disable=SC2046
  git -c core.quotePath=false diff-tree --root -p -U0 --no-color --no-ext-diff --no-renames --src-prefix=a/ --dst-prefix=b/ "$C" -- $(cat "$TMP/live") \
    | awk '/^\+\+\+ / { f = substr($0, 5); sub(/^b\//, "", f); next } /^\+/ { print f "\t" substr($0, 2) }' \
    | tr -d '\r' | grep -E "$PIN_RE" | cut -f1 | sort -u | while IFS= read -r F; do
      echo "  PROVENANCE $SHORT: $F adds a provenance pin - history goes in the commit message, not the spec"
    done >> "$TMP/fails"
done < "$TMP/commits"

# UNCOMMITTED: live spec shards modified or untracked in the working tree.
{ git -c core.quotePath=false diff --name-only HEAD -- . 2>/dev/null; git -c core.quotePath=false ls-files --others --exclude-standard 2>/dev/null; } \
  | sed '/^$/d' | live_spec | sort -u | while IFS= read -r F; do
    echo "  UNCOMMITTED $F - commit the fold by itself before the gate runs"
  done >> "$TMP/fails"

cat "$TMP/notes"
N_FAIL=$(grep -c . "$TMP/fails" || true)
if [ "$N_FAIL" -eq 0 ]; then
  if [ "$N_SPEC" -eq 0 ]; then echo "PASS $GATE: no spec commit since $BASE."
  else echo "PASS $GATE: $N_SPEC spec commit(s) since $BASE, each by itself, naming a resolving unit, no provenance in the spec."; fi
  exit 0
fi
echo "FAIL $GATE: $N_FAIL problem(s) in the spec commits since $BASE."
cat "$TMP/fails"
exit 1
