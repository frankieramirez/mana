#!/usr/bin/env bash
# gh-rest.sh: run the `gh` commands these skills use over REST where GitHub's GraphQL API is refused.
#
# Some cloud sessions and tokens allow only `gh api` REST calls. `gh pr`, `gh issue`, and `gh repo view`
# go through GraphQL and stop there. Source this file and call gh_any in their place:
#
#   gh_any issue view 42 --repo OWNER/REPO --json state --jq .state
#
# gh_any always tries plain `gh` first. Only when that fails, a GraphQL probe fails too, and the
# repository still answers over REST does it repeat the command through `gh api`, with the same output
# shape. Any other failure comes back unchanged. `gh_any api --paginate` asks for numbered pages there,
# because the proxies behind these sessions do not always follow GitHub's next-page links.
#
#   gh_rest_on OWNER/REPO                       true in a session that allows only REST
#   gh_rest_threads OWNER/REPO PR HEAD COMMENT  review threads, as ROOT_ID<TAB>JSON, oldest first;
#                                               HEAD and COMMENT are jq shapes for one REST comment
#   gh_rest_graphql OWNER/REPO ARGS...          a GraphQL call; exit 4, saying nothing, in a session
#                                               that allows only REST
#   gh_rest_login OWNER/REPO                    the user the token belongs to; exit 3 in a REST-only
#                                               session without one, which can write but not be assigned
#   gh_rest_done                                call it from the EXIT trap
#
# REST cannot say whether a review thread is resolved, and it cannot resolve one.
# Needs only `gh` and `git`. GH_REST_GH names another gh.

# Exists once this session is known to allow only REST. A file, because most calls run in $(...).
GH_REST_MARK=$(mktemp -u "${TMPDIR:-/tmp}/gh-rest.XXXXXX")

gh_rest_done() { rm -f "$GH_REST_MARK"; }

gh_rest_gh() { "${GH_REST_GH:-gh}" "$@"; }

gh_rest_error() {
  echo "gh-rest.sh: $*" >&2
  return 1
}

