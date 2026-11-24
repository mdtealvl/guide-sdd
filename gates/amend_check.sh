#!/usr/bin/env sh
# amend_check - an amended clause needs a test (or a planned scenario) changed in the same unit.
#
# Coverage is per clause-ID. A unit that changes what an existing clause says keeps the ID, so the
# test that proved the old text still satisfies coverage_check. This gate reads the amendment from
# the diff instead of asking for a second ID:
#
#   amended  = a clause declared live at the branch point AND live now, whose text differs.
#              Text = the clause's block: its declaring line up to the next declaration or heading,
#              whitespace collapsed (a reflow is not an amendment), over every live spec shard
#              outside paths.archive. So the WORKING FORM of an amendment is to redeclare the
#              clause under its own ID in the working shard, with the full new text; the fold then
#              replaces the canonical block and the clause is still "amended" until the unit merges.
#   proven   = a file that carries the clause's tag (<testClauseTag><id>) was added or changed since
#              the branch point: a test file (default), or a Stage-4 plan shard (--plan).
#   excused  = a commit since the branch point holds a line "Wording-only: <id> [<id> ...]"
#              (the spec commit's message: the record that the edit changes no behaviour).
#
# An amended clause neither proven nor excused is listed as AMENDED. amendCheck.mode: warn (default;
# the list prints, exit 0) | strict (exit 1) | off.
#
# Branch point = --from <sha>, else merge-base(baseRef, HEAD) (origin/<baseRef> if the local branch
# is missing). HEAD on baseRef itself has no branch point: only uncommitted work is judged, and the
# gate says so; pass --from for a unit committed straight to the base branch. No branch point
# resolvable: warn skips, strict is exit 2. The granularity is the file: any change to a file carrying the tag counts, so
# red_check (the changed tests are red on the frozen tree) is the proof that the change is real.
#
# Exit 0 PASS, 1 FAIL, 2 config/usage error.
# Usage:  sh gates/amend_check.sh [--config gates/gates.config.json] [--plan] [--plan-glob <glob>]
#            [--from <sha>]

set -u

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
. "$HERE/_common.sh"

GATE=amend_check
require_jq "$GATE"
require_git "$GATE"

CFG="gates/gates.config.json"
PLAN=0
PLAN_GLOB=""
FROM=""
while [ $# -gt 0 ]; do
  case "$1" in
    --config) CFG="$2"; shift 2 ;;
    --config=*) CFG="${1#--config=}"; shift ;;
    --plan) PLAN=1; shift ;;
    --plan-glob) PLAN_GLOB="$2"; shift 2 ;;
    --plan-glob=*) PLAN_GLOB="${1#--plan-glob=}"; shift ;;
    --from) FROM="$2"; shift 2 ;;
    --from=*) FROM="${1#--from=}"; shift ;;
    *) CFG="$1"; shift ;;
  esac
done
[ -f "$CFG" ] || { echo "FAIL $GATE: cannot read config $CFG: no such file"; exit 2; }
CFG=$(CDPATH= cd -- "$(dirname -- "$CFG")" && pwd)/$(basename -- "$CFG")

MODE=$(read_cfg "$CFG" '.amendCheck.mode' 'warn')
case "$MODE" in
  off) echo "PASS $GATE: mode off."; exit 0 ;;
  warn|strict) ;;
  *) echo "FAIL $GATE: amendCheck.mode must be warn, strict or off (got '$MODE')"; exit 2 ;;
esac

TOP=$(git -C "$HERE" rev-parse --show-toplevel 2>/dev/null) || { echo "FAIL $GATE: not inside a git work tree"; exit 2; }
cd "$TOP" || exit 2

if [ "$PLAN" = 1 ]; then WHAT="test plan"; else WHAT="tests"; fi

# --- the branch point
BASEREF=$(read_cfg "$CFG" '.baseRef' 'main')
AUTO=0
if [ -z "$FROM" ]; then
  AUTO=1
  FROM=$(git merge-base "$BASEREF" HEAD 2>/dev/null) || FROM=$(git merge-base "origin/$BASEREF" HEAD 2>/dev/null) || FROM=""
  if [ -z "$FROM" ]; then
    if [ "$MODE" = warn ]; then echo "PASS $GATE: no branch point resolvable (baseRef '$BASEREF') - skipped"; exit 0; fi
    echo "FAIL $GATE: no merge-base of baseRef '$BASEREF' and HEAD - fetch the base branch or pass --from <sha>."; exit 2
  fi
fi
FROM=$(git rev-parse --verify --quiet "$FROM^{commit}" 2>/dev/null) || { echo "FAIL $GATE: --from does not resolve to a commit."; exit 2; }
F7=$(printf '%s' "$FROM" | cut -c1-7)
# HEAD on the base branch has no branch point: only uncommitted work is in the diff.
ON_BASE=""
if [ "$AUTO" = 1 ] && [ "$FROM" = "$(git rev-parse HEAD)" ]; then
  ON_BASE=" (HEAD is on $BASEREF: only uncommitted work is judged; pass --from <sha> for a unit committed there)"
