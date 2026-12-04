#!/usr/bin/env sh
# GUIDE SDD persona guard - four passes, one script (the TEA write-time-control shape):
#   --pre  (PreToolUse; default)  engineer: deny Edit/Write/MultiEdit/NotebookEdit to any testGlobs path,
#                                 to any structureGlobs path (the PM-approved member-level diagram; a
#                                 deviation is [NEEDS-PO:structure], never an edit), to the gate directory
#                                 (config + scripts) and to the .persona/.frozen markers;
#                                 FAIL CLOSED (deny) when the gate config cannot be read.
#                                 qa: deny Read/Grep/Glob whose path is under paths.code - QA is blind to the
#                                 implementation (invariant 3); it reads spec + tests only. paths.code is a
#                                 string or an array of globs; every one applies (PG.3).
#                                 qa (PG.3b): qa may read files matching testGlobs, and directories under a
#                                 "<dir>/**" testGlob, inside paths.code; ".." segments denied. When tests live
#                                 inside paths.code (paths.code src/**, testGlobs src/Tests/**), that same deny
#                                 is lifted for a path that matches a testGlob, or that sits at/under the
#                                 literal directory of a testGlob of the exact form "<dir>/**" (src/Tests itself,
#                                 not just files under it) - QA may still read its own tests. A narrower testGlob
#                                 (src/**/*.test, src/*.test) grants no directory-wide carve-out - only a full
#                                 file match does; an ancestor dir of the testGlob prefix (src) is not under it,
#                                 so it stays denied. Any `..` path segment in a qa path is denied (before either carve-out), wherever
#                                 it starts, so neither "Tests/../Core/X.cs" nor "tests/../src/x" gets through.
#                                 qa + Grep/Glob (PG.3c): judged by what the search reaches - its root (no path =
#                                 the project root) joined with the Glob pattern or Grep glob (a pattern with no
#                                 "/" matches at any depth; a Grep glob is split on blanks and commas, "!" = all). At/under a paths.code directory, or above it with "**" or
#                                 more segments than that directory, is denied unless confined to tests (the
#                                 pattern, read as a path, matches a testGlob, or it sits under a "<dir>/**"
#                                 testGlob; braces get neither). A paths.code glob with no literal directory
#                                 (**/*.cs) is compared by its last segment. A heuristic on root + pattern; a Grep
#                                 on a file is a read of it.
#                                 qa + Bash (PG.4): deny when a command token lies under the literal directory
#                                 prefix of any paths.code glob (before its first wildcard; compared by whole
#                                 segment, / and \ alike: src/** trips src/x and src\x, not src2/x), unless
#                                 that token matches a testGlob. A heuristic tripwire on path tokens only.
#                                 agent_type engineer + Bash (PG.5): snapshot the dirty test/structure/gate set
#                                 (the sweep's own path computation, plus a git hash-object per dirty path) to
#                                 sdd/.persona-state/<session_id>/<agent_id>.
#   --post (PostToolUse and       engineer: sweep the working tree after Bash, Edit, Write, MultiEdit and
#    PostToolUseFailure)          NotebookEdit (the hooks.json matchers; Bash covers heredocs, sed -i, mv, git
#                                 checkout): a test path, structure shard or gate file that differs from the
#                                 frozen base (gates/.frozen) or is dirty/untracked -> exit 2 naming the paths
#                                 and the revert command. The write already happened; the sweep makes it loud.
#                                 agent_type engineer (PG.5): only after Bash, and only the paths new or
#                                 changed since that agent's --pre snapshot; no snapshot = empty baseline, so
#                                 every dirty path fails (PG.5a); no sweep after a non-Bash tool (PG.5b).
#                                 PG.5d: a failed Bash call fires PostToolUseFailure, not PostToolUse, so --post
#                                 is registered on both; --post only reads the snapshot, so running it twice
#                                 gives the same verdict. --pre never compares against the previous snapshot.
#                                 Race caveat: a concurrent writer (another agent, the orchestrator) touching a
#                                 test path during the engineer's Bash call is attributed to the engineer and
#                                 fails loud. A Bash call that fires neither post event (e.g. interrupted) is
#                                 not swept, and its writes join the next --pre baseline: test_edit_ban is the
#                                 backstop.
#   --stop (Stop)                 engineer: the same sweep at turn end - catches a codegen script that wrote
#                                 files it never named. Skipped when stop_hook_active is set (no loops), and
#                                 for an agent_type persona (PG.5c; each of its Bash calls is swept at its own
#                                 post event, PG.5d).
#   --session-end (SessionEnd)    remove this session's marker: a persona is per dispatch, per session, and
#                                 must not outlive the session that set it (see "stale marker"); also remove
#                                 sdd/.persona-state/<session_id>/ (PG.8).
# sdd/.persona-state/ holds per-agent snapshots (<agent_id>, <agent_id>.hash) and must be gitignored (the
# installer adds the rule); otherwise the snapshot files show up as untracked files in git status.
# Nested repos (PG.6): git status does not look inside an embedded repo. For a testGlob whose first segment
# is a directory with its own .git, every sweep (whole-tree and PG.5) also runs git -C <dir> status on the
# rest of the glob's literal prefix and prefixes the paths with <dir>/.
# Persona source, first match wins (PG.1): (a) hook input agent_type qa / engineer, or qa-* / engineer-* -
# no marker is read or stamped; (b) env SDD_PERSONA; (c) line 1 of the marker file sdd/.persona (written by
# the sdd-persona skill). Any other agent_type (general-purpose, Explore, ...) falls through to (b)/(c).
# Anything but engineer / qa allows everything; with no persona every pass exits 0 (PG.2).
# Stale marker (2026-09-17): the hook input carries session_id (shared by a session's sub-agents). The first
# pass that sees an unstamped marker appends "session=<id>"; a pass whose session_id differs treats the
# marker as another session's - dead, or live on a shared checkout - and IGNORES it (allow, note on stderr),
# never obeys or deletes it. Before this, an engineer marker left by a crashed session blocked edits and
# ran the sweep on every tool call of every later session.
# Root (PG.10): the checkout holding the hook input's cwd (nearest ancestor with .git and a gate config),
# so a sub-agent in its own worktree is guarded and swept against that worktree's markers, .frozen and
# tree; else CLAUDE_PROJECT_DIR, else the git top-level, else $PWD.
# Cost (2026-09-17): builtins only - no sed/grep/awk. Two exceptions fork: $(git rev-parse) for the root,
# only when neither cwd nor CLAUDE_PROJECT_DIR gives one, and the sweep's one pipe (git output into a reading subshell). The
# only processes are git (sweep, snapshot), rm (session end) and one mkdir per session for the PG.5 state
# dir. On a Windows box where every fork costs ~80 ms and every exec ~200 ms the old script spent ~5 s per
# PreToolUse and >10 min per sweep of a tree with ~500 untracked files. stdin is read with builtins before
# the no-persona exit (agent_type lives there), so that exit spawns no process (PG.9). POSIX sh (dash + Git
# Bash), no bashisms.
# Exit 0 = allow · exit 2 = deny (message on stderr goes back to the agent; it names the persona source:
# agent_type=..., SDD_PERSONA=... or the marker).
# Paths are normalized before every compare: slashes, "./" and "/./" segments, the \?\ and \.\ prefixes.
# Known limits (accepted): path compares are case-sensitive even on a case-insensitive filesystem, and ".."
# segments are not resolved, so Tests/a.test or src/../tests/a.test can slip past the engineer --pre checks
# (a qa path is denied on any ".." segment, PG.3b).
# Tripwire, not proof: the Stage-7 gate test_edit_ban is the proof (it diffs the QA-frozen SHA).

