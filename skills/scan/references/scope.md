# Read a PR or another branch without checking it out

Load this when the target is not simply the current branch.

## A PR number or URL

```bash
gh pr view <number-or-url> --json state,title,body,baseRefName,headRefName,headRefOid,isCrossRepository,url,files
```

Where `gh pr` is refused, `gh api repos/OWNER/REPO/pulls/N` and its `/files` hold the same fields. Stop on a closed or merged PR, and on an automated one that needs no review, such as a lock file bump. When in doubt, review it.

A matching branch name is not enough to trust the checkout, because a fork or a stale branch can share it. Pick the scope mode:

| Mode | When | Diff | Where evidence comes from |
|---|---|---|---|
| `local-aligned` | The current branch is `headRefName`, the PR is not from a fork, and `git merge-base --is-ancestor <headRefOid> HEAD` passes | `git diff -U10 $(git merge-base HEAD <base-ref>)`, unpushed fixes included | The working tree |
| `pr-remote` | Any other PR | `gh pr diff <n> --color=never`, or `gh api repos/OWNER/REPO/pulls/N -H "Accept: application/vnd.github.v3.diff"` | The fetched head, never the working tree |
| `branch-remote` | A branch with no PR that is not the current one | `git diff -U10 <merge-base> origin/<branch>` | The same |
| `standalone` | The current branch with no PR | As in the main instructions | The working tree |

For `pr-remote`, fetch both ends without a checkout:

```bash
git fetch --no-tags origin <headRefName>:refs/review/pr-<number>-head
git fetch --no-tags origin <baseRefName>
```

A fork's head comes from `pull/<number>/head`. Then read files with `git show <ref>:<path>`, search with `git grep <pattern> <ref>`, and blame with `git blame <ref> -- <path>`. In a remote mode any file in the checkout can differ from the reviewed one, including files the diff never touched, so a workspace read is not evidence. If the fetch fails, work from the diff alone, say so in the report, and do not assume `main` as the base.

Run the `signals` command with both ends: `--base <fetched base> --head <fetched head>`.

If the diff cannot be read, stop with the reason. Never fall back to a checkout.

## A branch name

The current branch needs nothing here. A branch with a PR is reviewed as that PR. Otherwise use `origin/<branch>`. If it does not resolve, stop: "Cannot diff `<branch>` without checking it out. Check it out, pass its PR URL, or review the current branch with `base:`."
