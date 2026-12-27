---
name: tickets
description: "Same as conjure. File build tickets from a finished plan, spec, or decision map as one build effort of ready-for-agent tickets, or resume its filing and check progress. Use for /tickets."
argument-hint: "[map or build number | issue URL | spec path | blank for the plan in this conversation] [you-pick]"
disable-model-invocation: true
metadata:
  internal: true
---

<!-- Generated alias. Do not edit by hand. -->

# Tickets

This is another name for the `conjure` skill. The instructions live there.

`<ALIAS_DIR>` is the absolute directory this SKILL.md lives in. Read `<ALIAS_DIR>/../conjure/SKILL.md` in full, then follow it from its start as if the user had typed `/conjure` with the same arguments. While you follow it, `<SKILL_DIR>` means `<ALIAS_DIR>/../conjure`, and every reference and script it names is under that directory. Read the file directly. `conjure` runs only when a user names it, so a skill tool can refuse to load it.

If that file is missing, tell the user that `tickets` needs `conjure` installed beside it, give them `npx skills add frankieramirez/mana --skill conjure`, and stop.
