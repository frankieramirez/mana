---
name: build
description: "Same as cast. Build one ready ticket or spec on the current branch, then open a pull request with visual evidence. Use for /build."
argument-hint: "[ticket number | issue URL | spec path | next | blank for the conversation] [no-pr]"
disable-model-invocation: true
metadata:
  internal: true
---

<!-- Generated alias. Do not edit by hand. -->

# Build

This is another name for the `cast` skill. The instructions live there.

`<ALIAS_DIR>` is the absolute directory this SKILL.md lives in. Read `<ALIAS_DIR>/../cast/SKILL.md` in full, then follow it from its start as if the user had typed `/cast` with the same arguments. While you follow it, `<SKILL_DIR>` means `<ALIAS_DIR>/../cast`, and every reference and script it names is under that directory. Read the file directly. `cast` runs only when a user names it, so a skill tool can refuse to load it.

If that file is missing, tell the user that `build` needs `cast` installed beside it, give them `npx skills add frankieramirez/mana --skill cast`, and stop.
