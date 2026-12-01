#!/usr/bin/env python3
"""Regenerate .claude/agents from .agents/agents so Claude Code sees the same roles.

The role files in .agents/agents are the source. Read-only roles keep their
restriction through `disallowedTools`; every role otherwise inherits the session's
tools, including whichever MCP servers are connected.
"""

from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / ".agents" / "agents"
TARGET = ROOT / ".claude" / "agents"
WRITE_TOOLS = {"Edit", "Write"}


def parse(text: str) -> tuple[dict[str, object], str]:
    _, front, body = text.split("---\n", 2)
    fields: dict[str, object] = {}
    key = None
    for line in front.splitlines():
        if line.startswith("  - ") and key:
            fields.setdefault(key, [])
            fields[key].append(line[4:].strip())  # type: ignore[union-attr]
        elif ":" in line:
            key, value = line.split(":", 1)
            key = key.strip()
            value = value.strip()
            if value and value != "[]":
                fields[key] = value
    return fields, body.lstrip("\n")


def main() -> None:
    TARGET.mkdir(parents=True, exist_ok=True)
    wanted = set()
    for source in sorted(SOURCE.glob("*.md")):
        fields, body = parse(source.read_text())
        description = f"{fields['description']}. {fields.get('whenToUse', '')}".strip()
        lines = ["---", f"name: {fields['name']}", f"description: {description}"]
        if not WRITE_TOOLS & set(fields.get("tools", [])):  # type: ignore[arg-type]
            lines.append("disallowedTools: Edit, Write, NotebookEdit")
        lines += ["---", "", f"<!-- Generated from .agents/agents/{source.name}; edit that file. -->", ""]
        (TARGET / source.name).write_text("\n".join(lines) + body)
        wanted.add(source.name)
    for stale in TARGET.glob("*.md"):
        if stale.name not in wanted:
            stale.unlink()


if __name__ == "__main__":
    main()
