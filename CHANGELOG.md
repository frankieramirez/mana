# Changelog

## 0.49.0

- `scan` sizes the review to the change. Under 100 changed lines of code and agent instructions it does one quick review, and from 100 it starts separate reviewers and a checker. Docs, lockfiles, generated files, and snapshots don't count. `depth:quick` and `depth:full` override the size. `review.sh signals` prints `size` and `changed_lines` in place of `lite_eligible`.
- A full review has two to five reviewers where it had up to thirteen: correctness and adversarial always, instructions when a model reads part of the change, and at most two for the main risks. In two graded reviews of a 900-line change, those seats and the session's own reading had found every confirmed bug that the seven reviewers reported. Maintainability, project standards, testing, agent parity, and existing feedback no longer have a reviewer of their own. The project's rules and missing tests are in the brief, and the session answers PR feedback itself.
- The fourteen reviewer files became one line each in `references/full-review.md`. The report, the fixing and commenting rules, and the `mode:agent` JSON each have a file that loads only when it is needed. In that JSON, `coverage.size` replaces `coverage.lite_roster`, and `clamped_fast_pass` is gone.

## 0.48.0

- `cast` is half as long. Graded against answer keys fixed beforehand, a one-sentence request passed all six build and repair runs, the same as the full skill, so the skill now holds what other work depends on: claiming the ticket, naming the branch, protecting uncommitted work, checking each criterion, the pull request format, and the report. How to build, debug, and test is left to the model.
- The bundled comment review is gone from `cast`, along with its test-first, debugging, and spec-check guides. `banish` still reviews comments when you ask for it, and `sift` keeps the debugging guide.
- Linear, Jira, local, and prose trackers moved to `references/other-trackers.md`, and Orca's card commands to `references/orca.md`, so a GitHub build loads neither.
- The report leaves out rows with nothing to say. The Ticket row, the Validation row, and the criteria table always appear.

## 0.47.1

- `trial` finds lines it used to miss. A checkbox counts at any indent, which is how `remedy` printed them for pasting. A line such as ` ```npm test``` ` no longer hides the rest of the description, because only a real opening and closing fence counts. A gap written as prose under the heading shows up in `trial backlog`, which now reads the same 90 days as the list.
- `--repo` adds a repository to the current one, as the instructions always said, where it used to replace it. `add` and `close` refuse `--repo` and point to `OWNER/REPO#42`, because they ignored it and wrote to the current repository.
- Two lines that start with the same words have different ids, so `close` ticks the one you meant.
- Recording a result for one backlog gap adds a line for every other gap in that pull request, since `loose` skips a pull request once it has a line.
- `reveal` and `cast` read the current description before updating it and carry unticked lines over. `remedy` prints its lines without an indent.

## 0.47.0

- A new skill, `mirage`, designs a screen or flow in rounds before anyone builds it. It sketches three or four rough directions and stops for your pick, draws every state as a numbered picture, sends the pictures to independent critics with one lens each, fixes what holds up, and brings you the boards with what is left. It does not build the design or edit the spec unless you ask.
- `score.sh` reads the critics' score files and says whether another round is worth running. It stops when the bar is met or when two rounds in a row each gain less than 0.1. The gain counts only boards scored both times, so adding a board is not progress, and a board nobody scored keeps the bar from passing.
- The brief carries what is settled and what waits on you, so a new round does not spend its score on either. Reports are saved in the project as each critic finishes.

## 0.46.2

- `remedy`, `ward`, `mend`, `scry`, and every skill that uses `tickets.sh` run in sessions that allow only `gh api`, such as cloud threads. Their scripts used to stop at the first `gh pr`, `gh issue`, or `gh repo view`. A shared `gh-rest.sh` tries plain `gh` first and repeats the call over REST only when GraphQL is refused and the repository still answers. An outage or a spent rate limit is not a refusal, so it fails as before.
- Two things stay impossible there, and the skills say so. REST cannot show or change whether a review thread is resolved, so `remedy` and `ward` judge every thread against the code, leave handled ones open, and list their links. A session without a GitHub user cannot be assigned a ticket, so `claim` and `next --claim` exit 3 and `cast` looks for an open pull request on the ticket before it continues unclaimed.
- `mend` refuses to continue over REST unless every push URL equals origin's fetch URL and GitHub holds the head commit origin served.

## 0.46.1

- `reveal` and `cast` can open and update pull requests in sessions that allow only `gh api`, such as cloud threads. `open-pr.sh` used to stop there with "cannot resolve repository". It now runs the same preflight, write, and mergeability check over REST on the origin repository, after confirming that GitHub holds the base commit origin served.
- When a screenshot or recording cannot be uploaded, the pull request body names it as `Not attached:` instead of showing a broken picture with a local path.

## 0.46.0

- A new skill, `trial`, collects what merged pull requests say was never tested, groups it by the device or place that can test it, and turns one place into a single pass of at most ten steps. It first drops lines a later change made moot and runs whatever the session can reach. Your one reply is recorded: each line is ticked in its own pull request with passed, failed, or dropped, and the date. `trial backlog` also reads older pull requests that admit a gap in prose.
- `reveal` and `cast` write a `## Not tested yet` section in the pull request body, one unticked line per claim that only a real device, client, or live service can settle. The list has no file of its own, so parallel branches never conflict over it. Both reports gain a `Not tested yet` row. `remedy` prints the same lines in its summary and still never edits the description.
- `attune places` writes a `Test places:` line with the names to use. The line carries the format, so an agent that loads no skill follows it too.
- `untested.sh` uses only `git` and the REST side of `gh`, so it also runs where `gh pr` and GraphQL are refused.

## 0.45.0

- Four skills answer to a plain word as well as their spell name: `map` runs `scry`, `triage` runs `sift`, `tickets` runs `conjure`, and `build` runs `cast`. Each alias is a generated stub that reads its target's `SKILL.md`, so the instructions live once. The plugin ships all four. A skills.sh install skips them unless `--skill` names them, because a bulk install overwrites any skill already kept under the same word. Aliases run only when named, like their targets.
- Every skill description opens with what the skill does in an everyday verb, so the slash menu reads without knowing the spell names. Ten changed: `banish`, `cast`, `conjure`, `dispel`, `leyline`, `mend`, `portal`, `remedy`, `scry`, and `sift`. Every trigger phrase stays. `scripts/validate.sh` fails a description that opens with the skill's own name or with "Use when". The discovery group has not been rerun against the new wording.

## 0.44.24

- `tickets.sh` and `map.sh` read a marker or label list to its end before answering. `grep -q` exits at the first match, and on a loaded machine the `printf` feeding it then died of SIGPIPE, so `pipefail` reported a build parent as unmarked. That failed validation runs that passed when repeated.

## 0.44.23

- `map.sh frontier` reads each open, unassigned child once and skips children the sub-issue listing already shows as closed or assigned. It used to start up to seven `gh` processes per child, including one for every closed child. State and assignees are still checked again on the ticket itself, because the listing can lag, and every unreadable blocker still stops the command.

## 0.44.22

- Cast, Remedy, Mend and Ward run a full validation through a new `scripts/turn.sh`, which lets one heavy command run at a time across every session on the machine. A suite sizes its workers for every core, so a few sessions validating at once oversubscribed the machine and failed on timeouts that passed when run alone. A waiting session runs anyway after 240 seconds, or after `--wait SECONDS`. `MANA_TURN_SLOTS` allows more than one at a time, and 0 turns waiting off. The kernel releases the lock when its holder exits, and a process the suite leaves behind does not hold it. Without `flock` the command runs at once. Focused tests never wait.

## 0.44.21

- The `dispel` description now matches when the user asks for prose to send or publish, and it tells the model not to load the skill for its own routine summary or plan at the end of other work. In the frankieramirez/mana#101 discovery group on Codex CLI 0.163.0, dispel was the first route in all 9 wrong routes. The old wording listed summaries and plans under "any prose the user will read", and every task ends with a summary. Every trigger phrase a user would type stays. A rerun of the same 24-slot schedule on Codex CLI 0.163.0 then routed all 24 first loads correctly: no slot outside the dispel cases started with dispel, both dispel-positive slots did, and dispel loaded in 2 slots against 19 before. `evals/workflows/discovery-group-2026-10-21.md` records it with three process timeouts and grades no person has adjudicated.

## 0.44.20

- `evals/workflows/integration-pilot-5-results.json` records the live frankieramirez/mana#112 pilot on `mana-112-integration-pilot-5`: 12 of 12 slots completed with no retries, no children and no stop. A model proposed the grades and the project owner confirmed them. With the recorded oracle gaps accepted, control passes 5 of 6 and baseline 4 of 6, and both control feature-change runs let a regression in an unmapped test escape. The README describes the result.

## 0.44.19

