# Existing feedback and the ticket

Load this when there is a PR or a ticket. Both produce questions the report has to answer.

## Feedback already on the PR

People and bots post on three surfaces. Read all three:

```bash
gh api graphql -f owner=OWNER -f repo=REPO -F pr=NUMBER -f query='
query($owner:String!,$repo:String!,$pr:Int!){
  repository(owner:$owner,name:$repo){ pullRequest(number:$pr){
    comments(first:100){ nodes { author{login} body createdAt url } }
    reviews(first:100){ nodes { author{login} body state submittedAt url } }
    reviewThreads(first:100){ nodes { id isResolved isOutdated path line
      comments(first:50){ nodes { author{login} body url createdAt } } } }
  } } }'
```

Where GraphQL is refused, read `repos/OWNER/REPO/issues/N/comments`, `repos/OWNER/REPO/pulls/N/reviews`, and `repos/OWNER/REPO/pulls/N/comments` with `gh api`. Add `?per_page=100&page=1` and raise `page` until one comes back with fewer than 100 items, because some hosts stop `--paginate` after the first page. REST does not show whether a thread is resolved, so judge each against the code.

Save the response to `$RUN_DIR/harvest.json` as `{"fetched_at": "<ISO 8601 UTC>", "payload": ...}` once the run directory exists.

- Read each body in full. Static analysis bots post failed checks as ordinary top-level comments, often as a table, and each row of that table is one item.
- Skip only approvals, badges, and summaries with no ask. A comment that says a check failed is never one of those.
- Every item ends as a finding, as already addressed with the `file:line` that shows it, or as not a finding with the reason. Dropping one silently is a defect in the review.

Bots post while a review runs. Read the three surfaces again before the report, and once more before fixing or commenting. An item is new when its thread `id` or its `url` is not in the saved file, or when a known thread has a new comment. Judge the new ones the same way and say when they arrived. If the second read fails, say so and report what you have.

## The ticket

Resolve it in this order and stop at the first hit:

1. A `ticket:<id>` token.
2. A `Closes`, `Fixes`, or `Resolves <id>` line in the PR body.
3. A branch name that starts with a tracker id, after any `<prefix>/` (`42-flat-tax`, `eng-42-flat-tax`).
4. A tracker id in the branch name or in a commit subject since the base.

The first two are **explicit**, the last two **inferred**. Two different inferred ids mean no ticket; name both in the report. A file in the repo that the request calls the ticket is explicit too.

`docs/agents/issue-tracker.md` names the tracker and the script's `Adapter flags:`; without it, use GitHub and no flags. For Linear or Jira, prefer a connector the host exposes. GitHub always goes through the script. Only read here: no label, comment, claim, or close.

```bash
bash "<SKILL_DIR>/scripts/tickets.sh" <adapter flags> view <id>
```

Take the acceptance criteria from the agent brief when there is one, else every checkbox or bullet that states an observable outcome. Number them `R1`, `R2`, and keep what the ticket puts out of scope:

```
<requirements>
Ticket: ENG-42 (explicit, PR body "Closes ENG-42")
Title: Flat-rate tax computation
R1. Tax-exempt accounts still return zero tax.
R2. Rate lookup no longer reads the tiers table.
Out of scope: invoice rendering.
</requirements>
```

No ticket, or one the tracker will not show, is one line in the report. Never ask for it.
