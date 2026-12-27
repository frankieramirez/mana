# The report

Load this when the findings are final. Leave out a section that would be empty.

```
## Review: PR #212, flat-rate tax computation

Purpose: replace the tiered tax lookup with a flat rate; exempt accounts must still pay zero.
Ticket: ENG-42 (explicit, PR body "Closes ENG-42").
Review: full. Protection Warrior (correctness), Havoc Demon Hunter (adversarial), Subtlety Rogue
(security: the handler reads an account id from the request), and a checker.
Reviewed 9f3c1e2 against 4b8a770, patch-id 51d0e7c.

### P1: High

#1 Exempt accounts are charged the flat rate. src/tax.ts:31
Why it matters: every exempt customer gets a tax line on the next invoice, because the new code
returns rate * subtotal before the exemption check that used to run first.
Fix: move the taxExempt guard above the multiply, as src/invoice.ts:58 does.
Sure: 100. A run of computeTax with an exempt account returned 8.25.

### Requirements

R1 Tax-exempt accounts still return zero tax: unmet, see #1.
R2 Rate lookup no longer reads the tiers table: met, src/tax.ts:22.
R3 The invoice PDF shows the flat rate: deferred, the PR body leaves it to ENG-43.

### Existing PR feedback

3 items. 1 became #1 (coderabbitai). 1 already addressed at src/tax.ts:2. 1 is not a finding:
github-actions reports coverage with no threshold breached. Read again at 14:32 UTC: nothing new.

### Dismissed

- "Rate should live in config": the checker found it there, src/config/tax.ts:4.

### Coverage

Assumed load: multi-tenant billing service (README.md). Merge: script. Untested: a rate change
while the service runs. Untracked files left out: none. Run files: /tmp/scan-501/20260903-101500-ab12cd34/.

---

### Verdict: Not ready

Fix #1 and the change is ready.

1. P1 src/tax.ts:31: check the exemption before applying the rate.
```

- **Findings** run from P0 to P3. Each says what and where in one line, who is hit and how, the fix or the options, and how sure you are and why. Keep old bugs the change does not touch in their own Pre-existing section, outside the verdict. When several findings share one fix, say which to do first.
- **Name reviewers with their job**, as in `Protection Warrior (correctness)`. A quick review says `Review: quick`.
- **Dismissed** lists every rejection a person might want to overrule, with the reason and who rejected it. Counts are enough for what had no evidence.
- **Coverage** says what did not happen: a reviewer or a second read that failed, a missing checker, a PR comment that arrived late, a proof and its outcome, a ticket that could not be read, tests that are missing, and risks nobody could settle.
- **Requirements** are `met` with a `file:line`, `unmet`, `deferred` when the PR says so, or `cannot tell` with the reason. One unmet requirement on an explicit ticket makes the verdict `Not ready`. On an inferred ticket it is a note.
- **The verdict** is `Ready to merge`, `Ready with fixes`, or `Not ready`, followed by the numbered list of what to do. Someone who reads only that part should know what to do. Do not pad a clean review.
- Use plain ASCII, one `#` per finding everywhere, and `\|` inside table cells. Cite lines instead of reprinting the diff.

The patch-id comes from the same diff you reviewed. In a remote mode, diff the two fetched refs; when that failed, write `patch-id unavailable`:

```bash
git diff "$BASE" | git patch-id --stable | cut -d' ' -f1
```

Save the report as `$RUN_DIR/report.md` and write `$RUN_DIR/metadata.json`. Later passes on the same PR read the patch-id from it:

```json
{
  "run_id": "<run directory name>",
  "branch": "<current branch>",
  "head_sha": "<reviewed head>",
  "base_sha": "<base>",
  "patch_id": "<id or null>",
  "pr": "<url or null>",
  "scope_mode": "local-aligned | pr-remote | branch-remote | standalone",
  "size": "quick | full",
  "ticket": {"id": "ENG-42", "url": "<url or null>", "resolution": "explicit | inferred", "source": "token | pr-body | branch | commit"},
  "requirements": [{"id": "R1", "text": "...", "status": "met | unmet | deferred | cannot_tell", "evidence": "<file:line or reason>", "finding": null}],
  "peer": {"cli": "codex", "model": "<reported model or null>", "independence_verified": true, "outcome": "ok"},
  "verdict": "<verdict>",
  "completed_at": "<ISO 8601 UTC>"
}
```

`ticket` and `peer` are `null` and `requirements` is `[]` when there is none. A requirement read from a control report also carries the `control` record from `references/control-claims.md`.