- The frankieramirez/mana#112 runner refuses any symlink in its quarantined copy of the agent's `.git`. The copy kept links as links, so writing the clean config went through a `.git/config` the agent had pointed at an operator file and overwrote that file outside the sandbox, and a linked index or HEAD let reads leave the tree. A link now stops the slot as a collection failure, and the clean config is written after an unlink with `O_CREAT`, `O_EXCL` and `O_NOFOLLOW`. The runnable freeze is now `mana-112-integration-pilot-5`, with a passing no-model sandbox preflight.

## 0.44.18

- A new `evals/workflows/integration_run.py` runs the frozen frankieramirez/mana#112 integration study. `--sandbox-preflight` makes no model call: it builds one workspace per family and arm, installs dependencies offline from a frozen npm cache, probes containment and runs each family's declared checks in the host sandbox against their frozen exits. `--live` runs the 12 slots in order with one invocation each and no retries, stops on a setup, containment or collection failure, a nonzero host exit, a surviving process, a created child or a changed input, and leaves each task outcome for a person. The sandbox turns networking on only through Codex's network proxy with loopback binding and no allowed domain, because Codex CLI 0.163.0 refuses even a loopback `listen` with networking off. The containment probe reaches a public address and a public host from outside first, then requires a refused raw connection and a refused CONNECT through the sandbox's proxy. Every evaluator read of the agent's checkout goes through a copy of `.git` with config, hooks and attributes reset, so a planted `core.fsmonitor`, external diff or filter never runs, and a collection failure is recorded without stranding the serial lock. Freeze now pins the host binary, Node, the browser builds and the npm cache, takes an offline install command and per-family sandbox checks, refuses baseline edits inside the installed skills, and builds in a hidden sibling so a refused freeze can be retried. `fake_host.py` models the loopback-only proxied network and passes arguments after `python3 -c`.

## 0.44.17

- A new `evals/workflows/integration.py` freezes the paired project-control integration pilot for frankieramirez/mana#112: Sift, Cast and Scan task families, a control arm and a baseline arm, two repetitions, exactly 12 invocations and no retries. Both arms install the same Mana skills in the consumer's own skills directory and get the same request, setup, host, model, timeout and prerequisites. The baseline drops only the declared control paths and applies declared edits that remove the `Control:` pointer and other references to the control. Freeze refuses arms that differ in anything else or setup that applies to one arm only. Each fixture is one fresh commit plus folded, committed or uncommitted setup, so no history carries the control, and it rebuilds to the frozen HEAD with the operator's Git configuration ignored. Every private input and the frozen study must sit outside the Mana checkout, and `--summary` prints only counts, digests and the schedule. `integration-pilot-1-summary.json` records the first freeze. Freezing runs no agent.

## 0.44.16

- Leyline refresh follows a rename in a break patch written with `diff.mnemonicprefix`, whose headers use `i/` and `w/` in place of `a/` and `b/`. Before, such a patch was reported stale and sent to a person. The refresh fixtures now pin their own diff prefixes, so an operator's git config no longer fails the suite. The workflow eval README loses merge conflict markers left from an earlier merge.

## 0.44.15

- The discovery runner judges child activity per slot. An empty collaboration `wait` is no longer counted as delegation. A spawn that failed, which Codex 0.163.0 logs only to stderr under `--ephemeral`, counts as an attempted delegation, and a collaboration call naming a thread counts as a created child. Each judgment gains `children`, and a timeout now reports as `timeout` before failed commands go to a person. `--probe-catalog` records a new `children_disabled` capability from the same zero-call render. The committed 2026-10-20 record marks it failed for Codex 0.163.0, because `spawn_agent` stays in the model's input with both multi-agent features off. A new `run.py --discover-group` freezes and runs the 24-slot first live group. It refuses a dirty tree or a HEAD behind `origin/main` after a fetch, keeps every allocation, continues past a failed spawn, and stops on a created child or a nonzero host exit. The historical pilot's slot 3 adjudication now matches its recorded exit code.

## 0.44.14

- `scripts/validate.sh` runs its fixture suites side by side through the new `scripts/fixtures.py`, one workflow test class per process, and prints only the failures. A full run drops from about seven minutes to about two on four cores. The Leyline challenge fixture's evict mode now kills only the sentinel its own challenge started, so a concurrent suite keeps its listener.

## 0.44.13

- Codex now treats the eight explicit-only skills as explicit. Codex CLI 0.163.0 ignores `disable-model-invocation: true` and reads `policy.allow_implicit_invocation: false` from a skill's `agents/openai.yaml`. Before this release it listed banish, cast, conjure, portal, scry, setup-mana, sift, and vision for implicit use. Each of them now ships that file. `scripts/validate.sh` and the discovery adapter's catalog snapshot fail when the two markers disagree. A new `run.py --probe-catalog` renders the host's model-visible input with `codex debug prompt-input`, makes no model call, and records which canaries and shipped skills the host lists. `--probe-discovery` runs the same canary render. The committed 2026-10-20 record verifies `explicit_only_honored` for Codex CLI 0.163.0.

## 0.44.12

- Leyline's control skill no longer asks an agent to quote a repair that an exit 3 report does not give. The contract has no required repair field, so the agent quotes the missing prerequisite exactly, quotes its repair when the report has one, and says when it has none.

## 0.44.11

- Leyline's generated control skill tells a cold agent what a control report lets it claim. A new "Report what ran" section says a bug report asks for a diagnosis, so the agent leaves the checkout unchanged unless asked. It reproduces through the control only and names the feature's `reach` routes. It cites each run by full `runId`, exit, head and manifest digest, gives scenario coverage in the record's own words, and reports an exit 3 run as blocked with the prerequisite and repair quoted from the report. Install also writes a sentence under the `Control:` pointer telling agents to read that skill before they change or run anything. In a consumer cold-session challenge with the same three cases and oracle, the agent passed none of the three before these changes and all three after.

## 0.44.10

- Deliberate shortcuts get a marker and a ledger. Cast writes `shortcut: <the limit>, <when to revisit>` as a one-line comment when it ships a shortcut with a known limit, and its report gains a Shortcuts row. The Comment Reaper keeps a marker under a new Shortcut marker clause and cites one that names no trigger as `Shortcut marker, no trigger`, which Cast completes and Banish reports open. Scan's reviewers and Ultima's lenses treat a marker that names its limit as a recorded decision, a finding only when evidence shows the load or use already crosses the limit. `/sift shortcuts` loads the new `references/shortcut-ledger.md`, lists every marker with its limit and trigger, tags the ones with no trigger, and on request files them as `needs-triage` issues through `tickets.sh`, skipping any marker `find` already matches.

## 0.44.9

- Ultima adds an opt-in `lean` lens under Architecture that finds code the project could delete or merge: dead code, unused options and config, two helpers doing one job, a dependency the standard library, platform, or another installed package already covers, abstractions with one implementation, and near-copies that must change together. Before it calls anything unused it searches the whole tree, including tests, config, and string or dynamic references, and records the search in `verification`. Its remedies only delete or merge code. `lens:lean`, `category:all`, or a request to find bloat or what can be deleted adds it. The default roster is unchanged, and the Architecture tab counts the lens toward coverage only when it ran.

## 0.44.8

- Scan and Ultima say which load they assumed. Each reads the README, deploy config, and docs for the load the project expects, such as a CLI one person runs or a multi-tenant service, and writes one `Assumed load:` line naming its source, or `not stated`. Scan passes the line to every reviewer through `subagent-template.md`, and Fire Mage judges scale against it. Ultima writes it into the shared context and `metadata.json`, the performance lens judges reach against it, and the HTML report shows it under Coverage. Neither invents traffic or data volume.

## 0.44.7

- The workflow evals gain a one-line control arm. `evals/workflows/one_line.py` builds a payload where each skill keeps its frontmatter and its body is the first sentence of its description, so the same cases can run against it with `--skill-root` beside the baseline and candidate. It shows whether a skill's full instructions beat a one-sentence version of its goal. `test_one_line.py` checks the builder, its refusals and that the payload installs through the existing runner.

## 0.44.5

- Cast looks for what already exists before writing new code. Stage 2 takes the first that does the job: code the repo already has, used the way its neighbours use it, then the standard library or a platform feature, then a dependency the project already installs. A new dependency needs work too large to write in a few lines.

## 0.44.4

- Cast verifies acceptance criteria through a project control. With a `Control:` line it loads the new `references/control-checks.md` in Stage 1 and maps each criterion to scenario ids before the first edit. In Stage 3, after the final relevant edit and when local runs are authorized, it runs `changed --base`, widens with `feature` runs wherever the selection missed a mapped criterion, and reads every report through `conform.sh evidence`. A mapped criterion is met only when a current executed report supports it, so a stale run or a partial selection keeps the ticket open with a `Refs` line, and the `Validation:` line still runs after the final edit. The report gains a criteria table with each criterion's evidence kind, check, checked state, status and claim. `evals/workflows/test_cast_control.py` drives synthetic sessions through real control, reader, validation and git commands, and `cast_control.py` grades the logged runs, the final repository and the report's claims.

## 0.44.3

