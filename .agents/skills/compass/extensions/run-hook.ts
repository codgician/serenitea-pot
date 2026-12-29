import { once } from "node:events";
import { Worker } from "node:worker_threads";

/** What the agent should be told, if anything. Rejects when the copy on disk cannot run; the agent then shows the error. */
export async function runHook(event: "session-start" | "stop", cwd: string): Promise<string | undefined> {
  // A worker loads the copy on disk anew each time. @compass shared-hook-logic
  const worker = new Worker(new URL("../src/hook-worker.mts", import.meta.url), { workerData: { event, cwd } });
  const [text] = (await once(worker, "message")) as [string | undefined];
  return text;
}
