import { spawnSync } from "node:child_process";
import { mkdtempSync, readFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { parseArgs } from "node:util";
import tool from "../package.json" with { type: "json" };
import { errorMessage, requireProject, type Project } from "./config.mts";
import { gitOutput } from "./git.mts";
import { answerHook } from "./hook.mts";
import { showCheck, showContext, showDiff } from "./review.mts";

const usage = `Usage: compass <command>

  check                          Validate the records
  context                        List the active goal and every record
  diff [--base <rev>]            Show what changed in the records and the decisions it affects
  update                         Replace this copy of Compass with the latest one
  hook (session-start | stop)    Answer an agent hook; JSON on stdin`;

/** Fetch the latest Compass and let its installer replace this copy. */
function update({ repo }: Project): number {
  const checkout = mkdtempSync(join(tmpdir(), "compass-update-"));
  try {
    gitOutput(repo, "clone", "--quiet", "--depth=1", tool.homepage, checkout);
    const { status, error } = spawnSync(process.execPath, [join(checkout, "install.mts"), repo], { stdio: "inherit" });
    if (error) {
      throw error;
    }
    return status ?? 1;
  } finally {
    rmSync(checkout, { recursive: true, force: true });
  }
}

/** Run one command and return its exit code. */
export function main(args: string[]): number {
  try {
    const { values, positionals } = parseArgs({
      args,
      options: { base: { type: "string" }, help: { type: "boolean", short: "h" }, version: { type: "boolean" } },
      allowPositionals: true,
    });
    const command = positionals.join(" ");
    if (values.version) {
      console.log(tool.version);
    } else if (values.help || command === "help") {
      console.log(usage);
    } else if (command === "hook session-start" || command === "hook stop") {
      const answer = answerHook(command.slice(5), readFileSync(0, "utf8"));
      if (answer) {
        console.log(answer);
      }
    } else if (command === "diff") {
      showDiff(requireProject(process.cwd()), values.base);
    } else if (values.base !== undefined) {
      throw new Error(usage);
    } else if (command === "check") {
      showCheck(requireProject(process.cwd()));
    } else if (command === "context") {
      showContext(requireProject(process.cwd()));
    } else if (command === "update") {
      return update(requireProject(process.cwd()));
    } else {
      throw new Error(usage);
    }
    return 0;
  } catch (error) {
    console.error(errorMessage(error));
    return 1;
  }
}
