#!/usr/bin/env bash
# untested.sh: read and update the "Not tested yet" lists in pull request bodies.
# git + gh only, through REST endpoints, so it also runs where gh pr and GraphQL are refused.
#
#   untested.sh list  [--repo OWNER/REPO]... [--since YYYY-MM-DD] [--place NAME] [--open]
#   untested.sh loose [--repo OWNER/REPO]... [--since YYYY-MM-DD]
#   untested.sh add   PR --place NAME --text TEXT
#   untested.sh close ID passed|failed|dropped [--note TEXT]
#
# Exit 3 means this token cannot edit the pull request. Honors GH_HOST.
set -euo pipefail

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

usage() {
  cat <<'EOF_USAGE'
usage: untested.sh list  [--repo OWNER/REPO]... [--since YYYY-MM-DD] [--place NAME] [--open]
       untested.sh loose [--repo OWNER/REPO]... [--since YYYY-MM-DD]
       untested.sh add   PR --place NAME --text TEXT
       untested.sh close ID passed|failed|dropped [--note TEXT]

  The list lives in each pull request body:

    ## Not tested yet

    - [ ] **<place>**: <what to do>. <what should happen>.

  list   unticked lines in merged pull requests, grouped by place, the longest group first.
           place  <name> <count>
           item   <id> <merged date> <pull request title> <text>
           total  <items> <pull requests read> <since>
         --open reads open pull requests too and prints "open" as their date.
         --place keeps one place, ignoring case. --since defaults to 90 days ago.
         A line without a bold place is listed under "unplaced". The headings "Not tested",
         "Not checked" and "Not verified", with or without "yet", count as the section.
         A checkbox counts at any indent.
  loose  merged pull requests with no line in such a section whose prose admits a gap.
         Prose straight under the heading counts whatever its wording.
           loose  <pull request> <merged date> <title> <sentence>
           total  <pull requests with a gap> <pull requests read> <since>
         --since defaults to 90 days ago. Matched on wording, so read before trusting.
  add    puts one line in the pull request's list, creating the section when it is missing.
         An identical unticked line is left alone.
  close  ticks one line and writes the result and today's date after it.
         failed and dropped need --note.

  PR is a number or OWNER/REPO#number. ID is what list and add print.
  Fields are tab separated. list and loose read the origin remote's repository, and --repo adds more.
  Exit 3 means this token cannot edit the pull request.
EOF_USAGE
}

die() {
  echo "untested.sh: $*" >&2
  exit 1
}

call_gh() {
  local code=0
  gh "$@" 2>"$TMP/err" || code=$?
  [ "$code" -ne 0 ] || return 0
  cat "$TMP/err" >&2
  if [ -n "$(grep -iE '403|Resource not accessible' "$TMP/err" || true)" ]; then return 3; fi
  return 1
}

# The last two path segments, so https, ssh, and proxied remotes all resolve.
origin_repo() {
  local url
  url=$(git remote get-url origin 2>/dev/null) || die "no origin remote; pass --repo OWNER/REPO"
  url=${url%/}
  url=${url%.git}
  url=$(printf '%s\n' "$url" | sed -E 's#^.*[/:]([^/:]+)/([^/]+)$#\1/\2#')
  valid_repo "$url" || die "cannot read OWNER/REPO from the origin remote; pass --repo"
  printf '%s\n' "$url"
}

valid_repo() {
  [[ $1 =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]]
}

days_ago() {
  date -u -d "$1 days ago" +%F 2>/dev/null || date -u -v "-$1d" +%F
}

