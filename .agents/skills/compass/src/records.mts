import { readdirSync, readFileSync } from "node:fs";
import { basename, resolve } from "node:path";
import { ifPresent, type Project } from "./config.mts";
import { git } from "./git.mts";

/** The kind of record that each decision key refers to. `supersedes` names retired decisions, the others active records. */
const referenceKinds = {
  principles: "principle",
  facts: "fact",
  specs: "spec",
  depends: "decision",
  supersedes: "decision",
} as const;
const fieldNames = {
  principle: { required: ["Boundary"], optional: [] },
  fact: { required: ["Context", "Evidence"], optional: ["Probe"] },
} as const;

export type ReferenceKey = keyof typeof referenceKinds;
export type Kind = keyof typeof fieldNames | "decision" | "spec";
export type CompassRecord = {
  id: string;
  kind: Kind;
  path: string;
  line: number;
  text: string;
  /** The first sentence. */
  lead: string;
  refs: { key: ReferenceKey; id: string; line: number }[];
};
export type Source = { path: string; kind: Kind; text: string };
export type Graph = {
  records: Map<string, CompassRecord>;
  errors: string[];
  /** Words in the prose of specs, which may cite facts, and the IDs that code refers to. */
  mentioned: Set<string>;
};
type Fail = (index: number, message: string) => void;

const idPattern = /^[a-z0-9]+(?:-[a-z0-9]+)*$/;
const fieldPattern = /^- ([^:]+):[ \t]*(.*)$/;

export function splitLines(text: string): string[] {
  return text.split(/\r\n|\n|\r/);
}

function validDate(value: string): boolean {
  const date = new Date(`${value}T00:00:00.000Z`);
  return /^\d{4}-\d{2}-\d{2}$/.test(value) && !Number.isNaN(date.getTime()) && date.toISOString().startsWith(value);
}

