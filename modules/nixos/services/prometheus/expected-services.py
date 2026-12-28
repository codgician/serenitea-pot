"""List the services that systemd starts at boot and that should keep running.

Follows the dependencies of default.target through a directory of unit files, and
prints a metric for each service it finds. Left out are oneshot services, services
that only start under a condition, and names without a unit file.
"""

import re
import sys
from pathlib import Path

DEPENDENCIES = {"Wants", "Requires", "BindsTo", "Upholds"}

root = Path(sys.argv[1])


def resolve(unit):
    """Return the unit that an alias such as default.target stands for."""
    path = root / unit
    while path.is_symlink():
        target = path.readlink()
        if target.name not in (unit, "null") and "@" not in target.name:
            return resolve(target.name)
        path = path.parent / target
    return unit


def settings(unit):
    """Return the settings of a unit file and its drop-ins, in order."""
    template = re.sub(r"@.*(?=\.)", "@", unit)
    names = list(dict.fromkeys([unit, template]))
    files = [root / name for name in names if (root / name).exists()][:1]
    if files:
        files += [f for name in names for f in sorted((root / f"{name}.d").glob("*.conf"))]
    for file in files:
        for line in file.read_text().splitlines():
            key, separator, value = line.partition("=")
            if separator:
                yield key.strip(), value.strip()


def visit(unit):
    """Return whether a unit should keep running, and the units it pulls in."""
    found = list(settings(unit))
    kind = dict(found).get("Type", "simple")
    conditional = any(key.startswith(("Condition", "Assert")) for key, _ in found)
    keeps_running = bool(found) and kind != "oneshot" and not conditional
    pulls_in = [name for key, value in found if key in DEPENDENCIES for name in value.split()]
    for suffix in ("wants", "requires", "upholds"):
        pulls_in += [link.name for link in (root / f"{unit}.{suffix}").glob("*")]
    return unit.endswith(".service") and keeps_running, pulls_in


seen = set()
expected = []
queue = ["default.target"]
while queue:
    unit = resolve(queue.pop())
    if unit in seen:
        continue
    seen.add(unit)
    keeps_running, pulls_in = visit(unit)
    if keeps_running:
        expected.append(unit)
    queue += pulls_in

print("# HELP nixos_service_expected Services that start at boot and should keep running.")
print("# TYPE nixos_service_expected gauge")
for unit in sorted(expected):
    name = unit.replace("\\", "\\\\")
    print(f'nixos_service_expected{{name="{name}"}} 1')
