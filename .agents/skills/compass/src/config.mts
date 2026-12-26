import { existsSync, readFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

/** A repository that opted in with `compass.json`. Record paths are relative to `repo` and use `/`. */
export type Project = {
  repo: string;
  root: string;
  goals: string;
  principles: string;
  facts: string;
  decisions: string;
  specs: string;
};

export const configFile = "compass.json";
export const configVersion = 1;
export const defaultRoot = "docs";
export const launcher = fileURLToPath(new URL("../scripts/compass", import.meta.url));

export function projectAt(repo: string, root: string): Project {
  return {
    repo,
    root,
    goals: `${root}/goals.md`,
    principles: `${root}/principles.md`,
    facts: `${root}/facts.md`,
    decisions: `${root}/decisions`,
    specs: `${root}/specs`,
  };
}

export function requireRoot(root: unknown): string {
  if (typeof root !== "string" || !root.split("/").every((part) => /^[^\\:]+$/.test(part) && part !== "." && part !== "..")) {
    throw new Error(`root must be a directory path inside the repository, such as "docs"; got ${JSON.stringify(root)}`);
  }
  return root;
}

/** Return the record directory that a `compass.json` selects. */
export function parseConfig(text: string): string {
  try {
    const config: unknown = JSON.parse(text);
    if (!config || typeof config !== "object" || Array.isArray(config)) {
      throw new Error("expected a JSON object");
    }
    const { version, root, ...unknown } = config as Record<string, unknown>;
    if (typeof version === "number" && version > configVersion) {
      throw new Error(`format version ${String(version)} needs a newer Compass; this one supports version ${String(configVersion)}`);
    }
    if (version !== configVersion) {
      throw new Error(`version must be ${String(configVersion)}`);
    }
    const [key] = Object.keys(unknown);
    if (key !== undefined) {
      throw new Error(`unknown key ${JSON.stringify(key)}`);
    }
    return requireRoot(root ?? defaultRoot);
  } catch (error) {
    throw new Error(`${configFile}: ${errorMessage(error)}`);
  }
}

/** Find the nearest `compass.json`, without leaving the Git repository that contains `start`. */
export function findProject(start: string): Project | undefined {
  for (let dir = resolve(start); ; dir = dirname(dir)) {
    const text = ifPresent(() => readFileSync(join(dir, configFile), "utf8"));
    if (text !== undefined) {
      return projectAt(dir, parseConfig(text));
    }
    if (existsSync(join(dir, ".git")) || dir === dirname(dir)) {
      return undefined;
    }
  }
}

export function requireProject(start: string): Project {
  const project = findProject(start);
  if (!project) {
    throw new Error(`No ${configFile} found for ${resolve(start)}. See https://github.com/codgician/compass to set one up.`);
  }
  return project;
}

export function ifPresent<T>(read: () => T): T | undefined {
  try {
    return read();
  } catch (error) {
    if (error instanceof Error && "code" in error && error.code === "ENOENT") {
      return undefined;
    }
    throw error;
  }
}

export function errorMessage(error: unknown): string {
  return error instanceof Error ? error.message : String(error);
}
