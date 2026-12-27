# The design folder

Loaded at Stage 1.

Use the folder the project already keeps designs in. Without one, use `design/<topic>/`. Keep it out of temporary directories: reports there vanish with the session, and the next round needs them.

```
design/<topic>/
  brief.md      what every critic reads
  boards.txt    ids in the set now, one per line
  boards/       the source, and one exported picture per board
  round-1/      <lens>.md and <lens>.tsv from each critic
  round-2/
  rounds.md     what each round found and changed
```

Commit the folder when the person asked for a commit or a pull request.

## brief.md

Under two pages. A critic reads it cold, so it has to stand without the conversation.

```markdown
# <Topic>

**The ask.** <The person's own words, quoted.>
**Who it is for, and what they came to do.** <One or two sentences.>

## Stays as it is
<The adopted look, the parts to reuse, rules from the product's spec. Link the files.>

## Facts
<One small invented world that every board draws from: people, items, counts, prices, the date and
time on the clock. Give the parts of any total.>

## Boards
| Id | Shows | State |
|----|-------|-------|
| 1  | The list on a phone | Normal, light |
| 1d | The same | Dark |
| 2  | The list with nothing in it | Empty |

## Questions for the panel
<Only what you want their opinion on.>

## Settled
<Decisions critics should not reopen, each with who decided and why.>

## Waiting on a decision
<Questions the person has not answered, each with what you recommend.>
```

Keep an id for the life of the set. When a board is cut, drop its id from `boards.txt` and do not reuse it.

## boards.txt

`score.sh` counts only the ids listed here, and says which ones no critic has scored. Update it whenever a board is added or cut.

## rounds.md

One section per round, newest last, written during Stage 6:

```markdown
## Round 2

<The table from score.sh.>

**Changed.** <What, and on which boards. Name the shared part when that is what you fixed.>
**Your call.** <Questions waiting on the person.>
**Declined.** <Finding, and the reason.>
**For the build.** <Findings that code settles better than a drawing.>
```
