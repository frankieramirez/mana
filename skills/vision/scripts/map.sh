#!/usr/bin/env bash
# map.sh: GitHub map operations for scry. git + gh only; JSON shaping is gh --jq.
#
#   ensure-labels
#   create-map    TITLE                 body on stdin
#   create-ticket MAP TYPE TITLE        body on stdin; TYPE is research|prototype|interrogation|task
#   wire          CHILD BLOCKER
#   frontier      MAP
#   children      MAP                   all children, including closed
#   close-map     MAP                   refuses open children
#   claim         NUMBER
#   view          NUMBER
#   parent        NUMBER
#   body          NUMBER
#   comment       NUMBER                body on stdin
#   close         NUMBER
#   update-body   NUMBER [--expected-body PATH] body on stdin
#
# Labels are scry:map and scry:<type>. Reads also accept the older wayfinder:* names
# so maps filed before 0.11.0 still walk; nothing writes them.
# Prints TSV or a small field list. Exit 3 when GitHub refuses a write (403).
# Honors GH_HOST. Optional last owner/repo argument on commands that take numbers;
# without it, gh repo view in this checkout.

set -euo pipefail

# shellcheck source=gh-rest.sh
. "$(dirname "${BASH_SOURCE[0]}")/gh-rest.sh"

ERR=""
trap 'rm -f "${ERR:-}"; gh_rest_done' EXIT

usage() {
  cat <<'EOF'
usage: map.sh <subcommand> [args]

  ensure-labels
  create-map    TITLE [owner/repo]          body on stdin; prints number<TAB>url
  create-ticket MAP TYPE TITLE [owner/repo] body on stdin; prints number<TAB>url
  wire          CHILD BLOCKER [owner/repo]
  frontier      MAP [owner/repo]            number<TAB>title<TAB>type<TAB>url
  children      MAP [owner/repo]            number<TAB>state<TAB>title<TAB>url
  close-map     MAP [owner/repo]            closes a map only with no open children
  claim         NUMBER [owner/repo]
  view          NUMBER [owner/repo]
  parent        NUMBER [owner/repo]         parent map number, or empty
  body          NUMBER [owner/repo]         raw issue body
  comment       NUMBER [owner/repo]         body on stdin
  close         NUMBER [owner/repo]
  update-body   NUMBER [--expected-body PATH] [owner/repo] body on stdin

TYPE is research, prototype, interrogation, or task.
Exit 3 means this token cannot write issues; use the scratch fallback.
EOF
}

die() {
  echo "map.sh: $*" >&2
  exit 1
}

# Runs gh. Prints stderr on failure. Returns 0, 1, or 3 (403-class). Does not exit.
try_gh() {
  local ec
  ERR=$(mktemp)
  set +e
  "$@" 2>"$ERR"
  ec=$?
  set -e
  if [ "$ec" -eq 0 ]; then
    rm -f "$ERR"
    ERR=""
    return 0
  fi
  cat "$ERR" >&2
  if grep -qiE '403|Resource not accessible|HTTP 403' "$ERR"; then
    rm -f "$ERR"
    ERR=""
    return 3
  fi
  rm -f "$ERR"
  ERR=""
  return "$ec"
}

# Runs gh. On 403-class write denial, exit 3. OWNER/REPO already set when needed.
run_gh() {
  try_gh "$@" || exit $?
}

locate_repo() {
  local spec="${1:-}"
  if [ -z "$spec" ]; then
    spec=$(gh_any repo view --json nameWithOwner --jq .nameWithOwner 2>/dev/null || true)
  fi
  case "$spec" in
    */*) OWNER="${spec%%/*}"; REPO="${spec#*/}" ;;
    *) die "cannot tell which repository to use; run inside a checkout or pass owner/repo" ;;
  esac
  [ -n "$OWNER" ] && [ -n "$REPO" ] || die "malformed owner/repo: '$spec'"
}

db_id() {
  local n="$1"
  gh api "repos/${OWNER}/${REPO}/issues/${n}" --jq .id
}

