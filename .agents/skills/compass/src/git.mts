import { spawnSync } from "node:child_process";
import { configFile, parseConfig, projectAt, type Project } from "./config.mts";
import type { Kind, Source } from "./records.mts";

// Paths at a revision start with `./` so that a project below the Git root resolves too.

export function git(cwd: string, ...args: string[]) {
  const result = spawnSync("git", args, { cwd, encoding: "utf8", maxBuffer: 256 * 1024 * 1024 });
  if (result.error) {
    throw result.error;
  }
  return result;
}

export function gitOutput(cwd: string, ...args: [string, ...string[]]): string {
  const { status, stdout, stderr } = git(cwd, ...args);
  if (status !== 0) {
    throw new Error(`git ${args[0]} failed: ${stderr.trim() || "no output"}`);
  }
  return stdout;
}

/** The remote-tracking default branch, or `origin/main` when the clone does not say. */
export function defaultBranch(repo: string): string {
  const head = git(repo, "symbolic-ref", "--quiet", "--short", "refs/remotes/origin/HEAD");
  return head.status === 0 ? head.stdout.trim() : "origin/main";
}

/** The commit named by `rev`, or where the current branch left the default branch. */
export function resolveBase(repo: string, rev: string | undefined): string {
  const branch = defaultBranch(repo);
  const { status, stdout } = rev === undefined
    ? git(repo, "merge-base", "HEAD", branch)
    : git(repo, "rev-parse", "--verify", "--end-of-options", `${rev}^{commit}`);
  if (status !== 0) {
    throw new Error(`Cannot compare with ${rev ?? branch}. Fetch the required Git history or pass --base <rev> naming an existing commit.`);
  }
  return stdout.trim();
}

export function revisionFile(repo: string, revision: string, path: string): string | undefined {
  return gitOutput(repo, "ls-tree", "--name-only", revision, "--", path)
    ? gitOutput(repo, "show", `${revision}:./${path}`)
    : undefined;
}

/** The project as `revision` configured it, so a moved record directory still compares. */
export function projectAtRevision(project: Project, revision: string): Project {
  const config = revisionFile(project.repo, revision, configFile);
  return config === undefined ? project : projectAt(project.repo, parseConfig(config));
}

export function* revisionSources({ repo, principles, facts, decisions, specs }: Project, revision: string): Iterable<Source> {
  const paths = gitOutput(repo, "ls-tree", "-r", "--name-only", "-z", revision, "--", principles, facts, decisions, specs).split("\0");
  for (const path of paths) {
    const dir = path.endsWith(".md") ? path.slice(0, path.lastIndexOf("/")) : "";
    const kind: Kind | undefined = path === principles ? "principle"
      : path === facts ? "fact"
        : dir === decisions ? "decision"
          : dir === specs ? "spec" : undefined;
    if (kind) {
      yield { path, kind, text: gitOutput(repo, "show", `${revision}:./${path}`) };
    }
  }
}
