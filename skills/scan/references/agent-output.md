# The JSON for `mode:agent`

Load this instead of the report. The answer is one bare JSON object, with no code fence and nothing around it, because a caller parses it. Also write it to `$RUN_DIR/review.json`, and save the report and `metadata.json` as `references/report.md` says.

```json
{
  "status": "ok | degraded | failed",
  "verdict": "Ready to merge | Ready with fixes | Not ready",
  "run_id": "<run-id>",
  "artifact_path": "<run_dir>/report.md",
  "scope": {"base_sha": "...", "head_sha": "...", "branch": "...", "pr": "<url or null>", "scope_mode": "...", "patch_id": "<id or null>"},
  "intent": "<what the change is for>",
  "ticket": {"id": "ENG-42", "url": "...", "resolution": "explicit", "source": "pr-body"},
  "requirements": [{"id": "R1", "text": "...", "status": "met", "evidence": "src/tax.ts:88", "finding": null}],
  "reviewers": [{"name": "protection-warrior", "job": "correctness", "reason": "always", "status": "ok"},
                {"name": "havoc-demon-hunter-peer", "job": "adversarial", "reason": "peer:codex", "status": "ok", "model": "gpt-5", "independence_verified": true}],
  "findings": [{"#": 1, "title": "...", "severity": "P1", "file": "...", "line": 31, "confidence": 75, "autofix_class": "gated_auto", "owner": "downstream-resolver", "requires_verification": true, "pre_existing": false, "suggested_fix": "...", "first_evidence": "...", "why_it_matters": "...", "evidence": ["..."], "reviewers": ["protection-warrior", "lead"], "corroborated": true, "promoted": false, "requirement": "R1", "validated": true}],
  "actionable_findings": [1, 3],
  "triage_groups": [{"title": "...", "findings": [1, 3], "context": "...", "resolution": "...", "kind": "mechanical | decision"}],
  "pre_existing_findings": [],
  "dismissed": [{"title": "...", "reviewers": ["havoc-demon-hunter"], "reason": "...", "stage": "merge | lead | validator | proof"}],
  "residual_risks": ["..."],
  "testing_gaps": ["..."],
  "coverage": {"size": "quick | full", "merge": "script | manual", "suppressed": {"0": 0, "25": 2}, "demoted_missing_evidence": 1, "promoted": 0,
               "harvested": {"total": 3, "findings": 1, "addressed": 1, "dismissed": 1,
                             "late": 2, "late_checked_at": "2026-09-07T14:32:00Z"},
               "validator": {"batch": 3, "dropped": 1, "degraded": []},
               "proofs": [{"finding": 3, "outcome": "confirmed", "report": "<proof run dir>/report.json", "coverage": "every age from 0 to 150, 2 reached the discount branch", "reason": null}],
               "peer": "ok | not started (<reason>) | no usable output (<reason>) | null",
               "untracked_excluded": [], "notes": []}
}
```

- `status` is `ok` for a quick review that finished, and for a full review when every reviewer and the checker returned and the script did the merge. Otherwise it is `degraded`, with the reason in `coverage.notes`. A quick review has one entry in `reviewers`, named `lead`, and no `validator` or `merge` values: use `null`.
- `actionable_findings` lists the `#`s the caller may apply: `autofix_class` of `gated_auto` or `manual`, and `owner` of `downstream-resolver`. `triage_groups` only sorts findings by theme and is never an apply queue.
- `coverage.harvested.late` counts PR feedback that arrived during the review. It is 0 when nothing new came, and both late fields are null without a PR.
- `ticket` is null and `requirements` is empty when there is no ticket.

A run that stops early returns only this:

```json
{"status": "failed", "stage": "arguments | scope | dispatch | merge | validate", "reason": "<one sentence>", "run_id": "<id or null>"}
```