cmd_ensure_labels() {
  local name existing
  existing=$(gh_any label list --repo "$OWNER/$REPO" --limit 100 --json name --jq '.[].name')
  for name in scry:map scry:research scry:prototype scry:interrogation scry:task; do
    if printf '%s\n' "$existing" | grep -xF "$name" >/dev/null; then
      continue
    fi
    run_gh gh_any label create --repo "$OWNER/$REPO" "$name" --color "6f42c1" >/dev/null
  done
}

cmd_create_map() {
  local title="$1"
  local tmp out num url
  tmp=$(mktemp)
  cat > "$tmp"
  out=$(run_gh gh_any issue create --repo "$OWNER/$REPO" --title "$title" --label "scry:map" --body-file "$tmp")
  rm -f "$tmp"
  url=$(printf '%s\n' "$out" | tail -n 1)
  num="${url##*/}"
  printf '%s\t%s\n' "$num" "$url"
}

# POST an API write. Return 1 on any failure, including 403, so the caller can fall back.
# Scratch (exit 3) is only for create, edit, comment, and close, via run_gh.
api_write() {
  local err ec
  err=$(mktemp)
  set +e
  gh api "$@" >/dev/null 2>"$err"
  ec=$?
  set -e
  rm -f "$err"
  [ "$ec" -eq 0 ]
}

cmd_create_ticket() {
  local map="$1" typ="$2" title="$3"
  local tmp out url num child_id body attach_ec
  case "$typ" in
    research|prototype|interrogation|task) ;;
    *) die "type must be research, prototype, interrogation, or task (got '$typ')" ;;
  esac
  tmp=$(mktemp)
  cat > "$tmp"
  out=$(run_gh gh_any issue create --repo "$OWNER/$REPO" --title "$title" --label "scry:${typ}" --body-file "$tmp")
  rm -f "$tmp"
  url=$(printf '%s\n' "$out" | tail -n 1)
  num="${url##*/}"
  child_id=$(db_id "$num")
  if ! api_write --method POST "repos/${OWNER}/${REPO}/issues/${map}/sub_issues" -F "sub_issue_id=${child_id}"; then
    body=$(gh_any issue view --repo "$OWNER/$REPO" "$num" --json body --jq .body)
    tmp=$(mktemp)
    printf 'Part of #%s\n\n%s\n' "$map" "$body" > "$tmp"
    attach_ec=0
    try_gh gh_any issue edit --repo "$OWNER/$REPO" "$num" --body-file "$tmp" || attach_ec=$?
    if [ "$attach_ec" -ne 0 ]; then
      rm -f "$tmp"
      gh_any issue close --repo "$OWNER/$REPO" "$num" >/dev/null 2>&1 || true
      exit "$attach_ec"
    fi
    rm -f "$tmp"
  fi
  printf '%s\t%s\n' "$num" "$url"
}

cmd_wire() {
  local child="$1" blocker="$2"
  local blocker_id body tmp
  blocker_id=$(db_id "$blocker")
  if ! api_write --method POST "repos/${OWNER}/${REPO}/issues/${child}/dependencies/blocked_by" -F "issue_id=${blocker_id}"; then
    body=$(gh_any issue view --repo "$OWNER/$REPO" "$child" --json body --jq .body)
    tmp=$(mktemp)
    printf 'Blocked by: #%s\n\n%s\n' "$blocker" "$body" > "$tmp"
    run_gh gh_any issue edit --repo "$OWNER/$REPO" "$child" --body-file "$tmp"
    rm -f "$tmp"
  fi
}