fi

CLAUSE_RE=$(to_ere "$(read_cfg "$CFG" '.clauseIdRegex' '\b[A-Z]{2,}\.\d+\b')")
TAG_PREFIX=$(read_cfg "$CFG" '.testClauseTag' '@clause:')
SPEC_GLOB=$(read_cfg "$CFG" '.paths.spec' 'spec/**/*.body.md')

TMP=$(mktemp -d) || { echo "FAIL $GATE: cannot make a temp dir"; exit 2; }
trap 'rm -rf "$TMP"' EXIT

# --- what changed since the branch point (working tree, incl. untracked)
{ git -c core.quotepath=off diff --name-only --no-renames "$FROM" -- 2>/dev/null; git -c core.quotepath=off ls-files --others --exclude-standard 2>/dev/null; } \
  | tr -d '\r' | sed '/^$/d' | sort -u > "$TMP/changed"
grep -E "$(glob_to_regex "$SPEC_GLOB")" "$TMP/changed" | drop_archived "$CFG" > "$TMP/chspec" || true
if [ ! -s "$TMP/chspec" ]; then
  echo "PASS $GATE ($WHAT): no spec shard changed since $F7$ON_BASE."
  exit 0
fi

# clause_blocks <side> <files...> - side <TAB> D|R <TAB> clause-id <TAB> file <TAB> block text.
# A block runs from a declaring line (clause_decls) to the next declaring line or heading.
clause_blocks() {
  _side=$1; shift
  [ $# -gt 0 ] || return 0
  clause_decls "$CFG" "$@" > "$TMP/decl"
  awk -v side="$_side" -v decl="$TMP/decl" '
    BEGIN {
      while ((getline l < decl) > 0) {
        split(l, a, "\t"); k = a[3] SUBSEP a[4]
        ids[k] = (k in ids) ? ids[k] "\t" a[2] : a[2]; st[k] = a[1]
      }
      close(decl); cur = ""; txt = ""
    }
    function flush(   i, n, p) {
      if (cur != "") { n = split(cur, p, "\t"); for (i = 1; i <= n; i++) print side "\t" cst "\t" p[i] "\t" cfile "\t" txt }
      cur = ""; txt = ""
    }
    FNR == 1 { flush() }
    {
      line = $0; sub(/\r$/, "", line)
      k = FILENAME SUBSEP FNR
      if (k in ids) {
        # a wrapped clause can declare itself twice (the leading id, then its anchor): one block
        if (!(ids[k] == cur && cfile == FILENAME)) { flush(); cur = ids[k]; cst = st[k]; cfile = FILENAME }
      }
      else if (line ~ /^[ \t]*#+[ \t]/ || line ~ /<[hH][1-6][ \t>]/) { flush(); next }
      if (cur == "") next
      gsub(/[ \t]+/, " ", line); sub(/^ /, "", line); sub(/ $/, "", line)
      if (line != "") txt = (txt == "") ? line : txt " " line
    }
    END { flush() }' "$@"
}

# --- now: every live spec shard in the tree
NOW_FILES=$(expand_globs "$SPEC_GLOB" | drop_archived "$CFG")
# shellcheck disable=SC2086
clause_blocks N $NOW_FILES > "$TMP/now"
if [ ! -s "$TMP/now" ]; then
  echo "PASS $GATE ($WHAT): no clause declarations found (anchor, heading or definition line) - nothing to compare."
  exit 0
fi

# --- then: the unchanged shards as they are, plus the changed shards as they were at the branch point
awk -F'\t' 'NR == FNR { c[$0] = 1; next } !($4 in c) { print "F\t" $2 "\t" $3 "\t" $4 "\t" $5 }' "$TMP/chspec" "$TMP/now" > "$TMP/from"
mkdir -p "$TMP/was"
FROM_FILES=""
while IFS= read -r f; do
  [ -n "$f" ] || continue
  git cat-file -e "$FROM:$f" 2>/dev/null || continue
  mkdir -p "$TMP/was/$(dirname -- "$f")"
  git show "$FROM:$f" > "$TMP/was/$f" 2>/dev/null || continue
  FROM_FILES="$FROM_FILES $TMP/was/$f"
done < "$TMP/chspec"
# shellcheck disable=SC2086
[ -n "$FROM_FILES" ] && clause_blocks F $FROM_FILES >> "$TMP/from"

# --- amended: live then and now, and the set of block texts differs
cat "$TMP/from" "$TMP/now" | awk -F'\t' '
  $1 == "F" && $2 == "D" { liveF[$3] = 1; k = $3 SUBSEP $5; if (!(k in sf)) { sf[k] = 1; cf[$3]++ } }
  $1 == "N" && $2 == "R" { retN[$3] = 1 }
  $1 == "N" && $2 == "D" { liveN[$3] = 1; k = $3 SUBSEP $5; if (!(k in sn)) { sn[k] = 1; cn[$3]++ } }
  END {
    for (k in sn) if (!(k in sf)) { split(k, p, SUBSEP); diff[p[1]] = 1 }
    for (id in liveN) {
      if ((id in retN) || !(id in liveF)) continue
      if ((id in diff) || cn[id] != cf[id]) print id
    }
  }' | sort -u > "$TMP/amended"
N_AM=$(grep -c . "$TMP/amended" || true)
if [ "$N_AM" -eq 0 ]; then
  echo "PASS $GATE ($WHAT): no clause amended since $F7."
  exit 0
fi

# --- excused: "Wording-only: <ids>" in a commit message since the branch point
git log --format=%B "$FROM..HEAD" 2>/dev/null | tr -d '\r' | grep -iE '^[[:space:]]*wording-only:' \
  | grep -oE "$CLAUSE_RE" | sort -u > "$TMP/wording" || true

# --- proven: a changed file among the tag files carries the clause tag
if [ "$PLAN" = 1 ]; then
  if [ -z "$PLAN_GLOB" ]; then PLAN_GLOB=$(read_cfg "$CFG" '.paths.plan' ''); fi
  if [ -z "$PLAN_GLOB" ]; then
    _last="${SPEC_GLOB##*/}"
    case "$_last" in
      '**'*) PLAN_GLOB='spec/**/*plan*.body.md' ;;
      '*'?*) PLAN_GLOB="${SPEC_GLOB%"$_last"}*plan$_last" ;;
      *) PLAN_GLOB='spec/**/*plan*.body.md' ;;
    esac
  fi
  TAG_FILES=$(expand_globs "$PLAN_GLOB")
