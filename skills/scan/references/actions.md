# Fix, or comment

Load this once the person has chosen fixing or commenting. Under `mode:agent` neither runs.

Read the PR's feedback once more first, as `references/feedback-requirements.md` says. The report has been waiting, and a bot may have posted since.

## Fix

- **Only when the working tree is what you reviewed** (`local-aligned` or `standalone`). In a remote mode, stop and say so, because the tree holds other code.
- **Record `git status --porcelain` first.** If the tree was already dirty, leave the fixes uncommitted and say what changed, because they are mixed with someone's work.
- **Fix every finding that is clearly right and easy to undo**, from P0 to P3, whatever its severity. Check each against the current code first. Make the plainest edit that answers it. When a reviewer was wrong or two suggestions conflict, skip it and say why.
- **Leave alone** `advisory` findings, those owned by `human`, and the pre-existing section, unless the person asked for them.
- **Verify** with the `Validation:` line in the `## Agent skills` block, else the project's own tests, types, and lint. Undo a fix that breaks something and report it. Never leave the tree failing.
- **Read the fix diff** before committing. A guard repeated in several places belongs in one.
- **Commit** when authorized, as one commit, `fix: address review findings` or the repo's own style. **Push** to the current branch when authorized. Never force-push, rebase, or amend a pushed commit. If a push failed or was skipped, make that the first line, because unpushed fixes get lost at the merge.

End with a table of `# | severity | file:line | finding | fixed, skipped with a reason, or obsolete`, the check results, the commit, and whether it was pushed. Point out any fix that touches sign-in, a contract with another service, or concurrency, because a passing test does not prove those.

## Comment

The comments go out under the person's name. Read `references/voice.md` in full before writing one. No em dashes.

- **One comment per primary actionable finding**, on its line. GitHub refuses a line outside the PR's diff, so report those in the conversation.
- **Skip** anything already said on the PR, and old bugs, advisory items, risks, and test gaps unless the person asked. A P2 or P3 needs to be worth a teammate's attention.
- **Post them as one review**, so the author gets one notification:

```bash
cat > "$RUN_DIR/pr-review-payload.json" <<'JSON'
{
  "commit_id": "<PR head sha>",
  "event": "COMMENT",
  "comments": [
    {"path": "src/foo.ts", "line": 42, "side": "RIGHT", "body": "<comment text>"},
    {"path": "src/bar.ts", "start_line": 10, "line": 14, "side": "RIGHT", "body": "<comment text>"}
  ]
}
JSON
gh api --method POST repos/OWNER/REPO/pulls/PR_NUMBER/reviews --input "$RUN_DIR/pr-review-payload.json"
```

- **`event` is always `COMMENT`.** Approving or blocking is the person's call. Add a top-level body only when the change as a whole needs a sentence.
- **If the review is refused**, post the comments one by one to `repos/OWNER/REPO/pulls/PR_NUMBER/comments` with `commit_id`, `path`, `line`, and `side`. Never leave an unsubmitted draft.
- **Read them back.** Fix a literal `\n` or an em dash with a `PATCH` to `repos/OWNER/REPO/pulls/comments/COMMENT_ID`.

End with the review link, each comment's `#`, `file:line`, and first line, and every finding that was held back and why.