# Exit 0: blocked, 1: all known blockers closed, 2: readiness cannot be verified.
# Native and documented body edges coexist when a dependency write fell back.
is_blocked() {
  local n="$1" body="$2"
  local raw lines ids id st err
  err=$(mktemp)
  if ! raw=$(gh_any api --paginate "repos/${OWNER}/${REPO}/issues/${n}/dependencies/blocked_by" --jq '
    (if type == "array" then .
     elif type == "object" and (.blocked_by | type) == "array" then .blocked_by
     else error("invalid blocker response") end)
    | .[] | if .state == "" then "UNKNOWN" else (.state // "UNKNOWN") end
  ' 2>"$err"); then
    if ! grep -qE 'HTTP (404|410)' "$err"; then
      cat "$err" >&2
      rm -f "$err"
      echo "map.sh: cannot read native blockers for #$n" >&2
      return 2
    fi
    raw=""
  fi
  rm -f "$err"
  while IFS= read -r st; do
    case "$st" in
      OPEN|open) return 0 ;;
      CLOSED|closed|"") ;;
      *) echo "map.sh: unknown native blocker state for #$n: $st" >&2; return 2 ;;
    esac
  done <<< "$raw"
  lines=$(printf '%s\n' "$body" | grep '^Blocked by:' || true)
  if printf '%s\n' "$lines" | sed 's/^Blocked by://; s/#[0-9][0-9]*//g; s/[[:space:],]//g' | grep . >/dev/null; then
    echo "map.sh: cannot parse blocker line for #$n" >&2
    return 2
  fi
  ids=$(printf '%s\n' "$lines" | grep -oE '#[0-9]+' | tr -d '#' | awk '!seen[$0]++' || true)
  for id in $ids; do
    if ! st=$(gh_any issue view --repo "$OWNER/$REPO" "$id" --json state --jq .state); then
      echo "map.sh: cannot read blocker #$id for #$n" >&2
      return 2
    fi
    case "$st" in
      OPEN|open) return 0 ;;
      CLOSED|closed) ;;
      *) echo "map.sh: unknown state for blocker #$id of #$n: $st" >&2; return 2 ;;
    esac
  done
  return 1
}

# Collect child numbers: sub-issues first, then Part of #<map> / task-list fallback.
# Native rows also carry state and assignee count, so the frontier can skip a child unread.
child_numbers() {
  local map="$1"
  local nums body
  if nums=$(gh_any api --paginate "repos/${OWNER}/${REPO}/issues/${map}/sub_issues" --jq '.[] | [.number, .state, (.assignees | length)] | @tsv' 2>/dev/null); then
    if [ -n "$nums" ]; then
      printf '%s\n' "$nums"
      return
    fi
  fi
  body=$(gh_any issue view --repo "$OWNER/$REPO" "$map" --json body --jq .body)
  {
    printf '%s\n' "$body" | grep -E '^[[:space:]]*[-*][[:space:]]*\[[ xX]\]' | grep -oE '#[0-9]+' | tr -d '#' || true
    gh_any issue list --repo "$OWNER/$REPO" --state open --limit 100 --json number,body --jq '.[] | select(.body | test("Part of #'"$map"'(\\s|$)")) | .number' 2>/dev/null || true
  } | awk 'NF && !seen[$0]++'
}

cmd_frontier() {
  local map="$1"
  local n listed held row state assigned typ title url body
  while IFS=$'\t' read -r n listed held; do
    [ -n "$n" ] || continue
    case "$listed" in CLOSED|closed) continue ;; esac
    [ "${held:-0}" = 0 ] || continue
    # One read per candidate. The listing can lag, so state and assignees are checked again here.
    row=$(gh_any issue view --repo "$OWNER/$REPO" "$n" --json state,assignees,labels,title,url,body --jq '
      .state,
      (.assignees | length),
      ([.labels[].name]
        | map(select((startswith("scry:") or startswith("wayfinder:")) and . != "scry:map" and . != "wayfinder:map"))
        | map(sub("^(scry|wayfinder):";""))
        | map(if . == "grilling" then "interrogation" else . end)
        | first // ""),
      .title,
      .url,
      .body
    ') || die "cannot read ticket #$n"
    state="" assigned="" typ="" title="" url=""
    {
      IFS= read -r state || true
      IFS= read -r assigned || true
      IFS= read -r typ || true
      IFS= read -r title || true
      IFS= read -r url || true
      body=$(cat)
    } <<< "$row"
    case "$state" in
      OPEN|open) ;;
      *) continue ;;
    esac
    [ "${assigned:-0}" = 0 ] || continue
    if is_blocked "$n" "$body"; then
      continue
    elif [ "$?" -ne 1 ]; then
      die "cannot determine readiness of #$n"
    fi
    printf '%s\t%s\t%s\t%s\n' "$n" "$title" "$typ" "$url"
  done < <(child_numbers "$map")
}

