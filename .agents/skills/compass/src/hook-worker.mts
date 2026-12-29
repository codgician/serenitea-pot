import { parentPort, workerData } from "node:worker_threads";
import { sessionStart, stopProblem } from "./hook.mts";

// extensions/run-hook.ts starts this. A running session may have loaded an older version of that file.
const { event, cwd } = workerData as { event: "session-start" | "stop"; cwd: string };
parentPort?.postMessage(event === "stop" ? stopProblem(cwd) : sessionStart(cwd));
