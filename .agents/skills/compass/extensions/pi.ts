import { runHook } from "./run-hook.ts";

// The parts of pi's extension API used here. Declared locally so this file needs no packages.
type Context = { cwd: string };
type Message = { customType: string; content: string; display: boolean };
type Pi = {
  on(event: "session_start" | "session_compact", handler: () => void): void;
  on(event: "before_agent_start", handler: (event: unknown, ctx: Context) => Promise<{ message: Message } | undefined>): void;
};

export default function compass(pi: Pi): void {
  let oriented = false;
  for (const event of ["session_start", "session_compact"] as const) {
    pi.on(event as "session_start", () => {
      oriented = false;
    });
  }

  pi.on("before_agent_start", async (_event, { cwd }) => {
    if (oriented) {
      return undefined;
    }
    oriented = true;
    const content = await runHook("session-start", cwd);
    return content ? { message: { customType: "compass", content, display: false } } : undefined;
  });
}
