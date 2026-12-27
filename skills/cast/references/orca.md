# Orca worktree card

Load this inside an Orca worktree. Keep the card current. A failed `orca` call goes in the report and never stops the run.

- **Ticket claimed.** GitHub: `orca worktree set --worktree active --issue <n> --json`. Linear: `--linear-issue <ENG-42>` instead. Any other tracker: `--comment "<id> <title>"`, since the card has no field for those. Skip this for a spec path or the conversation.
- **Pull request open and mergeable.** `orca worktree set --worktree active --workspace-status in-review --comment "PR <url>" --json`. On Linear, also run `orca linear attach <ENG-42> --url <pr url> --title "Pull request" --json`, so the pull request shows on the issue before the merge.
- **Stopped early.** `orca worktree set --worktree active --comment "<reason>" --json`.

`orca linear issue <id> --comments --relations --json` views a Linear ticket, `orca linear assignee set` claims it, and `orca linear --help` lists the rest.
