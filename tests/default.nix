# Each folder gives `checks` and, for VM tests run on demand, `vmTests`.
# CI time is scarce. Add a check only for what evaluating the hosts misses, and let CI run a VM test
# only if nothing else can catch the failure and a host depends on it.
args@{ lib, ... }:

let
  tests = map (name: import ./${name} args) (lib.codgician.getFolderNames ./.);
in
{
  checks = lib.mergeAttrsList (map (test: test.checks or { }) tests);
  vmTests = lib.mergeAttrsList (map (test: test.vmTests or { }) tests);
}
