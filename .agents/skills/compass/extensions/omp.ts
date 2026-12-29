import { runHook } from "./run-hook.ts";

// The parts of omp's extension API used here. Declared locally so this file needs no packages.
type Context = { cwd: string; agent: { kind: string } };
type Message = { customType: string; content: string; display: boolean; attribution: "agent" };
type Omp = {
  on(event: "session_start" | "session_clear" | "session_compact", handler: () => void): void;
  on(event: "before_agent_start", handler: (event: { reason: string }, ctx: Context) => Promise<{ message: Message } | undefined>): void;
  on(
    event: "session_stop",
    handler: (event: { stop_hook_active: boolean }, ctx: Context) => Promise<{ decision: "block"; reason: string } | undefined>,
  ): void;
};

export default function compass(omp: Omp): void {
  let oriented = false;
  for (const event of ["session_start", "session_clear", "session_compact"] as const) {
    omp.on(event as "session_start", () => {
      oriented = false;
    });
  }

  omp.on("before_agent_start", async ({ reason }, { cwd, agent }) => {
    if (oriented || agent.kind !== "main" || reason === "revive") {
      return undefined;
    }
    oriented = true;
    const content = await runHook("session-start", cwd);
    return content ? { message: { customType: "compass", content, display: false, attribution: "agent" } } : undefined;
  });

  omp.on("session_stop", async ({ stop_hook_active }, { cwd, agent }) => {
    // One nudge per turn, so an agent that cannot fix the records can still finish.
    const reason = agent.kind !== "main" || stop_hook_active ? undefined : await runHook("stop", cwd);
    return reason ? { decision: "block", reason } : undefined;
  });
}
