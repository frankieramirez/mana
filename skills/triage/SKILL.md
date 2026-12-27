---
name: triage
description: "Same as sift. Triage the issue inbox: move unlabeled and needs-triage issues through their states and write agent-ready briefs, on GitHub, Linear, Jira, or local files. Use for /triage."
argument-hint: "[blank to list what needs attention | issue id | issue URL | move ID to STATE | shortcuts] [you-pick]"
disable-model-invocation: true
metadata:
  internal: true
---

<!-- Generated alias. Do not edit by hand. -->

# Triage

This is another name for the `sift` skill. The instructions live there.

`<ALIAS_DIR>` is the absolute directory this SKILL.md lives in. Read `<ALIAS_DIR>/../sift/SKILL.md` in full, then follow it from its start as if the user had typed `/sift` with the same arguments. While you follow it, `<SKILL_DIR>` means `<ALIAS_DIR>/../sift`, and every reference and script it names is under that directory. Read the file directly. `sift` runs only when a user names it, so a skill tool can refuse to load it.

If that file is missing, tell the user that `triage` needs `sift` installed beside it, give them `npx skills add frankieramirez/mana --skill sift`, and stop.