else
  TEST_GLOBS=$(cfg_list "$CFG" '.testGlobs')
  [ -n "$TEST_GLOBS" ] || TEST_GLOBS=$(read_cfg "$CFG" '.paths.tests' 'tests/**')
  # shellcheck disable=SC2086
  set -- $TEST_GLOBS
  TAG_FILES=$(expand_globs "$@")
  EXCL_GLOBS=$(jq -r '(.testTagExcludeGlobs // ["**/*.md","**/*.txt"]) | if type=="array" then .[] else . end' "$CFG" 2>/dev/null | tr -d '\r')
  EXCL_ALT=$(printf '%s\n' "$EXCL_GLOBS" | sed '/^$/d' | while IFS= read -r g; do glob_to_regex "$g"; done | paste -sd '|' -)
  if [ -n "$EXCL_ALT" ] && [ -n "$TAG_FILES" ]; then
    TAG_FILES=$(printf '%s\n' "$TAG_FILES" | grep -v -E "$EXCL_ALT" || true)
  fi
fi
TAG_ESC=$(printf '%s' "$TAG_PREFIX" | sed 's/[.[\\*^$()+?{}|]/\\&/g')
printf '%s\n' "$TAG_FILES" | sed '/^$/d' | grep -x -F -f "$TMP/changed" | while IFS= read -r f; do
  grep -oE "${TAG_ESC}[[:space:]]*(${CLAUSE_RE})" "$f" 2>/dev/null | grep -oE "$CLAUSE_RE"
done | sort -u > "$TMP/proven"

# amended minus excused minus proven
awk 'FILENAME == ARGV[1] || FILENAME == ARGV[2] { skip[$0] = 1; next } !($0 in skip)' "$TMP/wording" "$TMP/proven" "$TMP/amended" > "$TMP/need"
N_WORD=$(awk 'NR == FNR { w[$0] = 1; next } ($0 in w)' "$TMP/wording" "$TMP/amended" | grep -c . || true)
N_NEED=$(grep -c . "$TMP/need" || true)
WORD_NOTE=""
[ "$N_WORD" -gt 0 ] && WORD_NOTE="; $N_WORD wording-only"

if [ "$N_NEED" -eq 0 ]; then
  echo "PASS $GATE ($WHAT): $N_AM amended clause(s) since $F7, none unproven$WORD_NOTE."
  exit 0
fi

if [ "$MODE" = strict ]; then HEAD_WORD=FAIL; else HEAD_WORD=WARN; fi
echo "$HEAD_WORD $GATE ($WHAT): $N_NEED of $N_AM amended clause(s) since $F7 have no changed file tagging them$WORD_NOTE - change the test for the new text, or record 'Wording-only: <ids>' in the spec commit message."
join_comma() { awk 'NR==1{printf "%s",$0; next}{printf ", %s",$0}'; }
while IFS= read -r cid; do
  [ -n "$cid" ] || continue
  WHERE=$(awk -F'\t' -v c="$cid" '$2 == "D" && $3 == c { print $4 }' "$TMP/now" | sort -u | join_comma)
  echo "  AMENDED $cid  (declared in $WHERE; no changed file carries $TAG_PREFIX$cid)"
done < "$TMP/need"
if [ "$MODE" = strict ]; then exit 1; fi
echo "PASS $GATE ($WHAT): mode warn - $N_NEED amended clause(s) unproven (amendCheck.mode strict fails)."
exit 0
