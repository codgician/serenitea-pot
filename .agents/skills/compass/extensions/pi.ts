import { runHook } from "./run-hook.ts";

// The parts of pi's extension API used here. Declared locally so this file needs no packages.
type Context = { cwd: string };
type Message = { customType: string; content: string; display: boolean };
type Pi = {
  on(event: "session_start" | "session_compact", handler: () => void): void;
  on(event: "before_agent_start", handler: (event: unknown, ctx: Context) => Promise<{ message: Message } | undefined>): void;
  on(
    event: "agent_before_settle",
    handler: (event: { entries: unknown[] }, ctx: Context) => Promise<{ entries: unknown[]; continue: true } | undefined>,
  ): void;
};

const message = (content: string): Message => ({ customType: "compass", content, display: false });

export default function compass(pi: Pi): void {
  let oriented = false;
  let nudged = false;
  for (const event of ["session_start", "session_compact"] as const) {
    pi.on(event as "session_start", () => {
      oriented = false;
    });
  }

  pi.on("before_agent_start", async (_event, { cwd }) => {
    nudged = false;
    if (oriented) {
      return undefined;
    }
    oriented = true;
    const content = await runHook("session-start", cwd);
    return content ? { message: message(content) } : undefined;
  });

  pi.on("agent_before_settle", async ({ entries }, { cwd }) => {
    // One nudge per run, so an agent that cannot fix the records can still finish.
    const problem = nudged ? undefined : await runHook("stop", cwd);
    if (!problem) {
      return undefined;
    }
    nudged = true;
    return { entries: [...entries, { type: "custom_message", ...message(problem) }], continue: true };
  });
}
