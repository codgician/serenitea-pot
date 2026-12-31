---
name: compass
description: Read and maintain a repository's goals, principles, facts, decisions and specs. Use in any repository with a compass.json before changing behavior, when the owner states or approves a lasting choice, and when they ask to adopt Compass, update it, or recover why the project is built the way it is.
---

# Compass

Compass keeps the reasons and promises behind a codebase in Markdown, reviewed with the code. `compass.json` names the record directory (`root`). Paths below use `docs/`; replace it with that repository's `root`.

`compass` below stands for `scripts/compass` in this skill's directory, normally `.agents/skills/compass/scripts/compass` from the repository root:

```sh
compass check                  # validate the records
compass context                # list the active goal and every record
compass diff [--base <rev>]    # show what changed in the records and the decisions it affects
compass update                 # replace this copy of the tool with the latest one
```

You write records by editing the files. Read [format.md](format.md) first; `compass check` reports mistakes with their line numbers.

If `docs/principles.md` has no records yet, ask the owner for their current goal and one to three principles. Do not invent either; if there is no particular goal, say so in `docs/goals.md`. In a project that already has a history, offer to follow [adopt.md](adopt.md).

## Before changing behavior

1. Run `compass context`, then read `docs/goals.md`, `docs/principles.md`, and the decisions and specs that cover your change.
2. Treat each decision as a conditional choice. Check that its premises and **Reopen if.** conditions still hold. If one has broken, propose replacing the decision and everything built on it instead of working around it.

## What to record

| Record | Write or update it when | Leave out |
|---|---|---|
| Fact, `docs/facts/<dependency>.md` | Verified external behavior limits a choice, a contract or how code must be written, as with a workaround | Guesses, internal details, repeated observations |
| Decision, `docs/decisions/<slug>.md` | A lasting choice has a real cost, relies on a new external condition, moves a boundary, or replaces an earlier choice | Routine fixes, refactors, work logs |
| Spec, `docs/specs/<area>.md` | What a user or consumer can rely on changes, including failure and compatibility behavior | Fixes that restore an existing promise, private changes |
| Principle, `docs/principles.md` | The owner approves a lasting priority | Anything the owner has not approved |

Most changes need no record. Write one when a new session in this repository next week would choose wrongly without it.

A record is worth more when it holds the reason than when it holds the case. Before you write a decision, ask why:

- **An active principle already gives the reason:** follow it. Write a decision only if this case has a cost or a condition of its own, and cite the principle.
- **The reason is a priority,** something the owner wants favored over something else, and other choices here will meet it again: propose it as a principle instead of recording the case. Quote the owner, check that each case you know follows from it, and name one where it gives way, which is its Boundary.
- **There is no reason beyond the choice,** as with a taste, a naming rule or a limit of one machine: write a decision, however many cases it covers. Do not invent a reason.

A list of exceptions or examples usually shares a reason. Record that, not the list. Also propose a principle when the owner corrects you twice for the same reason, or when two decisions give the same one.

If a principle gave way to the choice, name it in **Cost & rejected.** and say why.

Records cover this repository, and code elsewhere that it exists to maintain, such as patches on forks. If a choice is about any other repository, record it there when that repository uses Compass; otherwise follow its own conventions.

Owners rarely announce a lasting choice. Watch for corrections ("I thought we agreed not to…"), preferences behind a request, and short approvals ("yes, do that") of something you proposed; in the last case the choice is in your message, not theirs.

Records are the only home for reasons and outside behavior. Do not repeat them in comments, `AGENTS.md`, READMEs or other documents, where nobody checks them. Where a reader could undo something without knowing why it is there, and neither a test nor the name of the record would stop them, point to the record in a comment: `@compass <slug>`. `compass check` fails when that record no longer exists. Write marks only in the repository that holds the record. For code elsewhere, name the record in the commit message and guard it with a check. Comments may still say what hard-to-read code does.

When you change code whose comment still explains a reason, check the reason, move it into a record, and leave the mark.

- **Not sure, or in the middle of something?** Add a line to `.compass/inbox.md` and raise it before you finish: `- <kind> <slug>: <summary> (<evidence, or the owner's words>)`. Delete the line once the owner has settled it.
- **Replacing a decision:** write the new file with the old ID in `supersedes`, delete the old file in the same change, and update decisions that listed it in `depends`. Carry over whatever still holds, even a sentence that is not about the new choice; `compass diff` lists what you left out. Never reuse a retired ID. To read a retired decision, run `git log -p -- docs/decisions/<slug>.md`.
- **Same subject, new details:** update specs and facts in place. Remove facts that nothing cites.
- **Finishing a goal:** mark it `Done` once every criterion is checked, and make the next one `Active`.

## Before you finish

If you touched any record, run `compass check`. Mistakes in files that you did not change belong to somebody else's unfinished work: leave them, and do not report them.

The check validates structure, not agreement, so the owner has to learn what changed. Run `compass diff` before you push, and list in your summary every goal, principle, decision and spec that you added, changed or removed. When you change or remove something that others may rely on, say what it was before and what it is now; its name alone is not enough.

Principles always need the owner's approval first. For other records, follow what the owner or the repository's `AGENTS.md` says about asking first; if they say nothing, make the change and report it.

## Feedback on Compass

Add a line to `.compass/feedback.md` when Compass itself got in the way or fell short: a reminder that did not apply, an error you could not act on, nothing that fits what you needed to record, or the owner asking why something was, or was not, recorded. Say what happened and what would have helped. Write nothing when things went well.

The file stays in this clone. Do not send it anywhere, and do not edit this skill's directory; `compass update` replaces it.