mode=pre
case "${1:-}" in --post) mode=post ;; --stop) mode=stop ;; --session-end) mode=session-end ;; esac
nl='
'

# --- builtin helpers -------------------------------------------------------------------------------
fs() { # $1 -> R: backslashes to slashes, runs of slashes squeezed
  R=""; fs_s=$1
  while case $fs_s in *\\*) true ;; *) false ;; esac; do R="$R${fs_s%%\\*}/"; fs_s=${fs_s#*\\}; done
  R="$R$fs_s"
  while case $R in *//*) true ;; *) false ;; esac; do R="${R%%//*}/${R#*//}"; done
}
trim() { # $1 -> T: strip leading/trailing blanks and CR
  T=$1
  while case $T in [[:space:]]*) true ;; *) false ;; esac; do T=${T#?}; done
  while case $T in *[[:space:]]) true ;; *) false ;; esac; do T=${T%?}; done
}
jstr() { # $1 key -> J: the first "key": "string" in the hook input ("" if absent)
  J=""
  case $in in *"\"$1\":"*) ;; *) return 0 ;; esac
  J=${in#*"\"$1\":"}
  while case $J in [[:space:]]*) true ;; *) false ;; esac; do J=${J#?}; done
  case $J in \"*) J=${J#\"}; J=${J%%\"*} ;; *) J="" ;; esac
}
gmatch() { # <path> <glob> -> 0 when the glob matches the whole path: ** spans directories, * and ? do not
  case $2 in
    '')     [ -z "$1" ] ;;
    '**')   return 0 ;;
    '**/'*) gmatch "$1" "${2#\*\*/}" && return 0
            case $1 in */*) gmatch "${1#*/}" "$2" ;; *) return 1 ;; esac ;;
    */*)    case $1 in */*) ;; *) return 1 ;; esac
            case ${1%%/*} in ${2%%/*}) gmatch "${1#*/}" "${2#*/}" ;; *) return 1 ;; esac ;;
    *)      case $1 in */*) return 1 ;; esac
            case $1 in $2) return 0 ;; *) return 1 ;; esac ;;
  esac
}
coarse() { # $1 glob -> C: a case pattern that over-matches it (** and **/ become *) - the cheap prefilter
  C=$1
  while case $C in *\*\*/*) true ;; *) false ;; esac; do C="${C%%\*\*/*}*${C#*\*\*/}"; done
  while case $C in *\*\**) true ;; *) false ;; esac; do C="${C%%\*\**}*${C#*\*\*}"; done
}
first_match() { # <path> <globs-nl> <coarse-nl> -> HIT: the first glob matching the path ("" if none)
  HIT=""; fm_l=$2; fm_c=$3
  while [ -n "$fm_l" ]; do
    fm_g=${fm_l%%"$nl"*}; fm_l=${fm_l#*"$nl"}
    C=${fm_c%%"$nl"*}; fm_c=${fm_c#*"$nl"}
    [ -n "$fm_g" ] || continue
    case $1 in $C) if gmatch "$1" "$fm_g"; then HIT=$fm_g; return 0; fi ;; esac
  done
  return 1
}
arr() { # $1 key -> A: the strings of the JSON array "key": [ ... ] in the gate config, one per line;
        # AC: their coarse patterns in the same order
  A=""; AC=""
  case $cfgtxt in *"\"$1\":"*) ;; *) return 0 ;; esac
  a_x=${cfgtxt#*"\"$1\":"}
  while case $a_x in [[:space:]]*) true ;; *) false ;; esac; do a_x=${a_x#?}; done
  case $a_x in \[*) ;; *) return 0 ;; esac
  a_x=${a_x#\[}; a_x=${a_x%%\]*}
  while :; do
    a_e=${a_x%%,*}
    trim "$a_e"; a_e=${T#\"}; a_e=${a_e%\"}
    [ -n "$a_e" ] && { coarse "$a_e"; A="$A$a_e$nl"; AC="$AC$C$nl"; }
    case $a_x in *,*) a_x=${a_x#*,} ;; *) break ;; esac
  done
}

# --- input + root + marker (PG.1: agent_type is in stdin, so stdin is read before the no-persona exit) --
in=""; while IFS= read -r l || [ -n "$l" ]; do in="$in$l"; done
# PG.10: the root is the checkout the agent works in - the nearest ancestor of the input's cwd holding
# both .git and a gate config. A sub-agent in its own worktree has the session's CLAUDE_PROJECT_DIR, so
# that comes second; a nested test repo (PG.6) has no gate config, so the walk passes over it.
root=""
jstr cwd
if [ -n "$J" ]; then
  fs "$J"; c_d=${R%/}
  while [ -n "$c_d" ]; do
    if [ -e "$c_d/.git" ] && { [ -f "$c_d/sdd/gates/gates.config.json" ] || [ -f "$c_d/gates/gates.config.json" ]; }; then
      root=$c_d; break
    fi
    case $c_d in */*) c_d=${c_d%/*} ;; *) c_d="" ;; esac
  done
fi
[ -n "$root" ] || root=${CLAUDE_PROJECT_DIR:-}
[ -n "$root" ] || root=$(git rev-parse --show-toplevel 2>/dev/null)
[ -n "$root" ] || root=$PWD
fs "$root"; root=${R%/}
case $root in /[A-Za-z]/*) r_d=${root#/}; r_d=${r_d%%/*}; root="$r_d:${root#/?}" ;; esac   # MSYS /c/x -> c:/x
marker=""
for m in "$root/sdd/.persona" "$root/.persona"; do
  if [ -f "$m" ]; then marker=$m; break; fi
done

jstr tool_name; tool=$J
jstr session_id; sid=$J
jstr agent_type; at=$J; apersona=""
case $J in qa|qa-*) apersona=qa ;; engineer|engineer-*) apersona=engineer ;; esac   # PG.1a
sdir="$root/sdd/.persona-state/${sid:-_}"   # PG.5 snapshots, per session

if [ "$mode" != session-end ] && [ -z "$apersona" ] && [ -z "${SDD_PERSONA:-}" ] && [ -z "$marker" ]; then
  exit 0   # PG.2
fi

persona=${SDD_PERSONA:-}; first=""; stamped=""; unterminated=0
if [ -n "$marker" ] && { [ -z "$apersona" ] || [ "$mode" = session-end ]; }; then
  n=0
  while IFS= read -r l || { [ -n "$l" ] && unterminated=1; }; do
    n=$((n+1)); [ $n = 1 ] && first=$l
    case $l in session=*) [ -n "$stamped" ] || stamped=${l#session=} ;; esac
  done < "$marker"
  trim "$first"; first=$T; trim "$stamped"; stamped=$T
fi

if [ "$mode" = session-end ]; then
  # remove our own (or an unstamped) marker; never another live session's
  if [ -n "$marker" ] && { [ -z "$stamped" ] || [ "$stamped" = "$sid" ]; }; then rm -f "$marker"; fi
  if [ -d "$sdir" ]; then rm -rf "$sdir"; fi   # PG.8
  exit 0
fi

if [ -n "$apersona" ]; then persona=$apersona; else [ -n "$persona" ] || persona=$first; fi
case "$persona" in engineer|qa) ;; *) exit 0 ;; esac
if [ -n "$apersona" ]; then psrc="agent_type=$at"   # the persona source, named in every deny message
elif [ -n "${SDD_PERSONA:-}" ]; then psrc="SDD_PERSONA=$persona"
else psrc="marker ${marker#"$root"/}=$persona"; fi
if [ -z "$apersona" ] && [ -z "${SDD_PERSONA:-}" ] && [ -n "$sid" ]; then
  # marker-sourced persona - session stamp: adopt on first sight; a marker stamped by another session is
  # ignored, not obeyed (stale after a crash, or another live session on a shared checkout - use
  # SDD_PERSONA or a worktree for that)
  if [ -z "$stamped" ]; then
    [ $unterminated = 0 ] || printf '\n' >> "$marker"
    printf 'session=%s\n' "$sid" >> "$marker"
  elif [ "$stamped" != "$sid" ]; then
    echo "GUIDE SDD persona guard: ignoring '$persona' marker stamped by session $stamped (this session is $sid). Re-run /sdd-persona at the next dispatch." >&2
    exit 0
  fi
fi

if [ "$mode" = stop ]; then
  case "$in" in *'"stop_hook_active":'*true*) exit 0 ;; esac
fi

# --- config: testGlobs, structureGlobs, paths.code, gate dir --------------------------------------
cfg=""
for c in "$root/sdd/gates/gates.config.json" "$root/gates/gates.config.json"; do
  if [ -f "$c" ]; then cfg=$c; break; fi
done
if [ -z "$cfg" ]; then
  if [ "$persona" = engineer ] && [ "$mode" = pre ]; then
    case "$tool" in Edit|Write|MultiEdit|NotebookEdit)
      echo "GUIDE SDD persona guard: $psrc but gates.config.json was not found under $root - refusing edits (fail closed). Run INIT section 5 or clear the persona." >&2
      exit 2 ;;
    esac
  fi
  exit 0
fi
gd=${cfg%/*}; gd=${gd#"$root"/}
cfgtxt=""; while IFS= read -r l || [ -n "$l" ]; do cfgtxt="$cfgtxt$l"; done < "$cfg"
arr testGlobs; globs=$A; cglobs=$AC
arr structureGlobs; sglobs=$A; csglobs=$AC
codes=""; ccodes=""   # PG.3: paths.code is a string or an array of globs -> one per line
case $cfgtxt in *'"paths":'*)
  p_x=${cfgtxt#*'"paths":'}; p_x=${p_x%%\}*}
  case $p_x in *'"code":'*)
    p_s=${p_x#*'"code":'}
    while case $p_s in [[:space:]]*) true ;; *) false ;; esac; do p_s=${p_s#?}; done
    case $p_s in
      \"*) p_s=${p_s#\"}; p_s=${p_s%%\"*}
           if [ -n "$p_s" ]; then coarse "$p_s"; codes="$p_s$nl"; ccodes="$C$nl"; fi ;;
      \[*) c_sv=$cfgtxt; cfgtxt=$p_x; arr code; codes=$A; ccodes=$AC; cfgtxt=$c_sv ;;
    esac ;;
  esac ;;
esac

relpath() { # $1 absolute or relative tool path -> REL: root-relative, forward slashes
  fs "$1"; rp=$R
  case $rp in /?/[A-Za-z]:*) rp=${rp#/?/} ;; esac   # Windows \\?\C:\x and \\.\C:\x -> C:/x (issue #5)
  case $rp in /[A-Za-z]/*) rp_d=${rp#/}; rp_d=${rp_d%%/*}; rp="$rp_d:${rp#/?}" ;; esac   # MSYS /c/x -> c:/x
  case $rp in
    "$root"/*) REL=${rp#"$root"/} ;;
    "$root"|"$root"/) REL="" ;;
    *) REL=$rp
       case $root in [A-Za-z]:*)   # same path, drive letter differs only in case
         r2=${root#?}
         case ${rp#?} in "$r2"/*) REL=${rp#?}; REL=${REL#"$r2"/} ;; esac ;;
       esac ;;
  esac
  # "." segments: every leading ./, every /./, a trailing /. (issue #5: ././src/x)
  while case $REL in ./*) true ;; *) false ;; esac; do REL=${REL#./}; done
  while case $REL in */./*) true ;; *) false ;; esac; do REL="${REL%%/./*}/${REL#*/./}"; done
  case $REL in .) REL="" ;; */.) REL=${REL%/.} ;; esac
}