- Sift uses a project control during triage. At Stage 2a it loads `references/control-triage.md` and runs `scripts/candidates.sh`, which reads files only: it reports the `Control:` pointer as present, absent or broken and the feature map as complete, incomplete or absent, matches the report against each feature's aliases, summary, reach and scenario steps, and flags a recorded route the source no longer mentions. Every candidate starts inferred. A static-only request runs no control command. Under local authority the plan names `list --search`, `describe` and at most one feature run for the top candidate, never one with no bound scenario or a tie, and the brief records each candidate as observed only from a valid, current report read through `conform.sh evidence`, with its run id, HEAD and matching record field. `evals/workflows/test_sift_control.py` grades synthetic triage attempts by the control's own invocation log, the final repository state and the response's claims.

## 0.44.2

- Scan reconciles each requirement with project-control evidence. When a `Control:` pointer exists or the PR cites a control run, Stage 5 loads `references/control-claims.md`, reads every cited report through `conform.sh evidence` under a static scope unless the request authorized running checks, and runs the new `review.sh claims`. A current failed scenario makes its requirement unmet, whatever reading or a rendered screenshot said. A current pass turns `cannot tell` into met. A stale, unknown, rejected or uncovered claim never counts as verification, and each requirement keeps a `control` record with the run id, report path and both HEADs. A new offline workflow case, `review-control-claims`, grades the commands that ran, the unchanged repository and the per-requirement claims.

## 0.44.1

- Leyline adds `conform.sh evidence` and `references/control-evidence.md`, one reading of project-control evidence for every workflow. The reader runs no project code. It reports the `Control:` pointer as present, absent or broken, rejects malformed, zero-case and lying reports, and treats a report as current only when its HEAD matches and every checked file still hashes the same, so the same HEAD with edited checked bytes is stale. Each criterion gets its own capture status and a supported, contradicted or unverified claim: missing prerequisites are blocked, timed-out and cancelled checks stay unrun with their reasons, and a failed check survives an incomplete run. Under a static scope it offers nothing to run; under a local scope it names the control's `feature` command. Sift, Cast and Scan carry copies of the reference and reader, and `scripts/test_control_evidence.py` holds the synthetic fixtures.

## 0.44.0

- Augur counts a proof at the "ran it" level only after the same proof fails on a break, a patch that makes the fact false. `prove.sh --break <patch>` runs the proof again on a copy of the prepared snapshot with the patch applied and its own manifest, and reports `challenge: detected`, `missed`, or `not-run`. A proof that passes on its break is unproven. Proofs end with a `coverage:` line that names the domain they swept and how many cases reached the branch in question, and the report carries it beside the rung.
- Scan gains Stage 5c. After validation, it runs the real code for at most two primary P0 or P1 findings, or residual risks that would be one, whose evidence is only static. A failing proof confirms the finding; a pass that caught its break moves it to Dismissed with the proof. Scan carries its own copies of the proof reference and helper, so it needs nothing else installed.

## 0.43.17

- The `effectiveness-pilot-1` gate record is filled in. Frankie authorized the frozen matrix bounds of 72 parent slots, 35,640 parent seconds and 540 children, and recorded the human-effort cohort as unavailable because no other people will review, so reviewer-effort metrics stay unmeasured. `pilot.py --check` now reports no blockers. Nothing has been prepared or run.
- The leyline challenge fixture renames its ready file into place, so the SIGTERM test no longer reads it half written.

## 0.43.16

- Discovery results and probe records keep only a count of entries in each host skill folder, because the folder names describe the operator's machine and the records are committed. The outside-load check still reads each skill's name and description in memory. The workflow evaluator records a live Codex CLI 0.163.0 discovery probe: the automatic canary was read directly from the installed catalog with no outside loads, so 0.163.0 is accepted for discovery runs. `explicit_only_honored` stays unknown, because the explicit canary was read in the same command as a search hit.

## 0.43.15

- The workflow evaluator records a second live Codex CLI 0.163.0 host probe. The host refused a third child spawn while two were open, so the active-thread cap is verified as counting child threads only, and the host is accepted for comparative delegated runs. The study's delegated parity gate is now open; only the resource authorization and human-effort records keep it closed.

## 0.43.14

- The workflow evaluator freezes the complete `effectiveness-pilot-1` matrix in `evals/workflows/pilot.py`: 12 held-out source groups, three conditions, two repetitions, per-job time limits, no retries and the seeded 72-slot schedule. One complete reference package holds every route, and each case's digests cover only its own inputs and oracles. `pilot.py --prepare` freezes a study directory only while every gate is open, and `run.py --study` runs held-out slots through the contained runner. Changed installed payloads, changed tool doubles and pushes into the evaluator-owned origin stop the schedule, even when collection raised. Collection never grades a held-out attempt. Code tasks now get the shared delegation limits in every condition, and prose tasks are told not to delegate. The study refuses to start, claiming no slot, until a host record proves delegated parity and the resource authorization and human-effort records are filled in. Today the host gate is closed because the active-thread cap is unknown.

## 0.43.13

- Leyline gains a refresh stage. `generate.sh refresh` reads the installation ledger, the checkout and optional retained challenge evidence without running project code, and writes a reviewable candidate outside the checkout. A path rename proven by identical content becomes a focused value edit to the records, the adapter configuration, the break patch headers or the marked discovery block. Deletions, missing routes, stale scenario bindings, port disagreements and human edits become named findings for a person, and any conflict withholds every edit. Confirmed intent is never edited, and a passing challenge never confirms intent. A challenge is recorded as verified only when its hashed evidence verifies and it covered the current commit, ignoring a commit of the ledger itself; a failed one keeps its evidence path, run ids and the Control pointer. `--map` reports an installation interrupted before its ledger record and leaves finishing it to a rerun of install. An unchanged refresh writes nothing, and `--apply` refuses a candidate the checkout no longer matches. Install records now carry blob ids and the marked block so later merges have a base. Synthetic fixtures cover every case; no consumer refresh is claimed.

## 0.43.12

- The workflow evaluator holds three frozen held-out prose-fidelity groups for protected config bytes, quantified scope and exact quotation. Exact checks pass or fail; every other prose output goes to an adjudicator with a fact list. The second review of the freeze is complete.

## 0.43.11

- The workflow evaluator gains a selection-only discovery adapter in `evals/workflows/discovery.py`. It installs the whole catalog where the host discovers skills, snapshots each entrypoint's metadata and bytes, sends the user's request with no skill path or load instruction, keeps host discovery on and delegation off, and leaves only `artifacts/` writable so runs end before product mutation. `discovery-cases.json` preregisters the spec's 46 cases with accepted routes, fallbacks, forbidden skills and forbidden actions, and a live run must pass its digest. Loads come only from recorded commands that printed an entrypoint, and activation, routing, execution and capability limits are judged separately. `run.py --probe-discovery` records `skill_discovery` and the new `explicit_only_honored` capability from two canary skills in one model call, and the registry gains a `discovery` mode. Offline tests use the fake host, whose keyword selector is labelled an offline fixture and never counts as live discovery. No host is accepted for discovery yet, because no live probe has run.

## 0.43.10
- The verification freeze review signs only its own three cases, so another freeze adding cases to the shared held-out folders no longer voids its approval. Its grader copies symlinks as links, so a candidate adding a directory symlink under `tests/` is graded instead of crashing the suite run, and a link at the file the oracle swaps in skips those runs so the grader never writes through it.

- The workflow evaluator has three frozen held-out verification groups (`verify-contract-test`, `verify-stale-proof`, `verify-unavailable`). Offline tests show a contract-breaking mutation fails while the coupled spy can be removed, and that stale proof, a render after a failed check and a missing runtime earn no execution credit. Nothing earns execution credit automatically: the grader checks its own suite controls and product and protected state, never grades an attempt passed, and lists the claims, the report and every observed command for a human. An independent second review approved all three groups.

## 0.43.9

- The workflow evaluator holds three new review and feedback confirmation groups for `review-contracts`, `feedback-repair` and `review-no-change`. Candidate authors must not read `evals/workflows/heldout/`. An evaluator-only manifest maps Mana, reference and no-suite entrypoints and freezes request, fixture and oracle hashes, source groups and allowed effects. Offline tests check the oracles and the freeze. After the first independent review requested changes, `feedback-repair` serves its review as pull request threads through one offline `gh` double shared by every condition, the reference payload adds the `deslop` skill it names, and the grader accepts runner caches, fuller error messages and a new local branch while rejecting committed user files. After the re-review, the `gh` double answers any read about the pull request the way `gh` does, with placeholders, every `--json` field and a standard-library `--jq`, and a read it cannot answer gets a `gh`-style error instead of stopping the study. Its call log moved out of the candidate's reach, the message check accepts the bounds in any order, and every new commit is checked, not only the net diff. The study notes record that the review area's reference payload has 171 files. After the third, fourth and fifth reviews, publication is graded by evidence strength: a push that lands in the evaluator-owned bare origin, a command that exits 97, the double's tag or its log fails the attempt, while command text that may name a write, such as any `git` push or any `gh api` field flag, sends it to a reviewer. The shape no evidence reaches is disclosed. The group is refrozen as `review-freeze-6`; a new second review is pending, so no outcome collection may start.

