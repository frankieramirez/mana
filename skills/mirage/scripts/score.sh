#!/usr/bin/env bash
# Read the critics' score files, round by round, and say whether another round is worth running.
set -euo pipefail

usage() {
  cat <<'EOF'
usage: score.sh DIR [--floor N] [--average N] [--gain N]

DIR holds round-1, round-2, ... Each round has one LENS.tsv per critic:
  board<TAB>score<TAB>worst<TAB>issue<TAB>fix
score is 0 to 10. worst is the worst finding on that board: P0, P1, P2, or -. A header line is
allowed, and so is a picture's extension after the board id.
DIR/boards.txt lists the ids in the set now, one per line. Scores for other ids are ignored.

A board a critic did not score again keeps that critic's last score. The change is measured only on
boards scored before and after, so adding a board does not look like progress.

--floor    lowest score any critic may leave on a board   (default 8)
--average  average across every critic and board          (default 8.5)
--gain     smallest gain worth another round              (default 0.1)

The last line is the verdict:
  verdict: stop, bar met
  verdict: stop, stalled     two rounds in a row each gained less than --gain
  verdict: go
Exit 0 with a verdict, 2 when a file is missing or malformed.
EOF
}

die() { echo "score.sh: $*" >&2; exit 2; }

dir='' floor=8 average=8.5 gain=0.1
while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --floor|--average|--gain)
      [ $# -ge 2 ] || die "$1 needs a number"
      [[ "$2" =~ ^[0-9]+(\.[0-9]+)?$ ]] || die "$1 needs a number, got: $2"
      case "$1" in --floor) floor=$2 ;; --average) average=$2 ;; --gain) gain=$2 ;; esac
      shift 2 ;;
    -*) die "unknown option: $1" ;;
    *) [ -z "$dir" ] || die "one folder at a time"; dir=${1%/}; shift ;;
  esac