litdir() { # $1 glob -> LD: its literal directory prefix (the part before the first wildcard, cut back to a
           # whole segment; no trailing slash). "src/**" -> src, "src/a*.ts" -> src, "**/x" -> ""
  LD=${1%%[*?[{]*}
  if [ "$LD" != "$1" ]; then case $LD in */*) LD=${LD%/*} ;; *) LD="" ;; esac; fi
  LD=${LD%/}
}
nseg() { # $1 path -> N: its segment count
  N=1; ns_s=$1
  while case $ns_s in */*) true ;; *) false ;; esac; do N=$((N+1)); ns_s=${ns_s#*/}; done
}

# --- pre, Bash: qa tripwire (PG.4) ----------------------------------------------------------------
amode=""
if [ "$mode" = pre ] && [ "$tool" = Bash ]; then
  if [ "$persona" = qa ]; then
    [ -n "$codes" ] || exit 0
    case $in in *'"command":'*) ;; *) exit 0 ;; esac
    b_r=${in#*'"command":'}   # the raw JSON string, up to its first unescaped quote; escapes stay
    while case $b_r in [[:space:]]*) true ;; *) false ;; esac; do b_r=${b_r#?}; done
    b_r=${b_r#\"}; b_c=""
    while case $b_r in *\"*) true ;; *) false ;; esac; do
      b_p=${b_r%%\"*}; b_r=${b_r#*\"}; b_c="$b_c$b_p"
      b_t=$b_p; b_n=0   # an odd run of backslashes before the quote escapes it; an even one (\\") does not
      while case $b_t in *\\) true ;; *) false ;; esac; do b_t=${b_t%?}; b_n=$((b_n+1)); done
      [ $((b_n % 2)) = 1 ] || break
      b_c="$b_c\""
    done
    b_s=$b_c; b_c=""   # each backslash takes the next char as a pair: \n \t \r -> blank, any other pair kept
    while case $b_s in *\\*) true ;; *) false ;; esac; do
      b_c="$b_c${b_s%%\\*}"; b_s=${b_s#*\\}
      case $b_s in
        [ntr]*) b_c="$b_c " ;;
        *) b_c="$b_c\\${b_s%"${b_s#?}"}" ;;
      esac
      b_s=${b_s#?}
    done
    b_c="$b_c$b_s"
    set -f; o_ifs=$IFS; IFS=" 	;|&()<>\"'=\`"; set -- $b_c; IFS=$o_ifs; set +f
    for tok in "$@"; do
      relpath "$tok"; tok=$REL
      q_l=$codes
      while [ -n "$q_l" ]; do
        q_g=${q_l%%"$nl"*}; q_l=${q_l#*"$nl"}
        litdir "$q_g"; [ -n "$LD" ] || continue
        case $tok in "$LD"|"$LD"/*)
          first_match "$tok" "$globs" "$cglobs" && continue   # a test file under the code dir is QA's own
          echo "GUIDE SDD persona guard: $psrc is blind to the implementation - this Bash command names '$tok', under paths.code '$q_g'. This is a heuristic tripwire on path tokens, not proof; QA reads spec + tests only (invariant 3)." >&2
          exit 2 ;;
        esac
      done
    done
    exit 0
  fi
  [ -n "$apersona" ] || exit 0   # an agent_type engineer falls through to the PG.5 snapshot below
fi

# --- pre: edit-time deny --------------------------------------------------------------------------
if [ "$mode" = pre ] && [ "$tool" != Bash ]; then
  jstr file_path; fp=$J
  [ -n "$fp" ] || { jstr notebook_path; fp=$J; }
  [ -n "$fp" ] || { jstr path; fp=$J; }
  rel=""
  if [ -n "$fp" ]; then relpath "$fp"; rel=$REL
  else
    case "$persona:$tool" in qa:Grep|qa:Glob) ;; *) exit 0 ;; esac   # PG.3c: no path = the project root
  fi
  if [ "$persona" = engineer ]; then
    case "$tool" in Edit|Write|MultiEdit|NotebookEdit) ;; *) exit 0 ;; esac
    case "$rel" in
      "$gd"/*|"$gd") echo "GUIDE SDD persona guard: $psrc may not edit the gate bank ($rel) - config and scripts are frozen with the tests; test_edit_ban fails on any change." >&2; exit 2 ;;
      *.persona|*/.persona|*.frozen|*/.frozen) echo "GUIDE SDD persona guard: $psrc may not edit the persona/frozen markers ($rel)." >&2; exit 2 ;;
    esac
    if first_match "$rel" "$sglobs" "$csglobs"; then
      echo "GUIDE SDD persona guard: $psrc may not edit the approved structure diagram ($rel matches structureGlob '$HIT'). A deviation is [NEEDS-PO:structure] on the item - the PM decides, the PO replaces the shard wholesale and re-freezes." >&2
      exit 2
    fi
    first_match "$rel" "$globs" "$cglobs" || exit 0
    echo "GUIDE SDD persona guard: $psrc may not edit test files ($rel matches testGlob '$HIT'). Tests belong to QA (invariant 3) - surface the need in the changelog item instead." >&2
    exit 2
  fi
  # qa: blind to the implementation - every paths.code glob (PG.3)
  case "$tool" in Read|Grep|Glob) ;; *) exit 0 ;; esac
  [ -n "$codes" ] || exit 0
  # PG.3c: a search reaches its root joined with its pattern (Glob pattern, Grep glob). A pattern with no
  # '/' matches at any depth (both tools recurse); no glob means everything. A Grep glob is rg's: a list
  # split on blanks (and commas outside braces), a leading ! negates (= everything else), a leading /
  # anchors to the search root. Each part is judged on its own; a Grep on a file is a read of that file.
  qsearch() { # $1 what one search part reaches -> deny (exit 2) when it reaches paths.code, else return
    q_t=$1
    case "/$q_t/" in */../*)
      echo "GUIDE SDD persona guard: $psrc is blind to the implementation ($q_t contains a '..' path segment, which the guard does not resolve). Expected values come from the spec, never the code (invariant 4); name spec and test paths directly." >&2
      exit 2 ;;
    esac
    # Overlap: the literal directory at/under a code glob's literal directory, or above it reaching in
    # with ** or more segments. A code glob with no literal directory (**/*.cs) is compared by its last
    # segment: *C overlaps a search ending in *L when one suffix ends with the other, a name ending in C,
    # and anything with other wildcards.
    litdir "$q_t"; q_d=$LD; code=""; q_l=$codes
    while [ -n "$q_l" ]; do
      q_g=${q_l%%"$nl"*}; q_l=${q_l#*"$nl"}
      litdir "$q_g"
      if [ -z "$LD" ]; then
        c_s=${q_g##*/}; s_s=${q_t##*/}
        case $c_s in \**) c_x=${c_s#?} ;; *) code=$q_g; break ;; esac
        case $c_x in ''|*[*?[{]*) code=$q_g; break ;; esac
        case $s_s in
          \**) s_x=${s_s#?}
               case $s_x in ''|*[*?[{]*) code=$q_g; break ;; esac
               case $c_x in *"$s_x") code=$q_g; break ;; esac ;;
          *[*?[{]*) code=$q_g; break ;;
          *) s_x=$s_s ;;
        esac
        case $s_x in *"$c_x") code=$q_g; break ;; esac
        continue
      fi
      case "$q_d" in "$LD"|"$LD"/*) code=$q_g; break ;; esac
      if [ -z "$q_d" ] || case "$LD" in "$q_d"/*) true ;; *) false ;; esac; then
        case "$q_t" in *'**'*) code=$q_g; break ;; esac
        nseg "$q_t"; q_n=$N; nseg "$LD"
        [ "$q_n" -gt "$N" ] && { code=$q_g; break; }
      fi
    done
    [ -n "$code" ] || return 0
    # Confined to tests: a brace-free pattern that, read as a path, matches a testGlob (**/*.test.*), or
    # a literal directory at/under a "<dir>/**" testGlob directory.
    case $q_t in *[{[]*) ;; *) first_match "$q_t" "$globs" "$cglobs" && return 0 ;; esac
    t_l=$globs
    while [ -n "$t_l" ]; do
      t_g=${t_l%%"$nl"*}; t_l=${t_l#*"$nl"}
      litdir "$t_g"; [ -n "$LD" ] || continue
      case "$t_g" in "$LD/**") ;; *) continue ;; esac
      case "$q_d" in "$LD"|"$LD"/*) return 0 ;; esac
    done
    echo "GUIDE SDD persona guard: $psrc is blind to the implementation - this $tool search ($q_t) reaches paths.code '$code'. Scope it to spec or test paths with path, pattern or glob. A heuristic on the search root and pattern (PG.3c)." >&2
    exit 2
  }
  if [ "$tool" != Read ] && ! { [ "$tool" = Grep ] && [ -n "$rel" ] && [ -f "$root/$rel" ]; }; then
    if [ "$tool" = Glob ]; then jstr pattern; else jstr glob; fi
    fs "$J"; q_all=$R
    if [ "$tool" = Grep ]; then
      set -f; o_ifs=$IFS
      case $q_all in *'{'*) IFS=' 	' ;; *) IFS=' 	,' ;; esac
      set -- $q_all; IFS=$o_ifs; set +f
      [ $# -gt 0 ] || set -- ''
    else
      set -- "$q_all"
    fi
    for q_p in "$@"; do
      q_a=0
      if [ "$tool" = Grep ]; then
        case $q_p in '!'*) q_p='' ;; esac
        case $q_p in /*) q_p=${q_p#/}; q_a=1 ;; esac
      fi
      case $q_p in /*|[A-Za-z]:*) relpath "$q_p"; qsearch "$REL"; continue ;; esac   # absolute: no root
      while case $q_p in ./*) true ;; *) false ;; esac; do q_p=${q_p#./}; done
      case $q_p in '') q_p='**' ;; */*) ;; *) [ $q_a = 1 ] || q_p="**/$q_p" ;; esac
      qsearch "${rel:+$rel/}$q_p"
    done
    exit 0
  fi
  # A single file (Read, or Grep on a file). PG.3b: a '..' segment anywhere is denied, before any carve-out.
  case "/$rel/" in */../*)
    echo "GUIDE SDD persona guard: $psrc is blind to the implementation ($rel contains a '..' path segment, which the guard does not resolve). Expected values come from the spec, never the code (invariant 4); name spec and test paths directly." >&2
    exit 2 ;;
  esac
  if first_match "$rel" "$codes" "$ccodes"; then code=$HIT
  else
    code=""; q_l=$codes
    while [ -n "$q_l" ]; do
      q_g=${q_l%%"$nl"*}; q_l=${q_l#*"$nl"}
      base=${q_g%/\*\*}   # "src/**" or a bare "src": the directory itself and anything under it
      case "$rel" in "$base"|"$base"/*) code=$q_g; break ;; esac
    done
    [ -n "$code" ] || exit 0
  fi
  # PG.3b: tests can live inside paths.code (e.g. client/Assets/Scripts/Tests/** under
  # client/Assets/Scripts/**) - a path that matches a testGlob, or sits at/under the literal directory
  # of a testGlob of the exact form "<dir>/**", is QA's own and stays readable. A narrower testGlob
  # (src/**/*.test, src/*.test) grants no directory-wide carve-out - only a full file match does.
  first_match "$rel" "$globs" "$cglobs" && exit 0
  t_l=$globs
  while [ -n "$t_l" ]; do
    t_g=${t_l%%"$nl"*}; t_l=${t_l#*"$nl"}
    litdir "$t_g"; [ -n "$LD" ] || continue
    case "$t_g" in "$LD/**") ;; *) continue ;; esac
    case "$rel" in "$LD"|"$LD"/*) exit 0 ;; esac
  done
  echo "GUIDE SDD persona guard: $psrc is blind to the implementation ($rel is under paths.code '$code'). Expected values come from the spec, never the code (invariant 4); read the spec shards and the test plan." >&2
  exit 2
fi

# --- post / stop: working-tree sweep (engineer only) ---------------------------------------------
[ "$persona" = engineer ] || exit 0
if [ -n "$apersona" ]; then   # PG.5: an agent_type engineer is swept around its own Bash calls only
  [ "$tool" = Bash ] || exit 0   # PG.5b (a Stop event carries no tool_name: PG.5c)
  case $mode in pre) amode=snap ;; post) amode=check ;; *) exit 0 ;; esac
  jstr agent_id; sf="$sdir/${J:-_}"; hf="$sf.hash"
fi
cd "$root" 2>/dev/null || exit 0
[ -e .git ] || exit 0
sha=""
if [ -f "$gd/.frozen" ]; then
  while IFS= read -r l || [ -n "$l" ]; do
    case $l in sha=*) [ -n "$sha" ] || { trim "${l#sha=}"; sha=$T; } ;; esac
  done < "$gd/.frozen"
  case $sha in *[!0-9A-Fa-f]*) sha=${sha%%[!0-9A-Fa-f]*} ;; esac
fi
hashes() { # $1 nl-list of paths -> HS: "<blob hash> <path>" per path, same order ("-" for an absent file,
           # "?" when git gave no hash); one git hash-object for them all, its output read from $hf
  HS=""; h_all=$1; h_l=$1; set --
  while [ -n "$h_l" ]; do h_p=${h_l%%"$nl"*}; h_l=${h_l#*"$nl"}; [ -e "$h_p" ] && set -- "$@" "$h_p"; done
  h_o=""
  if [ $# -gt 0 ]; then
    git hash-object --no-filters -- "$@" > "$hf" 2>/dev/null
    while IFS= read -r l || [ -n "$l" ]; do h_o="$h_o$l$nl"; done < "$hf"
  fi
  h_l=$h_all
  while [ -n "$h_l" ]; do
    h_p=${h_l%%"$nl"*}; h_l=${h_l#*"$nl"}
    if [ -e "$h_p" ]; then h=${h_o%%"$nl"*}; h_o=${h_o#*"$nl"}; else h=-; fi
    HS="$HS${h:-?} $h_p$nl"
  done
}
# git's output is read by a subshell (the only fork): classify every path with the builtin matcher,
# first label per path wins, gate bank first. The pipeline's status is that subshell's exit.
{
  git status --porcelain --untracked-files=all 2>/dev/null
  n_l=$globs   # PG.6: a testGlob whose first segment is a nested repo - the outer status cannot see inside it
  while [ -n "$n_l" ]; do
    n_g=${n_l%%"$nl"*}; n_l=${n_l#*"$nl"}
    case $n_g in */*) ;; *) continue ;; esac
    n_d=${n_g%%/*}
    case $n_d in ''|*[*?[]*) continue ;; esac
    [ -e "$n_d/.git" ] || continue
    litdir "$n_g"; n_r=${LD#"$n_d"}; n_r=${n_r#/}
    echo "@@nest $n_d"
    git -C "$n_d" status --porcelain --untracked-files=all -- "${n_r:-.}" 2>/dev/null
  done
  if [ -n "$sha" ]; then echo "@@diff"; git diff --name-only --no-renames "$sha" -- . 2>/dev/null; fi
} | {
  seen=$nl; bad=""; bp=""; indiff=0; pfx=""
  while IFS= read -r l || [ -n "$l" ]; do
    if [ "$l" = "@@diff" ]; then indiff=1; pfx=""; continue; fi
    case $l in "@@nest "*) pfx="${l#@@nest }/"; continue ;; esac
    if [ $indiff = 1 ]; then p1=$l; p2=""
    else
      l=${l#???}
      case $l in *" -> "*) p1=${l%% -> *}; p2=${l#* -> } ;; *) p1=$l; p2="" ;; esac
    fi
    for p in "$p1" "$p2"; do
      [ -n "$p" ] || continue
      case $p in *\\*) fs "$p"; p=$R ;; esac
      case $p in \"*\") p=${p#\"}; p=${p%\"} ;; esac
      p="$pfx$p"
      lb=""
      case $p in
        "$gd"/.frozen) continue ;;
        "$gd"/*) lb="gate bank" ;;
        *) if first_match "$p" "$sglobs" "$csglobs"; then lb="structureGlob '$HIT'"
           elif first_match "$p" "$globs" "$cglobs"; then lb="testGlob '$HIT'"; fi ;;
      esac
      [ -n "$lb" ] || continue
      # Only a classified path is remembered: an unclassified one is dropped above either way, and keeping
      # every path made the duplicate check quadratic in the size of the diff against the frozen base.
      if [ $indiff = 1 ]; then case $seen in *"$nl$p$nl"*) continue ;; esac; fi   # status paths are unique
      seen="$seen$p$nl"
      bad="$bad  $p ($lb)$nl"; bp="$bp$p$nl"
    done
  done
  if [ "$amode" = snap ]; then   # PG.5: record this agent's baseline before its Bash call runs
    [ -d "$sdir" ] || mkdir -p "$sdir" || exit 0
    hashes "$bp"; printf '%s' "$HS" > "$sf"
    exit 0
  fi
  [ -n "$bad" ] || exit 0
  why=""
  if [ "$amode" = check ]; then
    if [ -f "$sf" ]; then why=" and changed during this agent's Bash call"
    else why="; no snapshot for this agent: every dirty path counts (PG.5a)"; fi
  fi
  if [ "$amode" = check ] && [ -f "$sf" ]; then   # PG.5: forgive what is unchanged since the snapshot
    snap=$nl; while IFS= read -r l || [ -n "$l" ]; do snap="$snap$l$nl"; done < "$sf"
    hashes "$bp"; h_l=$HS; b_l=$bad; bad=""      # PG.5a: no snapshot file -> nothing is forgiven
    while [ -n "$h_l" ]; do
      h=${h_l%%"$nl"*}; h_l=${h_l#*"$nl"}; b=${b_l%%"$nl"*}; b_l=${b_l#*"$nl"}
      case $h in '?'*) bad="$bad$b$nl"; continue ;; esac
      case $snap in *"$nl$h$nl"*) ;; *) bad="$bad$b$nl" ;; esac
    done
    [ -n "$bad" ] || exit 0
  fi
  {
    echo "GUIDE SDD persona guard ($mode sweep): $psrc - test or gate paths differ from the frozen base${sha:+ $sha}$why:"
    printf '%s' "$bad"
    echo "Revert them now (git checkout -- <path>, or rm an untracked file) and surface the need in the changelog item. test_edit_ban will fail at Stage 7 otherwise."
  } >&2
  exit 2
}
