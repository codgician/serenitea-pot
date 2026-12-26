import { readFileSync } from "node:fs";
import { join } from "node:path";
import { errorMessage, findProject, ifPresent, launcher } from "./config.mts";
import { activeGoal, checkProject } from "./records.mts";

// Every agent integration asks these functions what to say; only the delivery differs per host.

const inbox = ".compass/inbox.md";
const readPackage = () => ifPresent(() => readFileSync(new URL("../package.json", import.meta.url), "utf8"));
const loadedPackage = readPackage();

/** Orientation for a new or compacted session, or undefined outside a Compass repository. */
export function sessionStart(cwd: string): string | undefined {
  try {
    const project = findProject(cwd);
    if (!project) {
      return undefined;
    }
    const lines = [`[Compass] This repository records its goals, principles, facts, decisions and specs in ${project.root}/.`];
    const goal = activeGoal(project);
    if (goal) {
      lines.push(`Current goal: ${goal.replace(/^#+\s*/, "")}`);
    }
    const candidates = ifPresent(() => readFileSync(join(project.repo, inbox), "utf8"))?.match(/^- .+/gm) ?? [];
    if (candidates.length) {
      lines.push(`${String(candidates.length)} open in ${inbox}, for the owner to settle when it fits the task:`, ...candidates.slice(0, 5));
    }
    lines.push(
      "Before changing behavior, use the compass skill. When the owner states a lasting choice, constraint or promise about this repository, or approves one you proposed, record it before you finish.",
      `CLI: ${launcher}`,
    );
    return lines.join("\n");
  } catch (error) {
    return `[Compass] ${errorMessage(error)}`;
  }
}

/** Why the agent should not finish yet, or undefined when the records are valid. */
export function stopProblem(cwd: string): string | undefined {
  // omp and pi keep running the code they loaded after an update replaces it, and its rules may be outdated.
  if (readPackage() !== loadedPackage) {
    return undefined;
  }
  let errors: string[];
  try {
    const project = findProject(cwd);
    errors = project ? checkProject(project).errors : [];
  } catch (error) {
    errors = [errorMessage(error)];
  }
  return errors.length
    ? `[Compass] The records do not pass \`compass check\`:\n${errors.slice(0, 20).join("\n")}\nFix them and run \`${launcher} check\`. If you did not cause this and the task does not cover it, tell the user instead of changing the records.`
    : undefined;
}

/** Answer one command hook: host JSON on stdin in, host JSON (or nothing) out. */
export function answerHook(event: string, input: string): string | undefined {
  const parsed: unknown = JSON.parse(input.trim() || "{}");
  const payload = new Map<string, unknown>(Object.entries(parsed ?? {}));
  // Answer only the hooks written for Copilot, or every message would appear twice. @compass copilot-claude-settings
  const copilot = payload.has("sessionId");
  if (!copilot && process.env.COPILOT_HOOK_DEPTH) {
    return undefined;
  }
  const from = payload.get("cwd");
  const cwd = typeof from === "string" ? from : process.cwd();

  if (event === "stop") {
    // One nudge per turn: a model that cannot fix the records must still be able to finish.
    const reason = payload.get("stop_hook_active") === true ? undefined : stopProblem(cwd);
    return reason && JSON.stringify({ decision: "block", reason });
  }
  const additionalContext = sessionStart(cwd);
  // @compass copilot-hook-output @compass codex-hook-output
  return additionalContext && JSON.stringify(copilot
    ? { additionalContext }
    : { hookSpecificOutput: { hookEventName: "SessionStart", additionalContext } });
}
