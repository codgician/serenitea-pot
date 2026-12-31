import { appendFileSync, readFileSync } from "node:fs";
import { resolve } from "node:path";
import { ifPresent, type Project } from "./config.mts";
import { projectAtRevision, resolveBase, revisionFile, revisionSources } from "./git.mts";
import {
  activeGoal, checkProject, fencedLines, loadGraph, splitLines, type CompassRecord, type Graph, type Kind,
} from "./records.mts";

// What the owner decides comes first.
const kinds: Kind[] = ["principle", "decision", "spec", "fact"];

function ofKind({ records }: Graph, kind: Kind): CompassRecord[] {
  return [...records.values()].filter((record) => record.kind === kind);
}

export function showCheck(project: Project): void {
  const graph = checkProject(project);
  if (graph.errors.length) {
    throw new Error(graph.errors.join("\n"));
  }
  const count = (kind: Kind) => `${String(ofKind(graph, kind).length)} ${kind}s`;
  console.log(`Compass check passed: ${count("principle")}, ${count("fact")}, ${count("decision")}, ${count("spec")}`);
  const cited = new Set([...graph.records.values()].flatMap(({ refs }) => refs.map(({ id }) => id)));
  const note = (kind: Kind, problem: string, applies: (record: CompassRecord) => boolean) => {
    const ids = ofKind(graph, kind).filter(applies).map(({ id }) => id);
    if (ids.length) {
      console.log(`Note: ${String(ids.length)} ${kind}${ids.length === 1 ? "" : "s"} ${problem}: ${ids.join(", ")}`);
    }
  };
  note("fact", "that nothing cites", ({ id }) => !cited.has(id) && !graph.mentioned.has(id));
  note("spec", "that no decision cites", ({ id }) => !cited.has(id));
}

export function showContext(project: Project): void {
  const graph = checkProject(project);
  const goal = activeGoal(project);
  if (goal) {
    console.log(`Active Goal: ${goal}`);
  }
  for (const kind of kinds) {
    const records = ofKind(graph, kind).sort((a, b) => a.id.localeCompare(b.id));
    console.log(`${kind.charAt(0).toUpperCase()}${kind.slice(1)}s (${String(records.length)}):`);
    for (const { id, lead } of records) {
      console.log(`- ${id}: ${lead}`);
    }
  }
  if (graph.errors.length) {
    console.log([`Mistakes (${String(graph.errors.length)}):`, ...graph.errors.map((error) => `- ${error}`)].join("\n"));
  }
}

/** What a reader compares: sentences, and whole lines of frontmatter, headings, tables and code. */
function pieces(text: string): string[] {
  const lines = splitLines(text);
  const fenced = fencedLines(lines);
  const frontmatter = lines[0] === "---" ? lines.indexOf("---", 1) : -1;
  const result: string[] = [];
  let paragraph = "";
  const endParagraph = () => {
    result.push(...paragraph.split(/(?<=[.!?])(?<!^\d+\.)\s+/));
    paragraph = "";
  };
  for (const [index, line] of lines.entries()) {
    const whole = index <= frontmatter || fenced.has(index) || /^ {0,3}(?:#{1,6}(?=\s)|\|)/.test(line);
    if (whole || !line.trim() || /^\s*(?:[-+*]|\d+[.)])\s/.test(line)) {
      endParagraph();
    }
    if (whole) {
      result.push(line.trimEnd());
    } else {
      paragraph = `${paragraph} ${line.trim()}`.trim();
    }
  }
  endParagraph();
  return result.filter(Boolean);
}

/** Lines that start with `-` or `+`, as a block that belongs to a list item. */
function diffBlock(lines: string[]): string {
  return ["  ```diff", ...lines.map((line) => `  ${line}`), "  ```"].join("\n");
}