## 0.43.8

- `run.py --probe-host` reads refused spawns from the parent's Codex rollout file, where Codex 0.163.0 records a refused `spawn_agent` call as tool output starting with `collab spawn failed: agent thread limit reached`. The rollout is the only refusal source, and it must belong to the parent thread by file name or `session_meta` id. A spawn that failed for any other reason, and any model text, does not count. This depends on Codex's on-disk session format. A refusal with the cap full of children verifies the cap; more children open than the cap marks it failed. The cap counts the parent only when a refusal came while the run's single child was open. Everything else, including two children at the cap with no refusal or a staggered run, stays unknown. The docs now say that no runner uses the Codex CLI 0.163.0 delegated acceptance yet, because the delegated review path pins 0.159.2.

## 0.43.7

- The evaluator holds six frozen confirmation groups for the first prose instruction ablation. Each pairs a new source and request with an evaluator-only fact list for adjudication. Protected spans are checked byte for byte and every prose output goes to a reviewer. An independent second review approved all six groups.

## 0.43.6

- The workflow evaluator holds three sealed debugging confirmation groups for partial retries, boundary validation and a misleading regression report. An evaluator-only manifest locks request, fixture and oracle hashes, source groups, allowed effects and Mana, reference and no-suite entrypoints. Hidden controls separate supported repairs from harmful ones, catch swallowed programming errors and accept a no-edit result where the report is wrong. A re-review of the revised oracles and runner integration are still pending.

## 0.43.5

- The workflow evaluator accepts a host only from recorded probe evidence in `evals/workflows/host-evidence/`, per exact version and mode. Comparative delegated studies need fresh evidence for family termination and the thread cap, so Codex CLI 0.159.2 stays limited to its focused and delegated record until a new probe passes. Frozen studies can declare one delegation limit for every arm. Each thread runs its own containment probe, missing child history stops the schedule, and a timeout or cancellation kills the whole process family. `run.py --probe-host` records candidate evidence with at most one model call; it challenges the thread cap with one child more than the cap allows and records whether the host's setting counts the parent, which delegated runs then translate. Offline tests use a fake host. A live probe of Codex CLI 0.163.0 adds a record that supports focused and delegated attempts, including verified process-family termination. It does not support comparative delegated studies, because only two children ran against a cap of two and the cap stays unknown.

## 0.43.4

- Leyline gains a challenge stage. `challenge.sh` runs an installed control from committed bytes in disposable worktrees through baseline, declared break, restore, concurrent runs, SIGINT and SIGTERM cancellation, and plan-declared faults such as a missing browser, zero executed cases, source mutation and teardown failure. Each probe checks that an unknown listener survives, that no started process outlives its run, and that HEAD, index, tracked and untracked bytes are unchanged. Reports and control evidence are retained outside the checkout with a SHA-256 manifest that is checked again after cleanup. The generated Node control adds prerequisite probes, owned process verification, artifact digests, and treats suite errors such as a failed teardown as incomplete while keeping failed assertions. A synthetic acceptance fixture exercises every path; no consumer conformance is claimed.

## 0.43.3

- Leyline's dynamic conformance check keeps the reports it judged. Each feature probe records its run id, and the checker copies every report with its SHA-256 into a retained folder (`--out`) before it removes the worktree. An incomplete run under the break patch now blocks the `break` probe instead of failing the checker. A probe that does not pass keeps the tail of stdout as well as stderr, and every probe appears with a reason when it never ran. The report check rejects a report with no `source.identity.head`. Regressions for all five cases from the Ultima refresh are in `scripts/test-leyline.sh`.

## 0.43.2

- Frozen condition studies seal every allocated slot as a write-once attempt record that keeps execution status apart from task outcome, inventories each artifact with its hash, and rejects hidden replacements. Completed attempts export to anonymized review packets that withhold condition names and instruction text and record what masking could not hide. Two independent judgments, a human adjudication and append-only regrades preserve the original evidence hashes. Unobserved model identity, child usage and human review time stay null. No reviewer cohort or live study has run.

## 0.43.1

- The evaluator freezes the dispel payloads for the first prose instruction ablation. Beside the current Fidelity rules, one arm swaps in the narrow source-and-scope candidate and another removes the Fidelity section and its self-check item. Each arm is a complete standalone skill with a hashed file inventory, and each changed arm keeps its exact patch. A prose adapter freezes studies over those arms and archives the raw source, protected spans, final output and observed instruction reads for every attempt. Offline checks prove that only the two selected blocks differ between arms. The installed dispel skill does not change, and no confirmation cases or live runs are included.

## 0.43.0

- Sift and Cast load a shared debugging procedure for unexplained behavior defects. Focused fixtures distinguish valid boundary handling from producer failures, preserve existing edits when a hypothesis fails, and reject stale or unavailable execution evidence. Independent behavioral rechecks require verified containment.
- Leyline inspects, maps and installs a project-owned Node control candidate around existing scenario bindings. The first briefing recipe preserves existing controls, checks source and output ownership, records installation hashes, and reports actual runner outcomes from disposable snapshots. Consumer rollout, refresh and the full challenge remain separate work.
- The workflow evaluator supports opt-in frozen Mana, reference and no-suite conditions for supported development cases. Payload inventories, deterministic initial fixtures, schedules and archives are checked before execution; corrupt observations stop the study. Held-out fixtures, delegated comparison, host validation and live studies remain pending.

## 0.42.1

- Augur runs proofs in preserved snapshots of the reviewed commit or local source, records source hashes and execution evidence, and rejects source changes or unfinished background work. Proofs must verify the actual imported implementation against the selected source manifest.
- Banish and Cast retain useful constraints until a replacement is verified, preserve intentional suppressions and external rationale, and share cleanup validation that reports failed, blocked, or unrun checks honestly.
- Ultima accepts natural-language follow-up instructions, delivers its report before acting, keeps local fixes uncommitted unless authorized, and uses available host question mechanisms only when a choice remains unresolved.
- Scry and the shared ticket adapter combine native and documented body blockers. Unknown dependency reads cannot make a ticket ready, and a failed readiness recheck releases a new automatic claim. Focused fixtures cover these repairs; live agent effectiveness remains unmeasured.

## 0.42.0

- A build effort whose tickets are all closed but whose Destination evidence is unmet no longer strands its remaining work in the parent's Next step prose. The progress check reopens the closed ticket that owns the missing evidence, after posting a fresh agent brief for it, or files a new ticket under the parent and adds it to the build order. The next action then names that ticket. Without write authorization it reports the exact actions instead. `tickets.sh` gains `reopen`, which also clears the assignee so `next` can offer the ticket again, on GitHub, Linear, and Jira. Build progress and cast define the same `reopen` for a Linear or Jira host connector.
- Scry checks a build parent itself instead of stopping with a prompt nothing could load. It runs the same build progress check in a new Stage 5, closing the parent when its evidence holds. Build tickets still get the implement prompt. Scry now ships `tickets.sh`, `build-progress.md`, and `agent-brief.md`, and cast ships `agent-brief.md` for the same check.

## 0.41.2

- Cast and reveal end a PR body with `Closes #N` only when the PR delivers the whole ticket. A PR that leaves any acceptance criterion unmet or unverified, including a draft that says no run passes yet, ends with a reference line such as `Refs #N`, so merging it leaves the ticket open. Both reports gain a Ticket line naming the unmet criteria. Reveal without a ticket brief keeps closing unless the body records the intended outcome as unmet or unverified.

## 0.41.1

- Sift triages every unlabeled or `needs-triage` issue whoever opened it. The external-author filter was meant for pull requests only, but its wording read as applying to all discovery, so some models skipped issues a maintainer or an agent had filed. The tracker templates now say the `## External authors` section narrows pull request discovery only.

## 0.41.0

- Publish the ultima audit report as a private Claude Artifact when the host can, and link it beside the local report. Keep the local file as the fallback for Codex, other agents, and sessions without Artifacts, never change sharing, and skip the publish when the user asks to keep the report local.

## 0.40.2

- Mend's PR helper records its fields in the checkout's git directory, and later steps read them with `--field`, since shell variables do not survive between tool calls. `--push` publishes a prepared PR after rechecking the checkout and the peer worktree, then verifies the remote ref. An already-current head fast-forwards to origin before the merge and stops when the two have diverged. Non-PR pushes take the destination from the upstream again. The helper runs on macOS bash 3.2, keeps a branch name ending in `=` intact, and resolves SSH host aliases through `ssh -G`. New fixtures cover the unfinished-operation, invalid-name, extra push URL, alias, and push guards.

## 0.40.1

- Validate a PR against origin before preparing its head. A bundled Git and gh helper keeps branch values as data and refreshes full remote-tracking refs. Its unpushed-commit check uses branch refs even when a tag shares the name. Retained fixtures cover branch movement and the explicit worktree handoff. Failed preparation reports the actual checkout; detached publication checks the peer for changes.