# The last two path segments, so https, ssh, and proxied remotes all resolve.
gh_rest_slug() {
  local url=${1:-}
  [ -n "$url" ] || url=$(git remote get-url origin 2>/dev/null) || return 1
  url=${url%%/pull/*}
  url=${url%%/issues/*}
  url=${url%/}
  url=$(printf '%s\n' "${url%.git}" | sed -E 's#^.*[/:]([^/:]+)/([^/]+)$#\1/\2#')
  [[ $url =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || return 1
  printf '%s\n' "$url"
}

gh_rest_on() {
  local refusal
  [ ! -e "$GH_REST_MARK" ] || return 0
  if refusal=$(gh_rest_gh api graphql -f query='{__typename}' 2>&1); then return 1; fi
  # An outage or a spent rate limit passes. Switching then would lose the resolved state for nothing.
  ! printf '%s\n' "$refusal" | grep -iE 'rate limit|HTTP (429|5[0-9][0-9])|timeout|timed out|error connecting' >/dev/null || return 1
  gh_rest_gh api "repos/$1" --jq .full_name >/dev/null 2>&1 || return 1
  : >"$GH_REST_MARK"
}

gh_rest_graphql() {
  local slug=$1 err ec=0
  shift
  err=$(mktemp) || return 1
  gh_rest_gh api graphql "$@" 2>"$err" || ec=$?
  if [ "$ec" -ne 0 ] && gh_rest_on "$slug"; then ec=4; else cat "$err" >&2; fi
  rm -f "$err"
  return "$ec"
}

gh_rest_login() {
  local login err ec=1
  err=$(mktemp) || return 1
  if login=$(gh_rest_gh api user --jq .login 2>"$err"); then
    printf '%s\n' "$login"
    ec=0
  elif gh_rest_on "$1"; then
    echo "gh-rest.sh: this session has no GitHub user, so it cannot claim a ticket" >&2
    ec=3
  else
    cat "$err" >&2
  fi
  rm -f "$err"
  return "$ec"
}

gh_any() {
  local out err ec=0 slug="" arg prev=""
  if [ "$1" = api ] && [[ " $* " != *" --paginate "* ]]; then
    gh_rest_gh "$@"
    return
  fi
  case "${3:-}" in
    -*) ;;
    */*) [ "$1" = api ] || slug=$(gh_rest_slug "$3" || true) ;;
  esac
  for arg in "$@"; do
    [ "$prev" != --repo ] || slug=$arg
    [[ $1 != api || $arg != repos/*/* ]] || slug=$(printf '%s\n' "$arg" | cut -d/ -f2,3)
    prev=$arg
  done
  [ -n "$slug" ] || slug=$(gh_rest_slug || true)
  if [ ! -e "$GH_REST_MARK" ]; then
    out=$(mktemp) && err=$(mktemp) || return 1
    gh_rest_gh "$@" >"$out" 2>"$err" || ec=$?
    # `gh pr checks` answers and still exits nonzero when a check fails. Pages cut short are no answer.
    if [ "$ec" -eq 0 ] || { [ -s "$out" ] && [ "$1" != api ]; } || [ -z "$slug" ] || ! gh_rest_on "$slug"; then
      cat "$out"
      cat "$err" >&2
      rm -f "$out" "$err"
      return "$ec"
    fi
    rm -f "$out" "$err"
  fi
  if [ "$1" = api ]; then
    gh_rest_pages "${@:2}"
    return
  fi
  [ -n "$slug" ] || { gh_rest_error "cannot tell which repository to use"; return 1; }
  gh_rest_run "$slug" "$@"
}

# `gh api --paginate ENDPOINT [-f K=V]... --jq FILTER`, one numbered page at a time.
gh_rest_pages() {
  local filter=. page=1 answer count
  local -a args=()
  while [ $# -gt 0 ]; do
    case "$1" in
      --paginate) shift ;;
      --method | -X) shift 2 ;;
      --jq) filter=$2; shift 2 ;;
      *) args+=("$1"); shift ;;
    esac
  done
  while :; do
    # The first line counts what GitHub sent, since the filter may drop some of it.
    answer=$(gh_rest_gh api -X GET "${args[@]}" -f per_page=100 -f "page=$page" --jq '
      (if type == "array" then . else .check_runs // .statuses // .blocked_by // [] end | length), ('"$filter"')') || return 1
    count=${answer%%$'\n'*}
    [ "$answer" = "$count" ] || printf '%s\n' "${answer#*$'\n'}"
    [ "$count" -ge 100 ] || return 0
    page=$((page + 1))
  done
}

# What gh --json prints, built from the REST object.
GH_REST_REPO='{url: .html_url, name: .name, nameWithOwner: .full_name, owner: {login: .owner.login},
  defaultBranchRef: {name: .default_branch}}'
GH_REST_ISSUE='{number: .number, title: .title, url: .html_url, state: (.state | ascii_upcase), body: (.body // ""),
  labels: .labels, assignees: .assignees, createdAt: .created_at, updatedAt: .updated_at}'
GH_REST_PR='{number: .number, title: .title, url: .html_url, body: (.body // ""), isDraft: .draft,
  state: (if .merged_at then "MERGED" else (.state | ascii_upcase) end),
  headRefOid: .head.sha, headRefName: .head.ref, baseRefName: .base.ref,
  headRepository: {name: .head.repo.name, nameWithOwner: .head.repo.full_name},
  headRepositoryOwner: {login: .head.user.login},
  isCrossRepository: (.head.repo.full_name != .base.repo.full_name),
  mergeable: (if .mergeable == true then "MERGEABLE" elif .mergeable == false then "CONFLICTING" else "UNKNOWN" end),
  mergeStateStatus: (.mergeable_state // "unknown" | ascii_upcase), reviewDecision: "UNKNOWN"}'

# $1 one of the shapes above, $2 the --json fields
gh_rest_fields() {
  local field
  for field in ${2//,/ }; do
    [[ $1 == *"$field: "* ]] || { gh_rest_error "no REST form for the field $field"; return 1; }
  done
  printf '%s | {%s}' "$1" "$2"
}

# Every byte as %XX, for a label name inside a path.
gh_rest_encode() {
  printf '%s' "$1" | od -An -v -tx1 | tr -d ' \n' | sed 's/../%&/g'
}

# The array `gh pr checks --json name,state,bucket,link` prints.
gh_rest_checks() {
  local slug=$1 sha runs statuses
  sha=$(gh_rest_gh api "repos/$slug/pulls/$2" --jq .head.sha) || return 1
  runs=$(gh_rest_pages "repos/$slug/commits/$sha/check-runs" --jq '.check_runs[]
    | (if .status == "completed" then .conclusion // "" else .status end | ascii_upcase) as $state
    | {name, state: $state, link: (.details_url // .html_url // ""), bucket: (
        if $state == "SUCCESS" then "pass"
        elif $state == "SKIPPED" or $state == "NEUTRAL" then "skipping"
        elif $state == "CANCELLED" then "cancel"
        elif $state == "FAILURE" or $state == "TIMED_OUT" or $state == "ACTION_REQUIRED" or $state == "STARTUP_FAILURE" then "fail"
        else "pending" end)}
    | tojson') || return 1
  statuses=$(gh_rest_pages "repos/$slug/commits/$sha/status" --jq '.statuses[]
    | (.state | ascii_upcase) as $state
    | {name: .context, state: $state, link: (.target_url // ""), bucket: (
        if $state == "SUCCESS" then "pass" elif $state == "PENDING" then "pending" else "fail" end)}
    | tojson') || return 1
  printf '[%s]\n' "$(printf '%s\n%s\n' "$runs" "$statuses" | sed '/^$/d' | paste -sd, -)"
}

gh_rest_threads() {
  local rows
  rows=$(gh_rest_pages "repos/$1/pulls/$2/comments" --jq ".[]
    | [(.in_reply_to_id // .id | tostring), ($3 | tojson), ($4 | tojson)] | join(\"\\t\")") || return 1
  [ -n "$rows" ] || return 0
  printf '%s\n' "$rows" | LC_ALL=C awk -F '\t' '
    !($1 in head) { order[++count] = $1; head[$1] = substr($2, 1, length($2) - 1) }
    { comments[$1] = comments[$1] (comments[$1] == "" ? "" : ",") $3 }
    END { for (i = 1; i <= count; i++) { id = order[i]; print id "\t" head[id] ",\"comments\":[" comments[id] "]}" } }'
}

gh_rest_run() {
  local slug=$1 noun=$2 verb=${3:-} command="${*:2}"
  local target="" number fields="" filter=. title="" body="" body_file="" color="" state=open item found
  local -a labels=() drop_labels=() assignees=() drop_assignees=() args=()
  [ $# -ge 3 ] || { gh_rest_error "no REST form for: gh $command"; return 1; }
  shift 3
  while [ $# -gt 0 ]; do
    case "$1" in
      --repo | --limit) shift 2 ;;
      --json) fields=$2; shift 2 ;;
      --jq | -q) filter=$2; shift 2 ;;
      --title) title=$2; shift 2 ;;
      --body) body=$2; shift 2 ;;
      --body-file) body_file=$2; shift 2 ;;
      --color) color=$2; shift 2 ;;
      --state) state=$2; shift 2 ;;
      --label | --add-label) labels+=("$2"); shift 2 ;;
      --label=*) labels+=("${1#--label=}"); shift ;;
      --remove-label) drop_labels+=("$2"); shift 2 ;;
      --add-assignee) assignees+=("$2"); shift 2 ;;
      --remove-assignee) IFS=, read -r -a drop_assignees <<<"$2"; shift 2 ;;
      -*) gh_rest_error "no REST form for: gh $command"; return 1 ;;
      *) target=$1; shift ;;
    esac
  done
  number=${target%%[?#]*}
  number=${number%/}
  number=${number##*/}

  case "$noun $verb" in
    "repo view")
      fields=$(gh_rest_fields "$GH_REST_REPO" "$fields") || return 1
      gh_rest_gh api "repos/$slug" --jq "$fields | $filter"
      ;;
    "issue view")
      fields=$(gh_rest_fields "$GH_REST_ISSUE" "$fields") || return 1
      gh_rest_gh api "repos/$slug/issues/$number" --jq "$fields | $filter"
      ;;
    "issue list")
      fields=$(gh_rest_fields "$GH_REST_ISSUE" "$fields") || return 1
      # The caller's filter sees one page at a time, so GitHub does the ordering.
      args=(-f "state=$state" -f sort=updated -f direction=asc)
      [ "${#labels[@]}" -eq 0 ] || args+=(-f "labels=$(IFS=,; printf '%s' "${labels[*]}")")
      gh_rest_pages "repos/$slug/issues" "${args[@]}" \
        --jq "[.[] | select(.pull_request == null) | $fields] | $filter"
      ;;
    "issue create")
      args=(-f "title=$title" -F "body=@$body_file")
      for item in ${labels[@]+"${labels[@]}"}; do args+=(-f "labels[]=$item"); done
      gh_rest_gh api -X POST "repos/$slug/issues" "${args[@]}" --jq .html_url
      ;;
    "issue comment") gh_rest_gh api -X POST "repos/$slug/issues/$number/comments" -f "body=$body" --jq .html_url ;;
    "issue close") gh_rest_gh api -X PATCH "repos/$slug/issues/$number" -f state=closed >/dev/null ;;
    "issue reopen") gh_rest_gh api -X PATCH "repos/$slug/issues/$number" -f state=open >/dev/null ;;
    "issue edit")
      for item in ${labels[@]+"${labels[@]}"}; do
        gh_rest_gh api -X POST "repos/$slug/issues/$number/labels" -f "labels[]=$item" >/dev/null || return 1
      done
      for item in ${drop_labels[@]+"${drop_labels[@]}"}; do
        # Removing a label the issue does not carry is a 404 here and a no-op in gh.
        found=$(gh_rest_gh api "repos/$slug/issues/$number" --jq '.labels[].name') || return 1
        printf '%s\n' "$found" | grep -ixF -- "$item" >/dev/null || continue
        gh_rest_gh api -X DELETE "repos/$slug/issues/$number/labels/$(gh_rest_encode "$item")" >/dev/null || return 1
      done
      for item in ${assignees[@]+"${assignees[@]}"}; do
        found=$(gh_rest_gh api -X POST "repos/$slug/issues/$number/assignees" -f "assignees[]=$item" --jq '.assignees[].login') || return 1
        # GitHub answers success and assigns nobody when the account cannot be assigned.
        if ! printf '%s\n' "$found" | grep -ixF -- "$item" >/dev/null; then
          gh_rest_error "GitHub would not assign $item to #$number" || return 3
        fi
      done
      for item in ${drop_assignees[@]+"${drop_assignees[@]}"}; do
        gh_rest_gh api -X DELETE "repos/$slug/issues/$number/assignees" -f "assignees[]=$item" >/dev/null || return 1
      done
      [ -z "$body_file" ] || gh_rest_gh api -X PATCH "repos/$slug/issues/$number" -F "body=@$body_file" --jq .html_url
      ;;
    "label list") gh_rest_pages "repos/$slug/labels" --jq "$filter" ;;
    "label create") gh_rest_gh api -X POST "repos/$slug/labels" -f "name=$target" -f "color=$color" >/dev/null ;;
    "pr view")
      if [ -z "$target" ]; then
        item=$(git symbolic-ref --quiet --short HEAD) || { gh_rest_error "need a branch or a pull request number"; return 1; }
        number=$(gh_rest_gh api -X GET "repos/$slug/pulls" -f state=all -f "head=${slug%%/*}:$item" \
          --jq '(map(select(.state == "open"))[0] // .[0]).number // empty') || return 1
        [ -n "$number" ] || { gh_rest_error "no pull request found for branch $item"; return 1; }
      fi
      fields=$(gh_rest_fields "$GH_REST_PR" "$fields") || return 1
      gh_rest_gh api "repos/$slug/pulls/$number" --jq "$fields | $filter"
      ;;
    "pr checks")
      [ "$filter" = . ] || { gh_rest_error "no REST form for: gh $command"; return 1; }
      gh_rest_checks "$slug" "$number"
      ;;
    *) gh_rest_error "no REST form for: gh $command" ;;
  esac
}
