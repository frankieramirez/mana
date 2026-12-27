# Trackers other than GitHub

Load this when `Tracker:` in `docs/agents/issue-tracker.md` names anything but GitHub. Ticket ids are whatever the tracker uses (`ENG-42`, `PLAT-42`, a file name).

## Linear and Jira

When the host exposes a connector for the tracker, use it, because it is already authenticated. Otherwise run `scripts/tickets.sh` with the adapter flags. Never mix the two in one run. Inside an Orca worktree, `orca linear` is a connector for Linear.

Through a connector, the operations mean:

- **`next`**: the oldest open issue carrying the ready label, with no assignee and no open blocker, leaving out bodies marked `Work kind: build`.
- **`claim`**: read the assignee, stop if it is someone else, assign yourself, and read it again.
- **After `next` and `claim`**: view the ticket. If it is a build parent, closed, blocked, or missing the ready label, unassign yourself and stop before creating a branch.
- **`reopen`**: leave a ticket that is already open alone, assignee included. Otherwise move it to the first To Do state, else a backlog state on Linear or an In Progress status on Jira, then clear the assignee and read it again.

## Local files

The ticket is a file. `next` is the lowest-numbered ticket file with `Status: ready-for-agent`, no `Work kind: build` marker, and no open `Blocked by:`. Claim it by rewriting that line to `Status: claimed`, then read the file again. If a `Blocked by:` file is still open, set `Status: ready-for-agent` and stop.

## Anything else

Follow the tracker file's Conventions by hand.