/** Indexes of the lines in code fences, including the fences themselves. */
export function fencedLines(lines: string[], unclosed?: Fail): Set<number> {
  const fenced = new Set<number>();
  let open: { marks: string; index: number } | undefined;
  for (const [index, line] of lines.entries()) {
    const [, marks = "", rest = ""] = /^ {0,3}(`{3,}|~{3,})(.*)$/.exec(line) ?? [];
    if (open) {
      fenced.add(index);
      if (marks.startsWith(open.marks) && !rest.trim()) {
        open = undefined;
      }
    } else if (marks && !(marks.startsWith("`") && rest.includes("`"))) {
      fenced.add(index);
      open = { marks, index };
    }
  }
  if (open) {
    unclosed?.(open.index, "unclosed code fence");
  }
  return fenced;
}

/** The first sentence between two lines, skipping blank lines, headings and code, or undefined without prose. */
function leadSentence(lines: string[], fenced: Set<number>, start: number, end: number): string | undefined {
  const isText = (index: number) => index < end && !!lines[index]?.trim() && !fenced.has(index);
  let first = start;
  while (first < end && (!isText(first) || /^ {0,3}#{1,6}(?=[ \t]|$)/.test(lines[first] ?? ""))) {
    first++;
  }
  let last = first;
  while (isText(last)) {
    last++;
  }
  const paragraph = lines.slice(first, last).join(" ").trim().replace(/\s+/g, " ").replace(/^(?:[-+*]|\d+[.)])\s+/, "");
  return paragraph ? /^.*?[.!?](?=\s|$)/.exec(paragraph)?.[0] ?? paragraph : undefined;
}

function addRecord(graph: Graph, record: CompassRecord, fail: Fail): void {
  const previous = graph.records.get(record.id);
  if (previous) {
    fail(record.line - 1, `duplicate ID ${record.id} (first defined at ${previous.path}:${String(previous.line)})`);
  } else {
    graph.records.set(record.id, record);
  }
}

function parseDecision(graph: Graph, path: string, lines: string[], fail: Fail): void {
  const id = basename(path, ".md");
  const close = lines.indexOf("---", 1);
  if (!idPattern.test(id)) {
    fail(0, "invalid decision filename; expected a lowercase kebab-case slug followed by .md");
    return;
  }
  if (lines[0] !== "---") {
    fail(0, "decision frontmatter must start with '---' on line 1");
    return;
  }
  if (close === -1) {
    fail(0, "unclosed decision frontmatter; expected closing '---'");
    return;
  }

  const refs: CompassRecord["refs"] = [];
  const seen = new Set<string>();
  for (let index = 1; index < close; index++) {
    const [, key, rawValue = ""] = /^([^:\s]+):(?:[ \t]+(.*))?$/.exec(lines[index] ?? "") ?? [];
    const value = rawValue.trim();
    if (key === undefined) {
      fail(index, "frontmatter fields must be single-line 'key: value' entries");
    } else if (seen.has(key)) {
      fail(index, `duplicate frontmatter key ${key}`);
    } else if (key === "date") {
      if (!validDate(value)) {
        fail(index, "date must be a valid calendar date (YYYY-MM-DD)");
      }
    } else if (Object.hasOwn(referenceKinds, key)) {
      const list = /^\[(.*)\]$/.exec(value)?.[1]?.trim();
      if (!list || list.endsWith(",")) {
        fail(index, `${key} must be a non-empty inline list without a trailing comma`);
      }
      for (const reference of list ? list.split(",").map((part) => part.trim()) : []) {
        if (idPattern.test(reference)) {
          refs.push({ key: key as ReferenceKey, id: reference, line: index + 1 });
        } else {
          fail(index, `${key} expects lowercase kebab-case IDs; got ${JSON.stringify(reference)}`);
        }
      }
    } else {
      fail(index, `unknown frontmatter key ${key}`);
    }
    seen.add(key ?? "");
  }
  if (!seen.has("date")) {
    fail(0, `${id} is missing date frontmatter`);
  }

  const title = lines.findIndex((line, index) => index > close && line.trim());
  if (/^#[ \t]+(.+?)\s*$/.exec(lines[title] ?? "")?.[1] !== id) {
    fail(title === -1 ? lines.length - 1 : title, `decision body must start with '# ${id}'`);
    return;
  }
  const lead = leadSentence(lines, fencedLines(lines, fail), title + 1, lines.length);
  if (lead === undefined) {
    fail(title, `${id} must have a non-empty prose body`);
  }
  addRecord(graph, { id, kind: "decision", path, line: 1, text: lines.join("\n").trimEnd(), lead: lead ?? "", refs }, fail);
}

/** Check the `- Key: Value` lines that end a principle or fact, and return where they start. */
function parseFields(kind: keyof typeof fieldNames, id: string, lines: string[], start: number, end: number, fail: Fail): number {
  const { required, optional } = fieldNames[kind];
  let first = end;
  while (first > start && fieldPattern.test(lines[first - 1] ?? "")) {
    first--;
  }
  const seen = new Set<string>();
  for (let index = first; index < end; index++) {
    const [, key = "", rawValue = ""] = fieldPattern.exec(lines[index] ?? "") ?? [];
    const value = rawValue.trim();
    if (seen.has(key)) {
      fail(index, `duplicate metadata key ${key}`);
    } else if (![...required, ...optional].some((name) => name === key)) {
      fail(index, `unknown metadata key ${key}`);
    } else if (key === "Context" && !validDate(/^([^;]+);\s*\S/.exec(value)?.[1] ?? "")) {
      fail(index, "Context must be a valid calendar date (YYYY-MM-DD) followed by ';' and a scope");
    } else if (!value) {
      fail(index, `${key} must not be empty`);
    }
    seen.add(key);
  }
  for (const key of required) {
    if (!seen.has(key)) {
      fail(start - 1, `${id} is missing ${key} metadata`);
    }
  }
  return first;
}

/** Parse a file whose `## <id>` headings each start a record. */
function parseSections(graph: Graph, path: string, kind: Exclude<Kind, "decision">, lines: string[], fail: Fail): void {
  const fenced = fencedLines(lines, fail);
  const headings: number[] = [];
  for (const [index, line] of lines.entries()) {
    if (fenced.has(index)) {
      continue;
    }
    if (/^ {0,3}##(?=[ \t]|$)/.test(line)) {
      headings.push(index);
    }
    if (kind === "spec") {
      for (const [word] of line.matchAll(/(?<![\w-])[a-z0-9]+(?:-[a-z0-9]+)*(?![\w-])/g)) {
        graph.mentioned.add(word);
      }
    }
  }
  const title = lines.findIndex((line) => line.trim());
  const stray = lines.slice(0, headings[0]).findIndex((line, index) =>
    line.trim() && !(index === title && /^ {0,3}#(?=[ \t]|$)/.test(line)));
  if (stray !== -1) {
    fail(stray, "only a title may come before the first record; move this text into a record, or it is never listed or compared");
  }
  for (const [position, index] of headings.entries()) {
    const id = (lines[index] ?? "").trimStart().slice(2).trim();
    if (!idPattern.test(id)) {
      fail(index, `malformed H2; expected a lowercase kebab-case record ID, got ${JSON.stringify(id)}`);
      continue;
    }
    let end = headings[position + 1] ?? lines.length;
    while (!lines[end - 1]?.trim()) {
      end--;
    }
    const lead = leadSentence(lines, fenced, index + 1, kind === "spec" ? end : parseFields(kind, id, lines, index + 1, end, fail));
    if (lead === undefined) {
      fail(index, `${id} must have non-empty prose${kind === "spec" ? "" : " before metadata"}`);
    }
    const text = lines.slice(index + 1, end).join("\n").trimStart();
    addRecord(graph, { id, kind, path, line: index + 1, text, lead: lead ?? "", refs: [] }, fail);
  }
}

export function loadGraph(sources: Iterable<Source>): Graph {
  const graph: Graph = { records: new Map(), errors: [], mentioned: new Set() };
  for (const { path, kind, text } of sources) {
    const fail: Fail = (index, message) => {
      graph.errors.push(`${path}:${String(index + 1)}: ${message}`);
    };
    if (kind === "decision") {
      parseDecision(graph, path, splitLines(text), fail);
    } else {
      parseSections(graph, path, kind, splitLines(text), fail);
    }
  }
  return graph;
}

function* workingSources({ repo, principles, facts, decisions, specs }: Project): Iterable<Source> {
  const text = ifPresent(() => readFileSync(resolve(repo, principles), "utf8"));
  if (text !== undefined) {
    yield { path: principles, kind: "principle", text };
  }
  for (const [dir, kind] of [[facts, "fact"], [decisions, "decision"], [specs, "spec"]] as const) {
    const files = ifPresent(() => readdirSync(resolve(repo, dir), { withFileTypes: true })) ?? [];
    for (const name of files.filter((file) => file.isFile() && file.name.endsWith(".md")).map((file) => file.name).sort()) {
      yield { path: `${dir}/${name}`, kind, text: readFileSync(resolve(repo, dir, name), "utf8") };
    }
  }
}

/** Indexes of the `## Active` headings in goals.md. */
function activeHeadings(lines: string[]): number[] {
  const fenced = fencedLines(lines);
  return [...lines.keys()].filter((index) => !fenced.has(index) && /^ {0,3}##[ \t]+Active\b/i.test(lines[index] ?? ""));
}

function goalLines({ repo, goals }: Project): string[] {
  return splitLines(ifPresent(() => readFileSync(resolve(repo, goals), "utf8")) ?? "");
}

export function activeGoal(project: Project): string | undefined {
  const lines = goalLines(project);
  const [index] = activeHeadings(lines);
  return index === undefined ? undefined : lines[index]?.trim();
}

/** Check the `@compass <id>` marks that point from the rest of the repository to a record. */
function checkMarks(graph: Graph, { repo, root }: Project): void {
  const successors = new Map([...graph.records.values()].flatMap(({ id, refs }) =>
    refs.filter(({ key }) => key === "supersedes").map((ref): [string, string] => [ref.id, id])));
  const { stdout } = git(repo, "grep", "--untracked", "-I", "-n", "-o", "-E", "@compass [a-z0-9]+(-[a-z0-9]+)*",
    "--", ".", `:!${root}`, ":!.agents/skills/compass");
  for (const [, location = "", id = ""] of stdout.matchAll(/^(.*:\d+):@compass (.*)$/gm)) {
    graph.mentioned.add(id);
    if (!graph.records.has(id)) {
      const successor = successors.get(id);
      graph.errors.push(`${location}: marked record ${id} ${successor
        ? `was replaced by ${successor}; point the mark there once that record explains this code`
        : "does not exist"}`);
    }
  }
}

/** Load the working tree and check everything, including references. Problems are in `errors`. */
export function checkProject(project: Project): Graph {
  const graph = loadGraph(workingSources(project));
  for (const { id: own, path, refs } of graph.records.values()) {
    for (const { key, id, line } of refs) {
      const target = graph.records.get(id);
      const problem = target && target.kind !== referenceKinds[key]
        ? `${key} references ${id}, which is not a ${referenceKinds[key]}`
        : key === "supersedes"
          ? target && `superseded decision '${id}' must be removed from active ${project.decisions}/`
          : !target
            ? `${key} references missing record ${id}`
            : id === own ? `depends cannot reference itself (${id})` : undefined;
      if (problem) {
        graph.errors.push(`${path}:${String(line)}: ${problem}`);
      }
    }
  }
  checkMarks(graph, project);
  for (const index of activeHeadings(goalLines(project)).slice(1)) {
    graph.errors.push(`${project.goals}:${String(index + 1)}: multiple Active slices in ${project.goals}; keep at most one Active slice at a time`);
  }
  return graph;
}
