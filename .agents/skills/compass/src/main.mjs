import module from "node:module";

// Plain JavaScript, so a Node.js that cannot load TypeScript still reaches this check.
// scripts/compass turns exit code 78 into the "needs a newer Node.js" message.
if (process.features.typescript) {
  // Hooks run on every message; without the cache, stripping types takes most of the run time.
  module.enableCompileCache();
  const { main } = await import("./cli.mts");
  process.exitCode = main(process.argv.slice(2));
} else {
  process.exitCode = 78;
}
