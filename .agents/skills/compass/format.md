# Compass record format

`compass.json` at the repository root turns Compass on:

```json
{ "version": 1, "root": "docs" }
```

`version` is the format version and is required. `root` is the record directory and defaults to `docs`. Other keys are errors.

```text
docs/
  goals.md               # goals and scope; free-form, not records
  principles.md          # lasting priorities approved by the owner
  facts/<dependency>.md  # verified external observations, grouped by what they depend on
  decisions/<slug>.md    # one file per active decision
  specs/<area>.md        # current contracts, grouped by consumer-facing area
```

Compass reads only these files. Files in subdirectories of `facts/`, `decisions/` and `specs/` are ignored. `.compass/` holds the local `inbox.md` and `feedback.md` and stays out of Git.

Records describe the present. When a decision is replaced, its file is removed in the same change and the new decision names it in `supersedes`. Git keeps the old text. IDs of retired records are never reused.

## Templates

Principle, in `principles.md`:

```markdown
## <topic>

<What we optimize for and whom it benefits.>

- Boundary: <where the priority stops or what gives way>
```

Fact, in `facts/<dependency>.md`. The dependency is the software, service or hardware whose change could make the fact wrong:

```markdown
## <dependency>-<topic>

<What the external system does in the stated context.>

- Context: YYYY-MM-DD; <dependency version and setup or scope>
- Evidence: <primary source, reproducible probe, or retained measurement>
- Probe: <optional command that repeats the observation>
```

Decision, in `decisions/<slug>.md`. Leave out optional keys that do not apply:

```markdown
---
date: YYYY-MM-DD
principles: [<principle-slug>]
facts: [<fact-slug>]
specs: [<spec-slug>]
depends: [<active-decision-slug>]
supersedes: [<retired-decision-slug>]
---

# <slug>

**Choice.** <What we chose and why.>

**Cost & rejected.** <What it costs and why the strongest alternative lost.>

**Reopen if.** <A falsifiable condition that would warrant revisiting the choice.>

**Unverified.** <Any material assumption still to verify.>
```

The bold lead-ins are recommended prose, not required keys. Leave out **Unverified.** when nothing material remains.

Spec, in `specs/<area>.md`:

```markdown
## <area>-<contract>

<Who can rely on what, including relevant limits, failures or compatibility.>
```

Goals, in `goals.md`. At most one goal is Active; agents see its heading when a session starts. Everything else is free-form.

```markdown
## Active — <goal>

- [ ] <exit criterion>

## Next — <goal>
```

## Rules

- **IDs** are lowercase kebab-case (`^[a-z0-9]+(?:-[a-z0-9]+)*$`) and unique across all record kinds.
- **Principle, fact and spec files:** each `## <slug>` outside a code fence starts a record that runs to the next H2 or the end of the file. Any other H2 is an error. H3 and deeper belong to the record. Only a `# ` title may come before the first record; other text there is an error, because Compass would never list or compare it. A file with only a title is valid.
- **Principles and facts** need prose followed by their `- Key: Value` lines at the end of the record. Keys must be known, unique and non-empty. Principles need `Boundary`. Facts need `Context` and `Evidence`; `Probe` is optional. `Context` starts with a real date, then `;` and the scope.
- **Decision files** start on line 1 with `---` frontmatter of single-line `key: value` entries, then `# <slug>` matching the filename, then prose. Only `date` is required: the day the choice was made, or the day the owner confirmed it if it is older than its record. Every key except `date` takes a non-empty list such as `[a, b]`, without a trailing comma.
- **References** must name active records of the right kind. `principles` names the priorities a choice follows from; leave it out when none does, as with a preference about one machine, instead of citing one that does not fit. `depends` names other active decisions this one relies on. `supersedes` names retired decisions, which must no longer have a file.
- **Marks** in other files, written `@compass <slug>`, must name an active record. They count as citations. Only the record directory, the copy of the tool and files that Git ignores are not searched.
- **Specs** need prose only. Bullets are ordinary text. A heading or a code block alone is not prose.
- **Code fences** must be closed, and nothing inside them counts as structure.

`compass check` also notes facts that nothing cites, specs that no decision cites and decisions without a principle. These notes do not fail the check.