/** The removed and added pieces in reading order, or undefined if only the layout changed. */
function changes(beforeText: string, afterText: string): string | undefined {
  const before = pieces(beforeText);
  const after = pieces(afterText);
  // common[i][j] is how many pieces the rest of both texts share, from before[i] and after[j] on.
  const common: number[][] = [];
  for (let i = before.length - 1; i >= 0; i--) {
    const row: number[] = common[i] = [];
    for (let j = after.length - 1; j >= 0; j--) {
      row[j] = before[i] === after[j]
        ? (common[i + 1]?.[j + 1] ?? 0) + 1
        : Math.max(common[i + 1]?.[j] ?? 0, row[j + 1] ?? 0);
    }
  }
  const result: string[] = [];
  for (let i = 0, j = 0; i < before.length || j < after.length;) {
    if (i < before.length && before[i] === after[j]) {
      i++;
      j++;
    } else if (i < before.length && (common[i + 1]?.[j] ?? 0) >= (common[i]?.[j + 1] ?? 0)) {
      result.push(`- ${before[i++] ?? ""}`);
    } else {
      result.push(`+ ${after[j++] ?? ""}`);
    }
  }
  return result.length ? diffBlock(result) : undefined;
}

/** Show what changed since `rev`, and the unchanged decisions that rely on something edited. */
export function showDiff(project: Project, rev: string | undefined): void {
  const head = checkProject(project);
  const revision = resolveBase(project.repo, rev);
  const baseProject = projectAtRevision(project, revision);
  const base = loadGraph(revisionSources(baseProject, revision));

  const items: string[] = [];
  const goals = changes(
    revisionFile(project.repo, revision, baseProject.goals) ?? "",
    ifPresent(() => readFileSync(resolve(project.repo, project.goals), "utf8")) ?? "",
  );
  if (goals) {
    items.push(`- **Changed** goals (\`${project.goals}\`)\n${goals}`);
  }
  const edited = new Set<string>();
  const added = new Set<string>();
  const current = new Set([...head.records.values()].flatMap(({ text }) => pieces(text)));
  for (const kind of kinds) {
    for (const { id, path, text, lead, refs } of ofKind(head, kind)) {
      const before = base.records.get(id);
      if (!before) {
        added.add(id);
        const links = refs.map((ref) => `${ref.key} \`${ref.id}\``).join(", ");
        items.push(`- **Added** ${kind} \`${id}\` (\`${path}\`) — ${lead}${links ? ` · ${links}` : ""}`);
        continue;
      }
      const changed = before.text === text ? undefined : changes(before.text, text);
      if (changed) {
        edited.add(id);
        items.push(`- **Edited** ${kind} \`${id}\` (\`${path}\`)\n${changed}`);
      }
    }
    for (const { id, path, text } of ofKind(base, kind).filter(({ id }) => !head.records.has(id))) {
      const said = pieces(text);
      // The text of a decision starts with its frontmatter and title.
      const lost = said.slice(said.indexOf(`# ${id}`) + 1).filter((piece) => !current.has(piece));
      items.push(`- **Removed** ${kind} \`${id}\` (\`${path}\`). ${lost.length
        ? `Not carried over:\n${diffBlock(lost.map((piece) => `- ${piece}`))}`
        : "Other records say all of it."}`);
    }
  }
  const affected = ofKind(head, "decision").flatMap(({ id, refs }) => {
    const inputs = edited.has(id) || added.has(id) ? [] : refs.filter((ref) => edited.has(ref.id));
    return inputs.length ? [`- \`${id}\` relies on ${inputs.map((ref) => `\`${ref.id}\``).join(", ")}`] : [];
  });

  const sections = ["# Compass review"];
  if (items.length) {
    sections.push(items.join("\n"));
  } else {
    sections.push("No records changed. Does this change alter a contract, rely on new external evidence, or make a lasting choice?");
  }
  if (affected.length) {
    sections.push("## Do these decisions still hold?", "They did not change, but something they rely on did.", affected.join("\n"));
  }
  for (const [title, { errors }] of [["## The records have mistakes", head], ["## The earlier records had mistakes", base]] as const) {
    if (errors.length) {
      sections.push(title, "The comparison may be incomplete.", errors.map((error) => `- ${error}`).join("\n"));
    }
  }
  const report = `${sections.join("\n\n")}\n`;
  process.stdout.write(report);
  if (process.env.GITHUB_STEP_SUMMARY) {
    appendFileSync(process.env.GITHUB_STEP_SUMMARY, report);
  }
}