# Completion needs every child, including mixed native and fallback links.
# Keep this separate from frontier's best-effort work queue discovery.
completion_children() {
  local map="$1" native body linked tasks err
  [[ "$map" =~ ^[0-9]+$ ]] || die "map number must be numeric"
  err=$(mktemp)
  if ! native=$(gh_any api --paginate "repos/${OWNER}/${REPO}/issues/${map}/sub_issues" --jq '.[].number' 2>"$err"); then
    if ! grep -qE 'HTTP (404|410)' "$err"; then
      cat "$err" >&2
      rm -f "$err"
      die "cannot verify map children"
    fi
    native=""
  fi
  rm -f "$err"
  body=$(gh_any issue view --repo "$OWNER/$REPO" "$map" --json body --jq .body) || die "cannot read map body"
  linked=$(gh_any api --paginate "repos/${OWNER}/${REPO}/issues?state=all&per_page=100" --jq ".[] | select(.pull_request == null) | select((.body // \"\") | test(\"(?m)^Part of #${map}(\\\\s|$)\")) | .number") || die "cannot verify fallback children"
  tasks=$(printf '%s\n' "$body" | grep -E '^[[:space:]]*[-*][[:space:]]*\[[ xX]\]' | grep -oE '#[0-9]+' | tr -d '#' || true)
  printf '%s\n' "$native" "$tasks" "$linked" | awk 'NF && !seen[$0]++'
}

cmd_children() {
  local map="$1" nums n row
  nums=$(completion_children "$map") || die "cannot enumerate map children"
  while IFS= read -r n; do
    [ -n "$n" ] || continue
    row=$(gh_any issue view --repo "$OWNER/$REPO" "$n" --json number,state,title,url --jq '[.number, .state, .title, .url] | @tsv') || die "cannot read child $n"
    [[ "$row" == "$n"$'\t'* ]] || die "missing or mismatched child $n"
    printf '%s\n' "$row"
  done <<< "$nums"
}

cmd_close_map() {
  local map="$1" labels state rows n child_state rest
  labels=$(gh_any issue view --repo "$OWNER/$REPO" "$map" --json labels --jq '.labels[].name') || die "cannot read map labels"
  # Not grep -q: its early exit can kill printf, and pipefail then calls a map not a map.
  printf '%s\n' "$labels" | grep -xE '(scry|wayfinder):map' >/dev/null || die "issue is not a map"
  state=$(gh_any issue view --repo "$OWNER/$REPO" "$map" --json state --jq .state) || die "cannot read map state"
  case "$state" in
    CLOSED|closed) return 0 ;;
    OPEN|open) ;;
    *) die "unknown map state: $state" ;;
  esac
  rows=$(cmd_children "$map") || die "cannot verify map completion"
  while IFS=$'\t' read -r n child_state rest; do
    [ -n "$n" ] || continue
    case "$child_state" in
      CLOSED|closed) ;;
      OPEN|open) die "map still has open child #$n" ;;
      *) die "cannot verify state of child #$n" ;;
    esac
  done <<< "$rows"
  cmd_close "$map"
}

assignees_except() {
  local n="$1" me="$2"
  gh_any issue view --repo "$OWNER/$REPO" "$n" --json assignees --jq '[.assignees[].login] | map(select(. != "'"$me"'")) | join(",")'
}

cmd_claim() {
  local n="$1"
  local login others
  login=$(gh_rest_login "$OWNER/$REPO") || exit $?
  others=$(assignees_except "$n" "$login")
  if [ -n "$others" ]; then
    die "already claimed by $others"
  fi
  run_gh gh_any issue edit --repo "$OWNER/$REPO" "$n" --add-assignee "$login"
  others=$(assignees_except "$n" "$login")
  if [ -n "$others" ]; then
    gh_any issue edit --repo "$OWNER/$REPO" "$n" --remove-assignee "$login" >/dev/null 2>&1 || true
    die "already claimed by $others"
  fi
}

cmd_view() {
  local n="$1"
  gh_any issue view --repo "$OWNER/$REPO" "$n" --json number,title,url,state,body,labels,assignees --jq '
    [
      "number\t\(.number)",
      "title\t\(.title)",
      "url\t\(.url)",
      "state\t\(.state)",
      "labels\t\([.labels[].name] | join(","))",
      "assignees\t\([.assignees[].login] | join(","))",
      "body",
      .body
    ] | join("\n")
  '
}

