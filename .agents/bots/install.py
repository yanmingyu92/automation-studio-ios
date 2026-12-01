#!/usr/bin/env python3
"""Install the bot team's SOUL files and automations into Orca on this Mac.

Orca creates a bot only when its owner presses Create, so this script never creates
one. It copies each SOUL.md into the matching existing bot folder and creates that
bot's automations disabled, skipping any that already exist by name. Safe to re-run.

    python3 .agents/bots/install.py            # report what would change
    python3 .agents/bots/install.py --apply    # copy SOUL files, create automations
"""

from __future__ import annotations

import argparse
import json
import shutil
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
ORCA_BOTS = Path.home() / ".orca" / "bots"


def repository() -> str:
    url = json.loads((ROOT / "Release" / "apps.json").read_text())["repository_url"]
    return url.split("github.com/", 1)[1]


def installed_bots() -> dict[str, tuple[Path, str]]:
    found = {}
    for manifest in ORCA_BOTS.glob("*/bot.json"):
        try:
            data = json.loads(manifest.read_text())
        except (OSError, json.JSONDecodeError):
            continue
        found[data.get("name", "")] = (manifest.parent, data.get("agent", ""))
    return found


def existing_automations() -> set[str]:
    result = subprocess.run(
        ["orca", "automations", "list", "--json"], capture_output=True, text=True, check=True
    )
    payload = json.loads(result.stdout)
    return {item["name"] for item in payload["result"]["automations"]}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--apply", action="store_true", help="make the changes")
    arguments = parser.parse_args()

    team = json.loads((HERE / "team.json").read_text())
    bots = installed_bots()
    repo = repository()
    missing = []

    for bot in team["bots"]:
        name = bot["name"]
        if name not in bots:
            missing.append(bot)
            continue
        folder, agent = bots[name]
        if agent != bot["agent"]:
            print(f"WARNING {name}: runs on '{agent}', expected '{bot['agent']}'. Change it in Orca.")
        source = HERE / bot["slug"] / "SOUL.md"
        target = folder / "SOUL.md"
        if target.exists() and target.read_text() == source.read_text():
            print(f"ok      {name}: SOUL.md is current")
        elif arguments.apply:
            shutil.copyfile(source, target)
            print(f"updated {name}: SOUL.md")
        else:
            print(f"would update {name}: SOUL.md")

    if missing:
        print("\nCreate these in Orca (Bots > + > New bot > Start from scratch), then re-run:")
        for bot in missing:
            print(f"- Name: {bot['name']}   Agent: {bot['agent']}\n  Purpose: {bot['purpose']}")

    known = existing_automations()
    for automation in team["automations"]:
        name = automation["name"]
        if automation["bot"] not in bots:
            print(f"skipped {name}: bot not created yet")
            continue
        if name in known:
            print(f"ok      {name}: exists")
            continue
        command = ["orca", "automations", "create", "--name", name, "--bot", automation["bot"],
                   "--prompt", automation["prompt"], "--disabled", "--json"]
        if "on" in automation:
            command += ["--on", automation["on"].format(repo=repo)]
        else:
            command += automation["schedule"]
        if not arguments.apply:
            print(f"would create {name} (disabled)")
            continue
        result = subprocess.run(command, capture_output=True, text=True)
        if result.returncode == 0:
            print(f"created {name} (disabled)")
        else:
            print(f"FAILED  {name}: {(result.stderr or result.stdout).strip()[:300]}")

    if not arguments.apply:
        print("\nDry run. Re-run with --apply to make these changes.")
    return 1 if missing else 0


if __name__ == "__main__":
    sys.exit(main())