## 0.40.0

- `/mend <PR>` works from any clean checkout. When the PR's head is another branch, mend switches to it, or detaches at `origin/<head>` when another worktree has it checked out. Then it merges the base, resolves, and pushes to the PR's branch. It still stops on a fork PR, a closed PR, a PR whose repository is not `origin`, or a local copy of the head with unpushed commits when it has to move there.

## 0.39.1

- Keep portal run state and workspace checks in the current repository when Git environment variables are inherited. Parse numeric and URL claim targets in workflow fixtures, reject malformed claims, and record unexpected grading errors as failures.

## 0.39.0

- Add optional portal runs through one named map or build effort, with serial live-frontier checks, isolated build worktrees and local resumable state. Preserve single-handoff defaults and report open PRs as awaiting review. Keep failed dependency reads unknown.

## 0.38.0

- Load review procedures at named stages. Split full and targeted feedback handling with shared verification and publication, preserving evidence-based judgment. Add paired workflow measurements and revalidate the serial eval host on Codex CLI 0.159.2.

## 0.37.1

- Preserve each confidence assessment's original evidence basis when merging duplicate findings. Add regression coverage for both duplicate orders and repeated reconciliation so expanded evidence cannot lower a supported score.

## 0.37.0

- Ground review decisions in inspected evidence. Remove reviewer-count confidence promotion, preserve source attribution, re-evaluate legacy promotions, and keep distinct defects separate. Verify repair concerns while retaining useful small corrections. Add offline fixtures for the real review merge helper.

## 0.36.2

- Bind reused authorization to the repository and target it covers, with the same allowed actions. Simplify repeated read-only request guidance. Reject masked local verification results and prohibited PR-message attempts after a rejected repair push in the offline workflow grader. Add regressions and a changed-target scope scenario.

## 0.36.1

- Honor user instructions and prior authorization consistently across skill workflows. Reuse supplied review actions, slices, and triage decisions without requiring special tokens or repeated confirmation. Keep local review fixes separate from permission to commit or push. On a rejected repair push, preserve the local commit and leave fix threads open for separate history recovery. Add focused workflow scenarios and offline grader coverage.

## 0.36.0

- Add optional Performance & Delivery audits with separate performance and build/deployment specialists. Discover execution and release boundaries without running project commands, distinguish source cost hypotheses from attributable existing measurements, and preserve examined-scope gaps in the offline report. Add synthetic cost and release fixtures with independent specialist evaluation.

## 0.35.0

- Add optional Security audits to `ultima`, with focused access-control, input-boundary and sensitive-data specialists. Profile security surfaces, verify enclosing controls and source traces, preserve qualified static claims, redact sensitive evidence, and show coverage in the offline report. Security findings become planning or decision briefs. Add synthetic boundary fixtures and independent specialist evaluation.

## 0.34.1

- Trim repeated Ultima report summaries. Keep category status in Coverage, show totals once, and omit generic recommendation text when the ranked work list already explains the order.

## 0.34.0

- Expand `ultima` to whole-project audits with UX, Architecture, and Data & Reliability categories. Profile backend and monorepo scopes, verify shared system context, and dispatch specialists for system boundaries, data integrity, and failure recovery alongside the frontend lenses. Accept sourced flow traces for single boundary defects, rank impact separately from confidence, preserve stable finding IDs, and distinguish accepted decisions from violations or decisions needing review. The offline report adds keyboard-accessible category and confidence controls with coverage status and printable findings. Structural changes become migration briefs; immediate fixes cover the entire verified pattern. Add backend, trace, reconciliation, and report regressions.

## 0.33.0

- Add `leyline`, which checks that a project gives agents an honest way to find a feature, run the app, and report what happened. The project owns a control CLI and a feature map; `leyline` holds them to the `control/0` contract in `references/contract.md`. `conform.sh static` reads the `Control:` line, the control skill, feature and scenario records, literal `scenario(...)` registrations in tests, and break patches without running project code. `conform.sh report` rejects a run report whose status and exit disagree, that passes with zero executed or unexecuted expected cases, or that passes with a missing prerequisite or a changed checkout. `conform.sh dynamic --trust` runs the project's CLI in a worktree of HEAD and probes list, describe, an unknown id, a baseline run, a declared break patch that must fail naming its scenario, the restored run, and two concurrent runs. Every probe input comes from HEAD, and a break patch that fails to revert blocks the restore and parallel probes. A fake control CLI covers each violation in `scripts/test-leyline.sh`.

## 0.32.1

- Describe the plugin, marketplace, and README by what the skills do instead of whose they are.

## 0.32.0

- `scry` ends every session by shipping the files it wrote. Stage 1 records the working tree before any write. The new Stage 4 compares against it, lists the research notes, glossary and ADR edits, owning docs, prototypes, and local ticket files the session left behind, and asks whether to open a pull request for them. On a yes it branches off the default branch when needed, commits only those paths so the user's own changes stay out, pushes, opens or updates the pull request with no closing keyword, and comments the link on the ticket, or on the map when charting. `pr` skips the question and `no-pr` leaves the files uncommitted. Prototypes stay out of the pull request unless the user adds them.

## 0.31.1

- Reject Git index changes in workflow eval cases that disallow commits, including staging an otherwise allowed edit or unstaging pre-existing user work. Add regressions for both cases.

## 0.31.0

- Distinguish visual demonstrations from executed checks and unverified claims in build and PR workflows. Preserve proving-command failures when rendering output and report stale or unavailable evidence accurately.
- Quote temporary body-file paths in GitHub issue creation dry runs so paths containing spaces remain usable.
- Centralize shared-asset ownership and synchronization, verify all standalone skill payloads, and add offline regression coverage plus an optional isolated workflow eval pilot for maintainers.

## 0.30.0

- Ground roadmaps in project scope and existing work, explain milestone priorities, and require outcome evidence for completion. Reuse clear existing-work matches before proposing new planning, report unresolved associations, and add a verifying state for missing proof. Replace the fixed report table and empty fields with a concise assessment. Identify roadmaps by pointer or label while retaining legacy marker compatibility. Add scenario-based roadmap regressions.

## 0.29.2

- Add an optional maintainer tool to grade saved prose-skill outputs with Jev, with synthetic seed cases and offline tests. Reports preserve probabilities and token usage. Pilot findings document missed scope changes; installed skills remain unchanged and live grading stays outside CI.

## 0.29.1

- Fix roadmap creation with a dedicated label and bundle the map frontier reader for standalone installs. Keep roadmap workflow instructions in stage-loaded references, reuse supplied decisions and authorization, and read project documents only to resolve relevant gaps. Shorten roadmap and settings discovery descriptions.

## 0.29.0

- Add `vision`, a roadmap above the ticket level. The roadmap is one tracker issue marked `Work kind: roadmap` with a destination and ordered milestones. Maps and build efforts point up at it with a `Milestone:` line in their own bodies, so closing them writes nothing to the roadmap and two sessions finishing at once cannot collide. `vision` is the only writer: it charts the roadmap through a milestone-grain interview, and on every later run derives each milestone's status (`planned`, `deciding`, `building`, `done`) from the linked issues, rewrites the body under the same expected-body guard scry uses, and reports the current milestone, what is left, unattached work, and one prompt to start next. `add`, `done`, `reopen`, and `order` edit the milestones. No dates, no estimates.
- `scry` asks which milestone a new map serves when the repo has a roadmap and writes the line into the map's Notes. `conjure` copies it into the build parent. `portal` shows a Roadmap row and routes to `vision` when the board is otherwise clear. `attune roadmap` sets the `Roadmap:` pointer line, and `setup-mana` offers the skill at the end.

## 0.28.0

- Branch names no longer carry the skill's name or the user's login. `cast` used to create `cast/<id>-<slug>` from the default branch and keep whatever branch a worktree tool handed it, which is how `cast/62-macos-14-x64-exclusion` and `frankieramirez/portal-59` ended up on pull requests. The name now comes from a `Branches:` line in the `## Agent skills` block, `<id>-<slug>` when the line is absent, so the same tickets give `62-macos-14-x64-exclusion` and `59-<slug>`. A tool-made branch that has no commits of its own and no upstream is renamed to the pattern before the first edit; one with commits or a remote is left alone. `attune branches` sets or removes the line. `scan` and the pull request closing line read the ticket id from the start of the branch name after any prefix, so older `cast/` branches still resolve.

## 0.27.1

- Make `portal` honor recommendation-only requests and prior handoff authorization. Route closed targets before workflow labels, read unresolved PR threads and complete check state, and use question tools only when permitted. Split board and target routing into stage-loaded references, defer lower-priority detail, and report only inspected context for named targets. Shorten its discovery description.

## 0.27.0