cmd_parent() {
  local n="$1"
  local p body
  p=$(gh api graphql -F owner="$OWNER" -F repo="$REPO" -F number="$n" -f query='
    query($owner:String!,$repo:String!,$number:Int!){
      repository(owner:$owner,name:$repo){
        issue(number:$number){ parent { number } }
      }
    }' --jq '.data.repository.issue.parent.number // empty' 2>/dev/null) ||
    p=$(gh api "repos/$OWNER/$REPO/issues/$n/parent" --jq .number 2>/dev/null) || p=""
  if [ -n "$p" ]; then
    printf '%s\n' "$p"
    return
  fi
  body=$(gh_any issue view --repo "$OWNER/$REPO" "$n" --json body --jq .body)
  printf '%s\n' "$body" | sed -n '1,12p' | grep -E '^Part of #' | head -n 1 | grep -oE '[0-9]+' || true
}

cmd_body() {
  local n="$1"
  gh_any issue view --repo "$OWNER/$REPO" "$n" --json body --jq .body
}

cmd_comment() {
  local n="$1"
  local body
  body=$(cat)
  run_gh gh_any issue comment --repo "$OWNER/$REPO" "$n" --body "$body"
}

cmd_close() {
  local n="$1"
  run_gh gh_any issue close --repo "$OWNER/$REPO" "$n"
}

cmd_update_body() {
  local n="$1" expected="${2:-}"
  local tmp current
  tmp=$(mktemp)
  cat > "$tmp"
  if [ -n "$expected" ]; then
    [ -f "$expected" ] || { rm -f "$tmp"; die "expected body snapshot is missing: $expected"; }
    current=$(mktemp)
    if ! gh_any issue view --repo "$OWNER/$REPO" "$n" --json body --jq .body > "$current"; then
      rm -f "$tmp" "$current"
      die "cannot read current body; refusing update"
    fi
    if ! cmp -s "$expected" "$current"; then
      rm -f "$tmp" "$current"
      die "current body differs from expected snapshot; refusing update"
    fi
    rm -f "$current"
  fi
  run_gh gh_any issue edit --repo "$OWNER/$REPO" "$n" --body-file "$tmp"
  rm -f "$tmp"
}

cmd="${1:-}"
shift || true

case "$cmd" in
  -h|--help|help|"") usage; exit 0 ;;
  ensure-labels)
    locate_repo "${1:-}"
    cmd_ensure_labels
    ;;
  create-map)
    [ $# -ge 1 ] || die "create-map TITLE"
    title="$1"; shift
    locate_repo "${1:-}"
    cmd_create_map "$title"
    ;;
  create-ticket)
    [ $# -ge 3 ] || die "create-ticket MAP TYPE TITLE"
    map="$1"; typ="$2"; title="$3"; shift 3
    locate_repo "${1:-}"
    cmd_create_ticket "$map" "$typ" "$title"
    ;;
  wire)
    [ $# -ge 2 ] || die "wire CHILD BLOCKER"
    child="$1"; blocker="$2"; shift 2
    locate_repo "${1:-}"
    cmd_wire "$child" "$blocker"
    ;;
  frontier|children|close-map)
    [ $# -ge 1 ] || die "$cmd MAP"
    map="$1"; shift
    locate_repo "${1:-}"
    case "$cmd" in
      frontier) cmd_frontier "$map" ;;
      children) cmd_children "$map" ;;
      close-map) cmd_close_map "$map" ;;
    esac
    ;;
  claim|view|parent|body|comment|close|update-body)
    [ $# -ge 1 ] || die "$cmd NUMBER"
    number="$1"; shift
    expected=""
    if [ "$cmd" = update-body ] && [ "${1:-}" = "--expected-body" ]; then
      [ -n "${2:-}" ] || die "update-body NUMBER --expected-body PATH"
      expected="$2"
      shift 2
    fi
    locate_repo "${1:-}"
    case "$cmd" in
      claim) cmd_claim "$number" ;;
      view) cmd_view "$number" ;;
      parent) cmd_parent "$number" ;;
      body) cmd_body "$number" ;;
      comment) cmd_comment "$number" ;;
      close) cmd_close "$number" ;;
      update-body) cmd_update_body "$number" "$expected" ;;
    esac
    ;;
  *) die "unknown subcommand: $cmd" ;;
esac
