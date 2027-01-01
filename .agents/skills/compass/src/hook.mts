import { readFileSync } from "node:fs";
import { join } from "node:path";
import { errorMessage, findProject, ifPresent, launcher } from "./config.mts";
import { activeGoal } from "./records.mts";

// Every agent integration asks this file what to say; only the delivery differs per host.

const inbox = ".compass/inbox.md";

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
      "Before changing behavior, use the compass skill. When the owner states a lasting choice, constraint or promise about this repository, or approves one you proposed, leave it where the next session will see it before you finish: in a comment at the code it is about, or in a record if there is no such code.",
      `CLI: ${launcher}`,
    );
    return lines.join("\n");
  } catch (error) {
    return `[Compass] ${errorMessage(error)}`;
  }
}

/** Answer the command hook for a new session: host JSON on stdin in, host JSON (or nothing) out. */
export function answerHook(input: string): string | undefined {
  const parsed: unknown = JSON.parse(input.trim() || "{}");
  const payload = new Map<string, unknown>(Object.entries(parsed ?? {}));
  // Answer only the hooks written for Copilot, or every message would appear twice. @compass copilot-claude-settings
  const copilot = payload.has("sessionId");
  if (!copilot && process.env.COPILOT_HOOK_DEPTH) {
    return undefined;
  }
  const from = payload.get("cwd");
  const additionalContext = sessionStart(typeof from === "string" ? from : process.cwd());
  // Each agent reads only its own field. @compass copilot-hook-output @compass codex-hook-output
  return additionalContext && JSON.stringify(copilot
    ? { additionalContext }
    : { hookSpecificOutput: { hookEventName: "SessionStart", additionalContext } });
}
