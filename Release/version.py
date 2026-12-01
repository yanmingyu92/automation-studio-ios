#!/usr/bin/env python3
import argparse
import json
import os
import re
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
VERSION_PATTERN = re.compile(r"^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$")
SETTING_PATTERNS = {
    "marketing_version": re.compile(r"^MARKETING_VERSION\s*=\s*(\S+)\s*$"),
    "build": re.compile(r"^CURRENT_PROJECT_VERSION\s*=\s*(\S+)\s*$"),
}


def load_apps():
    return json.loads((ROOT / "Release" / "apps.json").read_text(encoding="utf-8"))["apps"]


def select_apps(name):
    apps = load_apps()
    if name == "all":
        return apps
    matches = [app for app in apps if app["name"] == name]
    if not matches:
        raise ValueError(f"Unknown app: {name}")
    return matches


def version_path(app):
    return ROOT / app["path"] / "Config" / "Version.xcconfig"


def read_version(app):
    path = version_path(app)
    values = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        for key, pattern in SETTING_PATTERNS.items():
            match = pattern.match(line)
            if match:
                if key in values:
                    raise ValueError(f"{path}: duplicate {key}")
                values[key] = match.group(1)
    if set(values) != set(SETTING_PATTERNS):
        raise ValueError(f"{path}: MARKETING_VERSION and CURRENT_PROJECT_VERSION are required")
    if not VERSION_PATTERN.fullmatch(values["marketing_version"]):
        raise ValueError(f"{path}: MARKETING_VERSION must be a three-part semantic version")
    if not values["build"].isdigit() or int(values["build"]) < 1:
        raise ValueError(f"{path}: CURRENT_PROJECT_VERSION must be a positive integer")
    values["build"] = int(values["build"])
    return values


def write_version(app, values, dry_run=False):
    path = version_path(app)
    content = (
        f"MARKETING_VERSION = {values['marketing_version']}\n"
        f"CURRENT_PROJECT_VERSION = {values['build']}\n"
    )
    if dry_run:
        return
    temporary_path = None
    try:
        with tempfile.NamedTemporaryFile(
            "w", encoding="utf-8", dir=path.parent, prefix=".Version.", delete=False
        ) as handle:
            handle.write(content)
            temporary_path = Path(handle.name)
        os.replace(temporary_path, path)
    finally:
        if temporary_path and temporary_path.exists():
            temporary_path.unlink()


def check_app(app):
    values = read_version(app)
    project_path = ROOT / app["path"] / "project.yml"
    project_text = project_path.read_text(encoding="utf-8")
    relative_config = "Config/Version.xcconfig"
    if project_text.count(relative_config) != 2:
        raise ValueError(f"{project_path}: Debug and Release must both use {relative_config}")
    for setting in ("MARKETING_VERSION", "CURRENT_PROJECT_VERSION"):
        if re.search(rf"^\s*{setting}\s*:", project_text, re.MULTILINE):
            raise ValueError(f"{project_path}: {setting} must only come from {relative_config}")
    return values


def print_version(app, values, as_json=False):
    if as_json:
        print(json.dumps({
            "app": app["name"],
            "marketing_version": values["marketing_version"],
            "build": values["build"],
            "path": str(version_path(app).relative_to(ROOT)),
        }))
    else:
        print(f"{app['name']}: {values['marketing_version']} ({values['build']})")


def positive_integer(value):
    if not value.isdigit() or int(value) < 0:
        raise argparse.ArgumentTypeError("must be a non-negative integer")
    return int(value)


def main():
    parser = argparse.ArgumentParser(description="Manage independent iOS marketing and build versions")
    parser.add_argument("app", help="App name or all")
    subparsers = parser.add_subparsers(dest="command", required=True)

    show = subparsers.add_parser("show")
    show.add_argument("--json", action="store_true")

    bump = subparsers.add_parser("bump")
    bump.add_argument("component", choices=("major", "minor", "patch", "build"))
    bump.add_argument("--dry-run", action="store_true")

    set_build = subparsers.add_parser("set-build")
    set_build.add_argument("build", type=positive_integer)
    set_build.add_argument("--dry-run", action="store_true")

    next_build = subparsers.add_parser("next-build")
    next_build.add_argument("--remote-build", type=positive_integer, default=0)
    next_build.add_argument("--write", action="store_true")
    next_build.add_argument("--dry-run", action="store_true")

    subparsers.add_parser("check")
    args = parser.parse_args()

    try:
        apps = select_apps(args.app)
        if args.command == "check":
            for app in apps:
                print_version(app, check_app(app))
            return 0
        if len(apps) != 1:
            raise ValueError("This command requires one app")
        app = apps[0]
        values = read_version(app)

        if args.command == "show":
            print_version(app, values, args.json)
            return 0
        if args.command == "bump":
            if args.component != "build":
                major, minor, patch = (int(part) for part in values["marketing_version"].split("."))
                if args.component == "major":
                    major, minor, patch = major + 1, 0, 0
                elif args.component == "minor":
                    minor, patch = minor + 1, 0
                else:
                    patch += 1
                values["marketing_version"] = f"{major}.{minor}.{patch}"
            values["build"] += 1
        elif args.command == "set-build":
            if args.build < 1:
                raise ValueError("Build number must be at least 1")
            if args.build < values["build"]:
                raise ValueError("Build number cannot move backwards")
            values["build"] = args.build
        elif args.command == "next-build":
            values["build"] = max(values["build"], args.remote_build) + 1
            if args.write and not args.dry_run:
                write_version(app, values)
            print(str(values["build"]))
            return 0

        print_version(app, values)
        write_version(app, values, args.dry_run)
        return 0
    except (OSError, ValueError, json.JSONDecodeError) as error:
        print(f"error: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