done
[ -n "$dir" ] || { usage >&2; exit 2; }
[ -d "$dir" ] || die "no such folder: $dir"
# awk reads an argument such as a=b as an assignment, so a relative path gets a leading ./
case "$dir" in /*) ;; *) dir=./$dir ;; esac

files=() last=0
while [ -d "$dir/round-$((last + 1))" ]; do
  last=$((last + 1))
  found=0
  for f in "$dir/round-$last"/*.tsv; do
    [ -e "$f" ] || continue
    [ -s "$f" ] || die "$f is empty; that critic did not finish"
    files+=("$f"); found=1
  done
  [ "$found" = 1 ] || die "round-$last has no score files"
done
[ "$last" -gt 0 ] || die "no round-1 folder in $dir"
for d in "$dir"/round-*/; do
  n=${d%/}; n=${n##*/round-}
  [[ "$n" =~ ^[1-9][0-9]*$ ]] && [ "$n" -le "$last" ] || die "round-$n is out of order; expected round-1 to round-$last"
done

list=/dev/null
if [ -f "$dir/boards.txt" ]; then
  list=$dir/boards.txt
  grep -q '[^[:space:]]' "$list" || die "$list is empty"
fi

LC_ALL=C awk -F '\t' -v floor="$floor" -v want="$average" -v gain="$gain" -v last="$last" -v list="$list" '
function trim(s) { gsub(/^[ \t]+|[ \t\r]+$/, "", s); return s }
function bad(why) { print "score.sh: " FILENAME ":" FNR ": " why > "/dev/stderr"; failed = 1; exit 2 }
function board_id(s) { s = trim(s); sub(/\.(png|PNG|jpg|jpeg|webp|svg)$/, "", s); return s }
function round2(x) { return sprintf("%.2f", x) }
function close_file() { if (current != "" && !rows) { print "score.sh: " current " has no scores; that critic did not finish" > "/dev/stderr"; failed = 1; exit 2 } }

FILENAME == list { id = board_id($0); if (id != "" && !(id in keep)) { keep[id] = 1; order[++boards] = id } next }

FNR == 1 {
  close_file()
  current = FILENAME; rows = 0
  part = split(FILENAME, path, "/")
  lens = path[part]; sub(/\.tsv$/, "", lens)
  r = path[part - 1]; sub(/^round-/, "", r); r += 0
  if (!(lens in seen)) { seen[lens] = 1; lenses[++nl] = lens }
  ran[r, lens] = 1
}
/^[ \t\r]*$/ { next }
{
  id = board_id($1); s = trim($2)
  if (s !~ /^[0-9]+(\.[0-9]+)?$/) { if (FNR == 1 && s !~ /[0-9]/) next; bad("score is not a number: " s) }
  if (s + 0 > 10) bad("score is over 10: " s)
  if (id == "") bad("no board id")
  if ((r, lens, id) in score) bad("board scored twice: " id)
  rows++
  if (list != "/dev/null" && !(id in keep)) { extra[id] = 1; next }
  if (list == "/dev/null" && !(id in keep)) { keep[id] = 1; order[++boards] = id }
  score[r, lens, id] = s + 0
  worst[r, lens, id] = trim($3)
}
END {
  if (failed) exit 2
  close_file()
  if (failed) exit 2
  print "round\tscores\taverage\tchange\tunder " floor "\tP0"
  for (r = 1; r <= last; r++) {
    fresh = total = n = low = blockers = shared = before = after = 0
    for (i = 1; i <= nl; i++) for (j = 1; j <= boards; j++) {
      l = lenses[i]; b = order[j]; k = l SUBSEP b
      if ((r, l, b) in score) {
        fresh++
        s = score[r, l, b]
        if (k in now) {
          shared++; before += now[k]; after += s
          if (r == last && now[k] - s >= 0.5) fell[++nf] = b " (" l ", " now[k] " to " s ")"
        }
        now[k] = s; p0[k] = (worst[r, l, b] == "P0")
      } else if (k in now) { shared++; before += now[k]; after += now[k] }
      if (k in now) { n++; total += now[k]; if (now[k] < floor) low++; if (p0[k]) blockers++ }
    }
    if (!n) { print "score.sh: round-" r " scored none of the boards in " list > "/dev/stderr"; exit 2 }
    mean = total / n
    change[r] = shared ? (after - before) / shared : ""
    print r "\t" fresh "\t" round2(mean) "\t" (shared ? sprintf("%+.2f", change[r]) : "-") "\t" low "\t" blockers
  }

  print ""
  for (i = 1; i <= nl; i++) {
    l = lenses[i]; n = total = 0
    for (j = 1; j <= boards; j++) {
      k = l SUBSEP order[j]
      if (k in now) { n++; total += now[k] } else missing[++nm] = order[j] " (" l ")"
    }
    if (n) print l ": " round2(total / n) ((last, l) in ran ? "" : ", not run this round")
  }

  for (j = 1; j <= boards; j++) {
    b = order[j]; min = 11
    for (i = 1; i <= nl; i++) { k = lenses[i] SUBSEP b; if (k in now && now[k] < min) { min = now[k]; who = lenses[i] } }
    if (min <= 10) { lowest[++nb] = b " (" who ", " min ")"; at[nb] = min }
  }
  for (i = 2; i <= nb; i++) for (j = i; j > 1 && at[j] < at[j - 1]; j--) {
    t = at[j]; at[j] = at[j - 1]; at[j - 1] = t
    t = lowest[j]; lowest[j] = lowest[j - 1]; lowest[j - 1] = t
  }
  line = ""; for (i = 1; i <= nb && i <= 3; i++) line = line (i > 1 ? ", " : "") lowest[i]
  print "lowest: " line
  line = ""; for (i = 1; i <= nf; i++) line = line (i > 1 ? ", " : "") fell[i]
  if (nf) print "fell this round: " line
  line = ""; for (i = 1; i <= nm && i <= 10; i++) line = line (i > 1 ? ", " : "") missing[i]
  if (nm > 10) line = line ", and " (nm - 10) " more"
  if (nm) print "never scored: " line
  line = ""; for (id in extra) line = line (line == "" ? "" : ", ") id
  if (line != "") print "not in boards.txt: " line

  stalled = change[last] != "" && change[last - 1] != "" \
    && sprintf("%.4f", change[last]) + 0 < gain + 0 && sprintf("%.4f", change[last - 1]) + 0 < gain + 0
  if (!low && !blockers && !nm && sprintf("%.4f", mean) + 0 >= want + 0) print "verdict: stop, bar met"
  else if (stalled) print "verdict: stop, stalled"
  else print "verdict: go"
}' "$list" "${files[@]}"