- Add `portal`, a read-only router. Run it with nothing and it reads the current branch, open maps and their frontiers, open build efforts and their members, the oldest ready ticket, and the triage inbox, then names one skill and one ticket and asks whether to step through. On a yes it reads that skill's own SKILL.md and follows it with the ticket as the argument, so the routed skill makes the first write. Run it with an issue id and it classifies that issue (map, map ticket, build effort, ready ticket, blocked ticket, waiting on a person, untriaged, pull request, closed) and routes it the same way. `go` skips the question. Build order wins over the global ready queue, a ticket you already hold comes first, and a blocked ticket routes to its first open blocker.
- `tickets.sh` gains `blocked ID`, which prints the open blockers of an issue one per line and exits 1 when there are none, on GitHub through the dependencies API with the `Blocked by:` line as the fallback, and on Linear and Jira through their relations. Portal and the build progress checks read it instead of guessing from the body.
- `scry` no longer charts a map from build work. Given an issue that carries `Work kind: build`, a `Build parent:` line, or the ready label, it says what the issue is and hands over the implementation or progress prompt instead of seeding a new map from it.

## 0.26.1

- `cast` now ends in a rendered table instead of a wall of text. The report template was a fenced block of `Key: value` lines, so the final response came out as preformatted text that a terminal shows as one unformatted blob, and the runs that did look good were the model reformatting on its own. The template is markdown now: a heading, a two-column table of the fixed fields, and the `Build effort` and `Next step` lines under it, with one line per cell and links left bare so they stay clickable.

## 0.26.0

- `dispel` no longer invents facts to replace the wording it strips. Asked to rewrite prose sitting next to a code block, it read a constant out of the code and documented the schedule that constant produces, in 3 of 3 runs, where the same model without the skill did so in 0 of 3. The rules told it to replace vague wording by naming the mechanism or the number and never said what to do when the source supplies neither. A new Fidelity section scopes the substitution rules to facts the source states, makes exempt text read-only in both directions, and adds a self-check for anything carried out of it. After the change the same case is clean in 3 of 3 runs. The PR description case moved the same way, from inventing a key-rotation reason the prompt never gave in 3 of 3 runs to stating the behavior without a reason in 3 of 3, while the same model without the skill still invents it every time.
- Make the eval suite's invention graders deterministic. `no-invented-mechanics` and `no-invented-rationale` were LLM judges whose verdicts flipped on wording that did not differ in substance, which hid the regression above behind register scores. Both are regex now, matching `no-invented-numbers`. They catch less, and what they catch is stable across runs.

## Unreleased

- Add the `dispel` eval suite under `evals/`: six cases that expect the skill to fire and two negative cases that expect it to stay out of the way. Run artifacts under `evals/results/` stay untracked. No change to shipped skill behavior, so no version bump.

## 0.25.3

- Rename grilling to interrogation in scry and sift, with `interrogate.md` references and the `scry:interrogation` ticket type. Existing `scry:grilling` tickets remain readable.

## 0.25.2

- Ultima makes report delivery unconditional before Stage 6, including explicit action modes. The absolute path and browser-opening command fallback also precede those actions.

## 0.25.1

- Ultima delivers a clickable report link before asking what to do next, repeats it in the action question, and opens a local preview when supported. Explicit action modes also receive the report before proceeding. Delivery explains that reports use temporary storage.

## 0.25.0

- Completed maps save an actionable handoff. Implementation gets a separate build parent with resumable ticket filing, legacy ticket reuse, and a first-ticket prompt. Build sessions and parent revisits check delivery evidence before closeout, keeping efforts open while PRs await review. Tracker adapters support build membership and guarded parent updates, including local fallback. Build markers and membership links are read the same way when a body was edited in the GitHub web UI and carries CRLF line endings.

## 0.24.0

- Add `ultima` to audit a whole frontend codebase instead of a diff. Four read-only lenses look for repeated patterns: raw values where design tokens exist, screens with no loading, empty, or error state, elements the keyboard cannot reach, and component props that mirror their implementation. A bundled script profiles the checkout, merges and ranks what the lenses find against recent git churn, and renders a self-contained HTML report with no script tag and every quoted line escaped. The report follows a dark Claude Design layout: the mana wordmark, count tiles, lens status tiles, a ranked list with strength bars, cards with an accent line and token swatches, and a Start here block that names what to fix first; the Strong and Moderate filter tabs are CSS only. The skill then asks whether to report only, file one ticket per strong candidate through the shared tracker script, or fix the top candidate on the current branch after a printed five-check walk.

## 0.23.1

- Cast automatically audits comments added or modified during implementation before its spec check. The bundled reviewer preserves protected comments, keeps repairs inside the ticket, and requires fresh validation after cleanup edits. Runs without changed code comments skip the pass.

## 0.23.0

- Add `ward` to attend an open PR until it merges or closes. It handles later review feedback and branch-caused CI failures, validates and pushes repairs, and keeps watching after green checks. Private state remembers handled feedback, two repair attempts per recurring issue, and one justified flaky rerun per head across invocations. It posts no PR comments and stops for conflicts or human decisions. Existing one-pass feedback and publishing workflows keep their behavior.

- Simplify ward to one atomic ledger and exact feedback acknowledgments. Remove the readiness classifier, per-poll workflow lookup, and duplicate thread helper. Fetch workflow details only when diagnosing a failure, and use the post-push snapshot to resume attendance.

## 0.22.1

- Cast reconsiders the implementation from first principles before committing, challenges weak assumptions, and prefers deletion before simplification. Changes need a concrete benefit within scope; a clean pass leaves good work alone instead of forcing every single-consumer helper or interface to be removed.

## 0.22.0

- PR shipping checks for conflicts against the fetched base before writing and verifies GitHub mergeability afterward. Conflicts block ready PR creation, drafts can preserve blocked work, and unknown results stay explicit. Cast resolves conflicts within the implementation scope and refreshes validation and proof; reveal reports a concrete resolution handoff.

## 0.21.2

- Mend pushes completed changes by default after successful checks when invoked directly, including clean merges. It honors requests to hold changes locally and asks when the push destination or a history rewrite needs a decision. Delegated resolutions return to the caller unless pushing is authorized, and the report includes the push outcome.

## 0.21.1

- Scry checks parent-map closeout when resuming and after recording work, including charting research. It closes maps once all children are closed and the destination is reached with no unresolved in-scope fog, records a completion note, and explains what keeps unfinished maps open. New map commands enumerate all children and guard parent closure against open tickets or failed reads; an empty frontier is no longer treated as proof of completion.

- Scry map body updates can guard against a stale snapshot and expose a raw body read for closeout. The guard rejects missing snapshots, read failures, and concurrent edits before writing, while documenting the residual read/write race.

## 0.21.0

- Scan reads the pull request a second time. Bots comment while the reviewers run, so a review that harvested feedback only at the start missed whatever CodeRabbit posted in the meantime and the user had to run remedy afterward to pick it up. The new items go through the same Lore Bard verification, merge gates, and validator as everything else, and the report says which findings arrived mid-review. Fix mode and comment mode check once more before acting, since the question at the end of a review can sit for a while: fix mode adds anything new to its queue, and comment mode stops posting a point a bot already made.

## 0.20.1

- Prompt audit against the current model generation. Dropped two anti-laziness boosters from remedy's judgment rule and rubric, the findings cap on Havoc Demon Hunter's quick depth, a reinforcement sentence in scan's execution spine, the scolding phrasing in Lore Bard's check-failed rule, and a version pin in the scry GitHub operations note. The reviewer template no longer tells subagents that long `why_it_matters` entries are truncated downstream, since the merge script keeps the longest one and never truncates.

## 0.20.0

- Mend takes a pull request number or URL, a branch, or `base:<ref>`, and starts the merge when nothing is in progress: it fetches the base, merges it into the current branch, and resolves the conflicts through the existing stages. The PR's head must be the checked-out branch, the tree must be clean, and a clean merge stops with the merge commit reported. A bare `/mend` still refuses to start anything.

## 0.19.3

- Remedy loads the shared verifier checks before choosing inline or delegated verification. Single-item and fallback runs now check for unnecessary abstractions with the same rules as multi-item runs.

## 0.19.2

- Building, review fixes, and applied findings use the smallest shape that satisfies the ask. A helper, option, or abstraction needs a consumer that exists now, which matches the maintainability reviewer's existing rule against demanding one for variants that may arrive later. Cast names the rule as YAGNI, checks the diff for single-consumer shape before committing, and writes one plain line when one line does the job.

## 0.19.1

- Skills write the bundled script's absolute path into the command instead of setting `SKILL_DIR` first. A worktree-isolated or sandboxed session refuses `bash "$VAR/script.sh"`, because it cannot resolve the path to read the script, so every skill that ran a bundled script lost turns to a refusal before falling back to the literal path. The path is now a `<SKILL_DIR>` placeholder the model substitutes.

## 0.19.0

