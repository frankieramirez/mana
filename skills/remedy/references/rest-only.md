# When only REST works

Load when `gh pr`, `gh repo view`, or GraphQL is refused while `gh api repos/OWNER/REPO` still answers. Some cloud sessions and tokens are set up that way. The bundled scripts notice it and switch by themselves. This file covers the calls you make yourself and the two things REST cannot do.

## Same answer over REST

| Refused | Run instead |
|---------|-------------|
| `gh pr view --json number` | `gh api -X GET repos/OWNER/REPO/pulls -f state=open -f head=HEAD_OWNER:BRANCH --jq '.[].number'` |
| `gh pr checks N` | `gh api "repos/OWNER/REPO/commits/SHA/check-runs?per_page=100" --jq '.check_runs[] \| [.name, .status, .conclusion // "", .html_url] \| @tsv'`, then `gh api repos/OWNER/REPO/commits/SHA/status --jq '.statuses[] \| [.context, .state, .target_url // ""] \| @tsv'` for checks that are not GitHub Actions |
| `gh pr diff N` | `git fetch origin BASE`, then `git diff origin/BASE...HEAD` with the PR's head checked out |
| `gh run list --branch B --status failure` | `gh api -X GET repos/OWNER/REPO/actions/runs -f branch=B -f status=failure -f per_page=5 --jq '.workflow_runs[] \| [.id, .name, .head_sha] \| @tsv'` |
| `gh run view ID --log-failed` | `gh api repos/OWNER/REPO/actions/runs/ID/jobs --jq '.jobs[] \| [.id, .name, .conclusion // ""] \| @tsv'`, then `gh api repos/OWNER/REPO/actions/jobs/JOB_ID/logs` |
| `gh run rerun ID --failed` | `gh api -X POST repos/OWNER/REPO/actions/runs/ID/rerun-failed-jobs` |

`gh api --paginate` can stop after the first page behind a proxy. When a list fills its page, ask for `page=2` yourself. There is no `--watch`: check again with the host's bounded wait.

## Review threads

**Nobody can say which threads are resolved.** The scripts return every inline thread, including those someone closed earlier, with a null id and a null resolved state. Null means unknown. Read the code each thread points at and the replies under it. A thread whose ask the code already meets is handled, and it is not new work.

**Nobody can resolve one.** Leave every thread open, including those you fixed. Never post a reply to make up for it. List each handled thread in the report as `Handled, still open on GitHub`, with its link, so the person can resolve them in one pass. A thread that is still open after your push is expected here and does not start another round.

The review decision reads `UNKNOWN`. Do not report a PR as approved or as waiting for approval from it.