# Shared by every awk program below: where the section starts and ends, what a line is, and its key.
# The key is a checksum of the whole item without its checkbox, so it survives reordering.
cat >"$TMP/lib.awk" <<'AWK'
function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
function key(s,   i, h) {
  if (!ready) { for (i = 1; i < 256; i++) ord[sprintf("%c", i)] = i; ready = 1 }
  h = 7
  for (i = 1; i <= length(s); i++) h = (h * 131 + ord[substr(s, i, 1)]) % 16777213
  return sprintf("%06x", h)
}
function begin_body() { section = 0; fence = ""; seen = 0; pending = 0 }
# Opens or closes a code fence and returns 1 when the line did either. A fence closes only on its own
# character, at least as long, alone on the line. Backticks that end on the same line are inline code.
function fenced(line,   marker, rest) {
  if (!match(line, /^[ \t]*(```+|~~~+)/)) return 0
  marker = trim(substr(line, 1, RLENGTH)); rest = trim(substr(line, RLENGTH + 1))
  if (fence == "") {
    if (marker ~ /^`/ && rest ~ /`/) return 0
    fence = marker
    return 1
  }
  if (substr(marker, 1, 1) != substr(fence, 1, 1) || length(marker) < length(fence) || rest != "") return 0
  fence = ""
  return 1
}
# Sets kind to "heading", "item", "more", or "" for the line, and content, ticked for an item.
# seen says that the section holds an item, because a heading alone lists nothing.
function classify(line,   text, level, marker) {
  kind = ""
  if (fenced(line) || fence != "") return
  if (line ~ /^#+[ \t]/) {
    marker = line; sub(/[ \t].*$/, "", marker); level = length(marker)
    text = line; sub(/^#+[ \t]+/, "", text); sub(/[ \t]*#*[ \t]*$/, "", text)
    text = tolower(text); gsub(/[*_:.]/, "", text); text = trim(text)
    if (text ~ /^not (yet )?(tested|checked|verified)( yet)?$/) { section = level; kind = "heading" }
    else if (section && level <= section) section = 0
    return
  }
  if (!section) return
  if (line ~ /^ ?[-*+][ \t]+/ || line ~ /^[ \t]+[-*+][ \t]+\[[ xX]\]/) {
    content = line; sub(/^[ \t]*[-*+][ \t]+/, "", content)
    ticked = (content ~ /^\[[xX]\]/)
    sub(/^\[[ xX]\][ \t]*/, "", content)
    content = trim(content)
    if (content != "") { kind = "item"; seen = 1 }
    return
  }
  if (line ~ /^[ \t]+[^ \t]/) kind = "more"
}
# An item is its first line plus the indented lines after it. Both return 1 when one is complete,
# with item_text, item_ticked, and item_at, the number of its first line.
function collect(line,   complete) {
  classify(line)
  if (kind == "more" && pending) { next_text = next_text " " trim(line); return 0 }
  complete = finish()
  if (kind == "item") { pending = 1; next_text = content; next_ticked = ticked; next_at = NR }
  return complete
}
function finish() {
  if (!pending) return 0
  pending = 0; item_text = next_text; item_ticked = next_ticked; item_at = next_at
  return 1
}
AWK

# Prints one record per pull request: a \036 line with the fields, then the body.
read_prs() {
  local repo=$1 since=$2 state=$3 page=1 count oldest
  while :; do
    call_gh api "repos/$repo/pulls?state=$state&sort=updated&direction=desc&per_page=100&page=$page" --jq \
      '.[] | "\u001e\(.number)\t\(.updated_at)\t\(.merged_at // "")\t\(.state)\t\(.user.login)\t\(.title | gsub("[\t\r\n]"; " "))\n\((.body // "") | gsub("[\r\u001e]"; ""))"' \
      >"$TMP/page" || return $?
    sed "s#^$(printf '\036')#&$repo	#" "$TMP/page"
    count=$(LC_ALL=C awk '/^\036/ { n++ } END { print n + 0 }' "$TMP/page")
    oldest=$(LC_ALL=C awk -F '\t' '/^\036/ { at = $2 } END { print substr(at, 1, 10) }' "$TMP/page")
    if [ "$count" -lt 100 ] || [[ $oldest < $since ]]; then break; fi
    page=$((page + 1))
  done
}

read_all() {
  local since=$1 state=$2 repo own code=0
  # Outside a checkout there is no repository for --repo to add to.
  if own=$(origin_repo 2>"$TMP/err"); then
    REPOS=("$own" ${REPOS[@]+"${REPOS[@]}"})
  elif [ "${#REPOS[@]}" -eq 0 ]; then
    cat "$TMP/err" >&2
    exit 1
  fi
  printf '%s\n' "${REPOS[@]}" | awk '!had[tolower($0)]++' >"$TMP/repos"
  : >"$TMP/prs"
  while IFS= read -r repo <&3; do
    read_prs "$repo" "$since" "$state" >>"$TMP/prs" || code=$?
    [ "$code" -eq 0 ] || { echo "untested.sh: cannot read $repo" >&2; exit "$code"; }
  done 3<"$TMP/repos"
}

list() {
  local since=$1 place=$2 open=$3 state=closed
  [ "$open" -eq 0 ] || state=all
  read_all "$since" "$state"
  cat >"$TMP/list.awk" <<'AWK'
function flush(   name, text, low) {
  if (item_ticked) return
  name = "unplaced"; text = item_text
  if (match(text, /^\*\*[^*]+\*\*/)) {
    name = trim(substr(text, 3, RLENGTH - 4)); sub(/:$/, "", name)
    text = substr(text, RLENGTH + 1); sub(/^[ \t]*[:.]?[ \t]*/, "", text)
  }
  low = tolower(name)
  if (want != "" && low != tolower(want)) return
  gsub(/\t/, " ", text)
  if (!(low in count)) { order[++places] = low; shown[low] = name }
  rows[low, ++count[low]] = "item\t" pr "/" key(item_text) "\t" date "\t" title "\t" text
  total++
}
/^\036/ {
  if (finish()) flush()
  split(substr($0, 2), f, "\t")
  begin_body()
  date = f[4] == "" ? (f[5] == "open" ? "open" : "") : substr(f[4], 1, 10)
  use = date == "open" || (date != "" && date >= since)
  if (use) read++
  pr = f[1] "#" f[2]; title = f[7]
  next
}
!use { next }
collect($0) { flush() }
END {
  if (finish()) flush()
  for (n = places; n > 0; n--) {
    best = 0
    for (i = 1; i <= places; i++)
      if (!(order[i] in done) && (!best || count[order[i]] > count[order[best]])) best = i
    low = order[best]; done[low] = 1
    print "place\t" shown[low] "\t" count[low]
    for (j = 1; j <= count[low]; j++) print rows[low, j]
  }
  print "total\t" total + 0 "\t" read + 0 "\t" since
}
AWK
  LC_ALL=C awk -v since="$since" -v want="$place" -f "$TMP/lib.awk" -f "$TMP/list.awk" "$TMP/prs"
}

loose() {
  local since=$1
  read_all "$since" closed
  cat >"$TMP/loose.awk" <<'AWK'
function admits(s) {
  s = tolower(s); gsub(/\342\200\231/, "'", s); gsub(/[*_`]/, "", s)
  return s ~ /(^|[^a-z])not (yet )?(been )?(run|tested|verified|checked|tried)([^a-z]|$)/ ||
    s ~ /(untested|unverified)/ ||
    s ~ /(could|did|was|were|have|has|is)(n't| not) (yet )?(be |been )?(run|test|verif|check|try|tried)/ ||
    s ~ /needs? (a |an )?(real|physical) /
}
function flush(   i) {
  if (!seen && hits) { gaps++; for (i = 1; i <= hits; i++) print "loose\t" pr "\t" date "\t" title "\t" hit[i] }
  hits = 0; label = 0; under = 0
}
/^\036/ {
  flush()
  split(substr($0, 2), f, "\t")
  begin_body()
  date = substr(f[4], 1, 10)
  use = date != "" && date >= since && f[6] !~ /^(dependabot|renovate|github-actions)/
  if (use) read++
  pr = f[1] "#" f[2]; title = f[7]
  next
}
!use { next }
{
  classify($0)
  if (/^#/) under = kind == "heading"
  if (fence != "" || /^#/) next
  gsub(/\t/, " ")
  # The heading already says that the first paragraph under it is a gap. under is 2 inside that paragraph.
  if (under) {
    s = trim($0)
    if (s == "") { if (under == 2) under = 0; next }
    if (under == 2) { hit[hits] = hit[hits] " " s; next }
    if (s ~ /^<!--.*-->$/) next
    under = 0
    if (kind != "item" && tolower(s) !~ /^[*_(]*(none|nothing|n\/a)([.!)*_]|$)/) { hit[++hits] = s; under = 2; next }
  }
  # A bare label such as "**Not checked:**" says nothing alone, so its bullets go with it.
  if (label && /^ *[-*+] /) { s = trim($0); sub(/^[-*+] +(\[[ xX]\] +)?/, "", s); hit[label] = hit[label] " " s; next }
  if (label && !/^ *$/) label = 0
  n = split($0, part, /[.!?][ ]+/)
  for (i = 1; i <= n; i++)
    if (hits < 4 && admits(part[i])) {
      s = trim(part[i]); sub(/^[-*+] +(\[[ xX]\] +)?/, "", s); hit[++hits] = s
      if (s ~ /^[*_]*[Nn]ot [a-z ]+[.:]?[*_]*[.:]?$/ && length(s) < 32) label = hits
    }
}
END { flush(); print "total\t" gaps + 0 "\t" read + 0 "\t" since }
AWK
  LC_ALL=C awk -v since="$since" -f "$TMP/lib.awk" -f "$TMP/loose.awk" "$TMP/prs"
}

# Sets REPO and NUMBER from 42 or owner/repo#42.
split_pr() {
  if [[ $1 =~ ^([A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+)#([0-9]+)$ ]]; then
    REPO=${BASH_REMATCH[1]}
    NUMBER=${BASH_REMATCH[2]}
  elif [[ $1 =~ ^#?([0-9]+)$ ]]; then
    REPO=$(origin_repo)
    NUMBER=${BASH_REMATCH[1]}
  else
    die "not a pull request: $1"
  fi
}

fetch_body() {
  call_gh api "repos/$REPO/pulls/$NUMBER" --jq '.body // ""' >"$TMP/body" || exit $?
}

# GitHub answers an edit with the stored pull request, so the check needs no second read.
write_body() {
  local wanted=$1 ticked=$2 body
  # gh ends what it prints with a newline the body does not have, and each edit would add one more.
  body=$(cat "$TMP/new"; printf x)
  body=${body%x}
  printf '%s' "${body%$'\n'}" >"$TMP/new"
  call_gh api -X PATCH "repos/$REPO/pulls/$NUMBER" -F "body=@$TMP/new" --jq '.body // ""' >"$TMP/stored" || exit $?
  [ -n "$(find_item "$wanted" "$ticked" "$TMP/stored")" ] || die "GitHub did not keep the change to $REPO#$NUMBER"
}

# The line number of the item with this key and tick state.
find_item() {
  LC_ALL=C awk -v wanted="$1" -v state="$2" -f "$TMP/lib.awk" -f /dev/stdin "$3" <<'AWK'
function check() { if (!found && item_ticked == state && key(item_text) == wanted) found = item_at }
BEGIN { begin_body() }
{ sub(/\r$/, "") }
collect($0) { check() }
END { if (finish()) check(); if (found) print found }
AWK
}

# The key of the item that starts on this line.
key_at() {
  LC_ALL=C awk -v at="$1" -f "$TMP/lib.awk" -f /dev/stdin "$2" <<'AWK'
BEGIN { begin_body() }
{ sub(/\r$/, "") }
collect($0) && item_at == at { print key(item_text) }
END { if (finish() && item_at == at) print key(item_text) }
AWK
}

one_line() {
  printf '%s' "$1" | tr '\r\n\t' '   ' | sed -E 's/  +/ /g; s/^ //; s/ $//'
}

add() {
  local place text line id
  split_pr "$1"
  place=$(one_line "$2")
  text=$(one_line "$3")
  [ -n "$place" ] || die "add needs --place"
  [ -n "$text" ] || die "add needs --text"
  [[ $place != *'*'* ]] || die "a place cannot contain *"
  line="**$place**: $text"
  id=$(printf '%s\n' "$line" | LC_ALL=C awk -f "$TMP/lib.awk" -f <(echo '{ print key(trim($0)) }'))
  fetch_body
  if [ -n "$(find_item "$id" 0 "$TMP/body")" ]; then
    printf 'exists\t%s#%s/%s\n' "$REPO" "$NUMBER" "$id"
    return
  fi
  # After the section's last line, else before a closing line that ends the body, else at the end.
  LINE=$line LC_ALL=C awk -f "$TMP/lib.awk" -f /dev/stdin "$TMP/body" >"$TMP/new" <<'AWK'
BEGIN { begin_body() }
{
  raw[NR] = $0
  if (sub(/\r$/, "")) cr = "\r"
  text[NR] = $0
  classify($0)
  if (kind == "heading" || kind == "item" || (kind == "more" && last)) { last = NR; after_heading = kind == "heading" }
  if ($0 !~ /^[ \t]*$/) end = NR
}
function put(s) { print s cr }
END {
  item = "- [ ] " ENVIRON["LINE"]
  if (last) {
    for (i = 1; i <= NR; i++) {
      print raw[i]
      if (i != last) continue
      if (after_heading) put("")
      put(item)
      if (after_heading && text[i + 1] != "") put("")
    }
    exit
  }
  at = end + 1
  if (tolower(text[end]) ~ /^(close[sd]?|fix(e[sd])?|resolve[sd]?|refs?|part of):? +[^ ]+$/) at = end
  for (i = 1; i < at; i++) print raw[i]
  if (at > 1 && text[at - 1] != "") put("")
  put("## Not tested yet"); put(""); put(item)
  if (at <= end) { put(""); for (i = at; i <= end; i++) print raw[i] }
}
AWK
  write_body "$id" 0
  printf 'added\t%s#%s/%s\n' "$REPO" "$NUMBER" "$id"
}

close_item() {
  local id=$1 result=$2 note hash at suffix
  note=$(one_line "$3")
  [[ $id =~ ^(.+)/([0-9a-f]{6})$ ]] || die "not an item id: $id"
  hash=${BASH_REMATCH[2]}
  split_pr "${BASH_REMATCH[1]}"
  case "$result" in
    passed) suffix="Passed $(date +%F)" ;;
    failed) suffix="Failed $(date +%F)" ;;
    dropped) suffix="Dropped $(date +%F)" ;;
    *) die "the result is passed, failed, or dropped" ;;
  esac
  [ "$result" = passed ] || [ -n "$note" ] || die "$result needs --note"
  [ -z "$note" ] || suffix="$suffix: $note"
  fetch_body
  at=$(find_item "$hash" 0 "$TMP/body")
  [ -n "$at" ] || die "no unticked line $hash in $REPO#$NUMBER; run list again"
  SUFFIX=$suffix LC_ALL=C awk -v at="$at" '
    NR != at { print; next }
    {
      cr = sub(/\r$/, "") ? "\r" : ""
      match($0, /^[ \t]*[-*+][ \t]+/)
      head = substr($0, 1, RLENGTH); rest = substr($0, RLENGTH + 1)
      sub(/^\[ \][ \t]*/, "", rest); sub(/[ \t]+$/, "", rest)
      print head "[x] " rest " (" ENVIRON["SUFFIX"] ")" cr
    }' "$TMP/body" >"$TMP/new"
  hash=$(key_at "$at" "$TMP/new")
  write_body "$hash" 1
  printf '%s\t%s\n' "$result" "$id"
}

[ $# -gt 0 ] || { usage >&2; exit 2; }
command=$1
shift
case "$command" in
  -h | --help | help) usage; exit 0 ;;
  list | loose | add | close) ;;
  *) usage >&2; exit 2 ;;
esac

REPOS=()
SINCE=""
PLACE=""
TEXT=""
NOTE=""
OPEN=0
ARGS=()
while [ $# -gt 0 ]; do
  case "$1" in
    --open) OPEN=1; shift ;;
    --repo | --since | --place | --text | --note)
      [ $# -ge 2 ] || die "$1 needs a value"
      case "$1" in
        --repo) valid_repo "$2" || die "not OWNER/REPO: $2"; REPOS+=("$2") ;;
        --since) [[ $2 =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || die "--since needs YYYY-MM-DD"; SINCE=$2 ;;
        --place) PLACE=$2 ;;
        --text) TEXT=$2 ;;
        --note) NOTE=$2 ;;
      esac
      shift 2
      ;;
    --*) die "unknown flag: $1" ;;
    *) ARGS+=("$1"); shift ;;
  esac
done

command -v gh >/dev/null 2>&1 || die "gh is not on PATH"
case "$command" in
  add | close) [ "${#REPOS[@]}" -eq 0 ] || die "$command takes the repository in its target, as in OWNER/REPO#42" ;;
esac
case "$command" in
  list)
    [ "${#ARGS[@]}" -eq 0 ] || die "list takes no target"
    list "${SINCE:-$(days_ago 90)}" "$PLACE" "$OPEN"
    ;;
  loose)
    [ "${#ARGS[@]}" -eq 0 ] || die "loose takes no target"
    loose "${SINCE:-$(days_ago 90)}"
    ;;
  add)
    [ "${#ARGS[@]}" -eq 1 ] || die "add needs one pull request"
    add "${ARGS[0]}" "$PLACE" "$TEXT"
    ;;
  close)
    [ "${#ARGS[@]}" -eq 2 ] || die "close needs an id and a result"
    close_item "${ARGS[0]}" "${ARGS[1]}" "$NOTE"
    ;;
esac
