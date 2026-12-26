import { sessionStart, stopProblem } from "../src/hook.mts";

// The parts of pi's extension API used here. Declared locally so this file needs no packages.
type Context = { cwd: string };
type Message = { customType: string; content: string; display: boolean };
type Pi = {
  on(event: "session_start" | "session_compact", handler: () => void): void;
  on(event: "before_agent_start", handler: (event: unknown, ctx: Context) => { message: Message } | undefined): void;
  on(
    event: "agent_before_settle",
    handler: (event: { entries: unknown[] }, ctx: Context) => { entries: unknown[]; continue: true } | undefined,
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

  pi.on("before_agent_start", (_event, { cwd }) => {
    nudged = false;
    const content = oriented ? undefined : sessionStart(cwd);
    oriented = true;
    return content ? { message: message(content) } : undefined;
  });

  pi.on("agent_before_settle", ({ entries }, { cwd }) => {
    // One nudge per run, so an agent that cannot fix the records can still finish.
    const problem = nudged ? undefined : stopProblem(cwd);
    if (!problem) {
      return undefined;
    }
    nudged = true;
    return { entries: [...entries, { type: "custom_message", ...message(problem) }], continue: true };
  });
}