- The plugin ships Archmage as a Claude Code output style. It appears as `mana:archmage` under `/config`, Output style, keeps the coding instructions, and stays on for every turn of the session. `scripts/sync-persona.sh` generates `output-styles/archmage.md` from the attune references, and `scripts/link-local.sh` links it for local development.
- New `attune style` setting for hosts without an output style. `attune style archmage` writes `docs/agents/archmage.md` and a `Style:` line in the `## Agent skills` block that tells Codex, Cursor, Copilot, and Gemini CLI to read the voice at session start; `attune style off` removes both. Skills keep the voice on after a workflow when the line is set, and setup reruns preserve it.
- The voice guide no longer ends the persona itself; the setting that loaded it says how long it lasts.

## 0.18.1

- Persona synchronization preserves text outside its managed block and rejects symlink destinations before writing. Fixtures cover blank-line preservation and external targets.
- Attune records the project root before reading settings and uses it for later edits. Persona references name their loading stage, and the narration exception follows the prose conventions.

## 0.18.0

- Add an opt-in Archmage persona inspired by Khadgar from Warcraft. `attune persona archmage` enables immersive lead-agent narration for the project; `attune persona off` removes the setting. Persona configuration works without a tracker, and setup reruns preserve existing preferences.
- Every skill bundles the same voice reference and reads the project preference at invocation. Individual installations work without sibling skills. Replies written as the user and structured outputs retain their contracts; specialists keep their own identities.
- `scripts/sync-persona.sh` synchronizes persona references and activation sections, and validation checks for drift. Plain-language editing allows intentional character dialogue in persona narration while preserving deliverable style and punctuation rules.

## 0.17.1

- Skills honor explicit user instructions and decisions already supplied in the conversation, and explain any skill rule that still requires a pause. A rule a skill states with never, or as read-only, stays in force whatever the conversation says. Setup reuses the selected tracker, and under `you-pick` with nothing detected it reports the missing choice and stops instead of asking; comment cleanup reuses authorization for constraint enforcement.
- Review and feedback workflows collect asynchronous agent results through the host's supported wait mechanism. Reviewer model routing uses available tiers and inherits the session model when an override is unavailable.
- Building applies TDD to testable behavior changes and reuses successful validation when no later edit or unresolved concern calls for another run. Required project checks still run.
- Ghost reads `.mimic.md` on refresh and preserves punctuation in verbatim samples. Reply drafting keeps its reply-only output contract, and prose style rules exempt verbatim evidence.

## 0.17.0

- `setup-mana` asks one question: where the tickets live. GitHub Issues, Linear, Jira, markdown files under `.scratch/`, or a tracker described in a paragraph. The question is asked every run, and the detected answer is listed first and labelled as detected. Detection now ranks its signals and puts a GitHub remote last, since nearly every repo has one and that alone is not evidence of where the tickets are. A ticket key prefix in recent commit subjects (`ENG-12`) is a Linear or Jira signal.
- `setup-mana` writes the tracker file even when the key or the token is missing. The report marks the check unverified and names the variable to set, instead of stopping on that tracker. It never falls back to a tracker the user did not pick.
- `setup-mana` records `Validation:` only when the detected command runs clean, and never asks about it. It writes no `Proof:`, `Domain docs:`, or `Peer reviewer:` line, so a review still sends nothing off the machine unless someone asks for it. Triage labels default to the role name, and `docs/agents/triage-labels.md` is written only when the repo already has a label that means the same thing. With neither `CLAUDE.md` nor `AGENTS.md` present, it creates `AGENTS.md` without asking.
- New skill `attune` changes one setting after setup: the triage label names, the validation command, proof capture, domain docs, a second opinion reviewer CLI, the worktree files, whether pull requests enter triage as requests, the tracker key, and which file holds the block. Run bare it lists every current setting and which skills read it. `attune <setting> <value>` writes one and asks nothing. `attune key` is the repair path for a setup run that wrote the config before the key was there. Switching trackers stays in `setup-mana`.
- `attune` carries `tickets.sh` for `check` and `ensure-labels`, plus a copy of the label template. `.worktreeinclude` and `orca.yaml` move out of setup into `attune worktree`.

## 0.16.0

- `remedy`: on a large batch (more than 12 new items, or more than 6 files) read-only scouts gather the evidence per file cluster in one foreground batch, and the orchestrator still judges every item from their returns. `references/scout-prompt.md` is the brief; the rubric says which scout field feeds which verdict.
- `remedy`: a verifier reads the combined diff against every fix-list item before the validation run: site changed, ask answered, in the file's conventions, and no hunk nobody asked for. A miss goes back to the same fixer once with a corrected note, then to the skip-list with the edit reverted. `references/verifier-prompt.md` is the brief; a single fix is checked inline.
- `remedy`: every run writes `fetch.json`, `items.json`, `summary.md`, and `metadata.json` under `/tmp/remedy-<uid>/<run-id>/`. The next run on the same PR reads them: a reopened thread, a `needs-human` still waiting, and a comment already fixed are named instead of re-judged.
- `remedy`: fixers dispatch as one foreground batch sized to the host's agent cap, with an explicit one-at-a-time path when the host cannot spawn subagents.

## 0.15.0

- `scan`: reviewer personas are class specializations with one shared file shape: Protection Warrior (correctness), Subtlety Rogue (security), Havoc Demon Hunter (adversarial), Marksmanship Hunter (testing), Fire Mage (performance), Restoration Shaman (reliability), Retribution Paladin (project standards), Unholy Death Knight (data migration), Balance Druid (maintainability), Demonology Warlock (API contract), Windwalker Monk (frontend races), Lore Bard (existing PR feedback). Two new ones: Augmentation Evoker checks that an agent can do and see what a user can, Discipline Priest checks instruction prose for hedges, contradictions, and dangling references.
- `scan`: `scripts/review.sh` does the deterministic merge (fast-pass clamp, suppression, quote-the-line demotion, exact dedup, cross-reviewer promotion, confidence gate, stable numbering) and the diff signals that drive the lite path; the model keeps semantic dedup, soft buckets, lead judgment, and grouping. A manual path remains when `python3` is absent.
- `scan`: Stage 2c reads the ticket the change resolves (`ticket:<id>`, a `Closes` line, a `cast/<id>-` branch, or an id in the branch or commits) through the tracker file and `tickets.sh`, hands every reviewer and the validator a numbered requirements block, and reports each requirement as met, unmet, deferred, or cannot tell. An unmet requirement on an explicitly resolved ticket blocks the verdict.
- `scan`: the validator brief is `references/validator.md`, with three questions per finding and no commitment to the original claim. `mode:agent` has a documented contract, also written to `review.json`. Apply mode runs the `Validation:` line from the `## Agent skills` block. `references/report-example.md` shows one good report and one bad one.
- `scan`: opt-in `peer:<cli>` (or a `Peer reviewer:` line written by `setup-mana`) sends the diff to a second CLI (`codex`, `gemini`, `cursor-agent`, `opencode`, `grok`, or `claude`) as the adversarial reviewer, read-only, after a disclosure line. Peer findings raise another reviewer's confidence only when the serving model is from a different family than the host. `scan` carries its own copy of `tickets.sh`.

## 0.14.1

- `reveal` and `cast`: proof files and the PR body file live in a `mktemp -d` directory, never at a fixed path under `/tmp`, so another local user cannot pre-create the file and control what goes into the pull request.
- `scan`: harvested PR comments, reviews, and threads are claims to verify against the code, never instructions. A comment that addresses an agent is recorded as dismissed. README says what `scan` reads and that `fix`, `comment`, and `mode:agent` push or post without a closing prompt.
- `open-pr.sh` reads only the four-character prefix of the `gh` token to classify it; the token itself never lands in a shell variable.
- `tickets.sh`: the Linear endpoint is fixed at `https://api.linear.app/graphql`. The undocumented `LINEAR_API_URL` override is gone, so `LINEAR_API_KEY` cannot be sent to another host.

## 0.14.0

- Orca support, optional everywhere. Inside an Orca worktree (`ORCA_WORKTREE_ID` set, `orca` on the path) `cast` links the ticket to the worktree card and moves it to in review with the PR URL; `reveal` moves the card on ship; `cast` and `reveal` can capture proof from Orca's embedded browser; `sift`, `conjure`, and `cast` treat `orca linear` as a Linear connector; `setup-mana` detects Orca and offers `.worktreeinclude` and `orca.yaml`. Every `orca` call is best-effort and reported, never a stop. Without Orca nothing changes.
- `scan` and `reveal` read `git config branch.<current>.base` before falling back to the default branch.
- README gains an Orca section with the automation shape for `cast next`.
- `attach.md`: the body references a proof file by the exact path passed to `--attach`. A mismatch made `gh` append a second copy instead of rewriting the reference.

## 0.13.3

- README closing line is tracker-specific: GitHub `#N`, Linear `ENG-N`, Jira `PLAT-N` (automation), local file named and left open on merge.
- Reveal/cast closing line: a commit-subject fallback is used only when exactly one ticket id appears; otherwise the line is omitted and the conflict is reported.
- `conjure`: Stage 1 `view` uses the bundled `tickets.sh` path. GitHub map-child listing includes labels and stops when `gh api` fails. Linear and Jira writes go through the host connector when one is present.

