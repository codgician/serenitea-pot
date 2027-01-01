---
name: compass
description: Read and maintain a repository's goals, principles, facts, decisions and specs. Use in any repository with a compass.json before changing behavior, when the owner states or approves a lasting choice, and when they ask to adopt Compass, update it, or recover why the project is built the way it is.
---

# Compass

Compass gives every agent that works in a repository the same understanding of what its owner wants. It keeps that in Markdown, reviewed with the code. `compass.json` names the record directory (`root`). Paths below use `docs/`; replace it with that repository's `root`.

`compass` below stands for `scripts/compass` in this skill's directory, normally `.agents/skills/compass/scripts/compass` from the repository root:

```sh
compass check                  # validate the records
compass context                # list the active goal and every record
compass diff [--base <rev>]    # remind yourself what you changed in the records
compass update                 # replace this copy of the tool with the latest one
```

You write records by editing the files. Read [format.md](format.md) first; `compass check` reports mistakes with their line numbers.

If `docs/principles.md` has no records yet, ask the owner for their current goal and one to three principles. Do not invent either; if there is no particular goal, say so in `docs/goals.md`. In a project that already has a history, offer to follow [adopt.md](adopt.md).

## Before changing behavior

1. Run `compass context`, then read `docs/goals.md`, `docs/principles.md`, and the decisions and specs that cover your change.
2. Treat each decision as a conditional choice. Check that its premises and **Reopen if.** conditions still hold. If one has broken, propose replacing the decision and everything built on it instead of working around it.

## Where to leave what others have to know

Most changes leave nothing behind but code. When someone after you would choose wrongly without knowing something, ask what they will be looking at then:

1. **The code can rule the mistake out,** with a test, an assertion or a single definition. Do that, and write nothing.
2. **They will be looking at the code it is about.** Write a comment there, in words that are enough by themselves: why a value is what it is, that something odd is deliberate, what a workaround is for, what else has to change together with this line. If the same setting stands in two or three places, each gets its comment.
3. **They will not be looking at any such code.** Write a record. This is so for goals, for demands and conventions that other code has to meet too, here or in another repository, for what gives way when two priorities conflict, for what is left out or was given up on purpose, and for promises to people or programs outside this code.

Leave comments that explain something where they are, also when you change the code next to them. When a reason is too long for a comment, the comment gives the conclusion and a record the rest.

Where code follows a record, its comment can name the record after the sentence: `# Never reachable from the internet, it carries remote commands. @compass <slug>`. Many readers do not follow such a mark, so it never stands alone. `compass check` fails when the record no longer exists. Write marks only in the repository that holds the record. For code elsewhere, name the record in the commit message and guard it with a check.

Do not repeat records in `AGENTS.md`, READMEs or other documents, where nobody checks them.

## Records

| Record | Write or update it when | Leave out |
|---|---|---|
| Principle, `docs/principles.md` | The owner approves a lasting priority | Anything the owner has not approved |
| Decision, `docs/decisions/<slug>.md` | A lasting choice that a comment cannot hold has a real cost, rules something out, relies on an external condition, moves a boundary, or replaces an earlier choice | A setting and its reason, even if it stands in several places; routine fixes, refactors, work logs |
| Spec, `docs/specs/<area>.md` | What a user or consumer can rely on changes, including failure and compatibility behavior | Fixes that restore an existing promise, private changes |
| Fact, `docs/facts/<dependency>.md` | Several places or records rest on verified external behavior | Guesses, internal details, what only one place or one decision needs: say it there |

A record is worth more when it holds the reason than when it holds the case. Before you write a decision, ask why:

- **An active principle already gives the reason:** follow it. Write a decision only if this case has a cost or a condition of its own, and cite the principle.
- **The reason is a priority,** something the owner wants favored over something else, and other choices here will meet it again: propose it as a principle instead of recording the case. Quote the owner, check that each case you know follows from it, and name one where it gives way, which is its Boundary.
- **There is no reason beyond the choice,** as with a taste or a naming rule: write a decision, however many cases it covers. Do not invent a reason.

A list of exceptions or examples usually shares a reason. Record that, not the list. Also propose a principle when the owner corrects you twice for the same reason, or when two decisions give the same one.

If a principle gave way to the choice, name it in **Cost & rejected.** and say why.

Records cover this repository, and code elsewhere that it exists to maintain, such as patches on forks. If a choice is about any other repository, record it there when that repository uses Compass; otherwise follow its own conventions.

Owners rarely announce a lasting choice. Watch for corrections ("I thought we agreed not to…"), preferences behind a request, and short approvals ("yes, do that") of something you proposed; in the last case the choice is in your message, not theirs.

- **Not sure, or in the middle of something?** Add a line to `.compass/inbox.md` and raise it before you finish: `- <kind> <slug>: <summary> (<evidence, or the owner's words>)`. Delete the line once the owner has settled it.
- **Replacing a decision:** write the new file with the old ID in `supersedes`, delete the old file in the same change, and update decisions that listed it in `depends`. Carry over whatever still holds, and move a sentence about something else to where it belongs: a comment, or a record of its own. `compass diff` lists what you left out. Never reuse a retired ID. To read a retired decision, run `git log -p -- docs/decisions/<slug>.md`.
- **Same subject, new details:** update specs and facts in place. Remove facts that nothing cites.
- **Finishing a goal:** mark it `Done` once every criterion is checked, and make the next one `Active`.

## Before you finish

If you touched any record, run `compass check`. Mistakes in files that you did not change belong to somebody else's unfinished work: leave them, and do not report them.

Owners read what you tell them, not the records. Say in words where you changed something that they had decided, or decided something for them: what it was before, and what it is now. `compass diff` reminds you of what you changed. Leave out wording, links and details that change nothing for them.

Principles always need the owner's approval first. For other records, follow what the owner or the repository's `AGENTS.md` says about asking first; if they say nothing, make the change and report it.

## Feedback on Compass

Add a line to `.compass/feedback.md` when Compass itself got in the way or fell short: a reminder that did not apply, an error you could not act on, nothing that fits what you needed to record, or the owner asking why something was, or was not, recorded. Say what happened and what would have helped. Write nothing when things went well.

The file stays in this clone. Do not send it anywhere, and do not edit this skill's directory; `compass update` replaces it.
