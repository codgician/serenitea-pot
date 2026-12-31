import { parentPort, workerData } from "node:worker_threads";
import { sessionStart } from "./hook.mts";

// extensions/run-hook.ts starts this. A running session may have loaded an older version of that file, with other events.
const { event, cwd } = workerData as { event: string; cwd: string };
parentPort?.postMessage(event === "session-start" ? sessionStart(cwd) : undefined);