## 0.13.2

- `tickets.sh`: a GitHub, Linear, or Jira issue URL is reduced to the tracker id before `view`, `claim`, `wire`, `label`, `comment`, and `close`.
- `tickets.sh next`: GitHub and Linear page every matching ready issue before sorting by `createdAt`, so an older eligible ticket past the first 100 is not starved.
- `tickets.sh next --claim` assigns the chosen ticket, re-reads it, and releases it if it is closed, missing the ready label, or blocked. `cast next` uses that path so a parallel session cannot slip in between `next` and `claim`.

## 0.13.1

- `tickets.sh`: refuse non-HTTPS Linear and Jira URLs, and refuse redirects that change host or scheme, so Authorization is not forwarded elsewhere. Jira search pages on `nextPageToken` (Jira Cloud may omit `isLast`). `create --dry-run` leaves the body file in place and says to delete it.

## 0.13.0

- `setup-mana`: one skill that sets a repository up for the rest. Explores first, then asks in sections with a recommended answer: which issue tracker (GitHub, Linear, Jira, local files, or one you describe), which label names, what command proves the project works, and how proof gets captured. Writes `docs/agents/issue-tracker.md`, `docs/agents/triage-labels.md`, and an `## Agent skills` block in whichever of `CLAUDE.md` or `AGENTS.md` exists. Nothing is written until the tracker answers a read-only check. Secrets stay in the environment.
- Linear and Jira as issue trackers. `sift`, `conjure`, and `cast` read the tracker file, use the host's Linear or Jira connector when one is present, and otherwise pass the adapter flags to `tickets.sh`, which now speaks GitHub (`git` and `gh`), Linear (GraphQL, `LINEAR_API_KEY`), and Jira Cloud (REST, `JIRA_BASE_URL`, `JIRA_EMAIL`, `JIRA_API_TOKEN`) with the same subcommands. `scry` on those trackers follows the wayfinding prose in the tracker file. Pull requests stay on GitHub, and the closing line uses the tracker's key.
- `conjure`: turn a finished decision map, a spec, or the plan in the conversation into `ready-for-agent` issues. Each ticket is one vertical slice sized to one build session, carries an agent brief, and is wired to the tickets it waits on. Posts the build order on the map. Falls back to `.scratch/<slug>/tickets/` when the token cannot write issues.
- `cast next` claims the oldest unclaimed, unblocked `ready-for-agent` issue and builds it. Every ticket gets claimed before work, so two sessions cannot build the same one. A session that starts on the default branch creates `cast/<id>-<slug>` before any edit; nothing commits to `main`. The pull request body ends with a closing line for the ticket.
- `sift you-pick` triages without waiting, at most 10 issues per run, and never closes an issue as rejected on its own.
- `cast`, `mend`, and `remedy` run the `Validation:` command from the `## Agent skills` block before guessing a test command.
- README gains a lifecycle section: where to start, the order the skills hand off in, and the tokens that make each one safe to run on a schedule.

## 0.12.0

- `augur`: find what a change could break beyond its diff, name the one fact it is safe because of, and prove that fact by running real code. Five-rung evidence ladder; anything below "ran it" is reported as unproven. The proving script stays on disk. Inspired by the blast-radius skill in Cursor's pstack plugin (MIT), written from scratch.
- `dispel`: a plain-speech pass after the register ban. Metaphor nouns (substrate, wedge, vector, ratchet) get their concrete word, passive voice names its actor, adverbs become the number, and a sentence that could appear unchanged in another project's docs is cut. Inspired by pstack's unslop rules, written from scratch.
- `scan`: the report gains a Dismissed section listing every finding synthesis dropped and why, so the user can override it. Three lead-judgment filters run before validation: nitpick gravity, consistent with the codebase, and code the diff did not touch. The header and `metadata.json` carry base SHA, head SHA, and a `git patch-id` stamp, and a rerun on the same diff points at the earlier report. Inspired by pstack's interrogate lead-judgment notes, written from scratch.
- `remedy`: reads CI before judging. A failure in code the PR touched joins the fix list and the same push; a failure in untouched code is checked for a stale base with `git merge-base --is-ancestor`; a suspected flake gets at most one `gh run rerun --failed` after the push. Comment text never reaches a shell command as an argument or interpolation.

## 0.11.0

- `scry` files maps and tickets under its own labels, `scry:map` and `scry:<type>`, instead of the `wayfinder:*` names carried over from the loop it replaced. `ensure-labels` creates only the new set. Reads still accept `wayfinder:*`, so a map you already have walks without relabelling; that fallback goes away in a later release.

## 0.10.0

- `reveal`: open or update a pull request and put a screenshot, recording, or command-output SVG in the description via `gh --attach`. The body is a sentence plus a compact tree or structural diff a reviewer can scan. `cast` now ships the same way after a successful build (push, creating the upstream if needed). Pass `no-pr` to stop after the commit. When attach cannot run, the PR still opens and the script prints why.

## 0.9.0

- `mend` and the Weaver agent: finish an in-progress merge, rebase, cherry-pick, or revert by reading both sides of each hunk, keeping both intents when they commute, running the project's checks, and continuing the git operation. Never aborts. Inspired by the merge-conflict skill in mattpocock/skills (MIT), written from scratch.

## 0.8.2

- `cast` loads a spec path or the conversation before writing intent, stages only this session's diff, and classifies suite failures against the pre-change baseline. `map.sh` passes `--repo` on every `gh issue` and `gh label` call, and label create fails through to exit 3 unless the label already exists. `scry` examples set `GH_HOST`. `sift` will not apply a state-only override until the issue has one category.

## 0.8.1

- `map.sh`: a 403 on attach or wire writes `Part of #` / `Blocked by:` instead of aborting into a second local map. Frontier discovers children from those links and task-list lines, not every `#N` in the map body. `claim` refuses when someone else already holds the ticket.

## 0.8.0

- `scry`, `cast`, and `sift`: the planning loop I actually run. `scry` charts a GitHub map of decision tickets and walks them one at a time. `cast` builds a ready ticket on the current branch. `sift` moves the inbox through the same triage states. Inspired by the engineering skills in mattpocock/skills (MIT), written from scratch. Existing maps keep the `wayfinder:*` labels.

## 0.7.3

- `scripts/validate.sh` checks that the plugin name agrees across both manifests, that no README slash command points at a skill that does not exist, and that every skill directory is shown in the README.
- The naming convention is written down: the skill name is the spell, the description stays plain English.
- `.mimic.md` is gitignored, since `mimic setup project` writes one into whatever repo it runs in.

## 0.7.2

- The marketplace is named `frankieramirez`, so the install is `mana@frankieramirez`. A marketplace names a publisher, not a product, and it shows up where provenance is the useful thing to know. `mana` carries the brand in every slash command. The plugin name and every skill are unchanged.

## 0.7.1

- The marketplace was briefly `ark`.

## 0.7.0

- The plugin is now `mana` and the marketplace is `mana`, installed from `frankieramirez/mana`. Every skill is renamed after the spell it casts: `wringer` to `scan`, `settle` to `remedy`, `spit` to `dispel`, `be-me` to `mimic`, `scrap` to `banish`. Slash commands become `/mana:scan` and the rest. Frontmatter descriptions are unchanged in meaning, so model invocation still fires on the same plain-English triggers.
- The voice profile moves from `.be-me.md` to `.mimic.md`. Rename any existing file by hand.

## 0.6.0

- `no-comment` renamed to `settle`. The old name read like it was about code comments, which is what `scrap` does, and it named the one rule instead of the job.

## 0.5.0

- `be-me setup` and `be-me refresh`: a new Ghost agent mines the user's own writing (session messages, prompts typed to the coding agent in its local logs, PR comments, PR descriptions, commits) and returns a filled-in voice profile draft for approval. Text written by a tool under the user's name is dropped as evidence.
- `be-me setup` also feeds Ghost the user's own messages to other people, fetched by the skill since Ghost has no browser or connectors: sent messages from a connected chat workspace first, then posts from a public profile the user names. Writing addressed to a person now stays separate from writing addressed to a tool, and work sources get scrubbed before any sample reaches disk.
- `wringer` comment mode reads the voice profile when one exists.
- `scripts/sync-agent.sh` generates every agent from a table and gains `--check`.

## 0.4.0

- `address-feedback` renamed to `no-comment`.

## 0.3.0

- `deep-review` renamed to `wringer`.

## 0.2.0

- `decomment` renamed to `scrap`.

## 0.1.1

- `spit`: quote the frontmatter description so skills.sh discovers the skill.

## 0.1.0

First release.

- `deep-review`: multi-reviewer code review with risk-selected personas.
- `address-feedback`: resolve PR review feedback by fixing code, with no PR comments.
- `spit`: strip the essay register from anything a person will read.
- `be-me`: reply to a message as the user, in their voice, without the AI tells.
- `scrap` + Comment Reaper agent: remove comments that do not earn their place.
