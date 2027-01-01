# Adopt Compass in an existing project

The aim is to agree with the owner on what still holds today, not to reconstruct what happened. History shows what changed but rarely why, and written explanations may be out of date. A plausible reason that nobody confirmed is worse than no record, because every later session will trust it.

Work in short rounds with the owner. One good round of five to eight records is enough to start; coverage is not a goal.

## 1. Look for evidence

Search for choices that a new contributor could undo by mistake:

- `AGENTS.md`, `CLAUDE.md`, `README.md`, `CONTRIBUTING.md` and existing design documents
- Comments that explain a limit, a workaround or a warning
- Commits with a body, reverts, and code that was replaced more than once
- Pull request descriptions and reviews, if you can read them
- Dependencies that are pinned, patched or unusual

Check each claim against the current code. An explanation can describe a plan that never happened or was reversed later.

## 2. Pick candidates

Keep a candidate only if a new session would likely choose wrongly without it, and would not be looking at the one place in the code that could tell it. Drop anything the code already makes obvious, and anything that a comment at the right place explains. If that comment is missing, propose it instead of a record.

| Kind | What to look for |
|---|---|
| Decision | A choice with a real cost, or an alternative someone might reasonably return to |
| Spec | A promise that users, other repositories or other machines depend on |
| Fact | Outside behavior that several choices or workarounds rest on |
| Goal | Only what the owner is working on now, never past milestones |
| Principle | Only what the owner says in their own words; you may point out a pattern and ask |

Write every candidate to `.compass/inbox.md`, with its evidence, so that nothing is lost if the session ends:

```markdown
- decision <slug>: <what the code does today> (<path:line, commit or pull request>)
```

## 3. Ask the owner

Agree on one to three principles first if there are none, because most decisions follow from one. Then go through the candidates one at a time, most consequential first. For each, show what the code does today, the evidence, and the reason if one is written down. If you suggest a reason yourself, say that it is a guess. Then ask which applies:

- **Still holds**, and why
- **Holds, but differently**: take the owner's correction
- **Outdated**: the code or the explanation should change
- **Do not remember**

Do not ask about something you can check yourself.

## 4. Write what was confirmed

- **Still holds or corrected:** write the record in the owner's terms. Add **Reopen if.** only for a condition the owner agrees with.
- **Do not remember:** record it only if undoing the choice would hurt, and write "The original reason is unknown." Otherwise drop it.
- **Outdated:** drop it, and tell the owner what is left to clean up. Do not change code in the same step.
- **Fact:** repeat the observation before you write it, and use today's date. If the behavior is gone, tell the owner which workaround may no longer be needed.

Delete each line from the inbox as you settle it. In the same change, remove the explanation from `AGENTS.md` or the document it came from. Comments stay, and can name the record after what they say: `@compass <slug>`.

## 5. Stop

End the round when the owner wants to, or when the remaining candidates no longer change what anyone would do. Leave open candidates in the inbox; it is local to this clone, and the next session here will mention them. Run `compass check`, then show the owner the new records before they commit.
