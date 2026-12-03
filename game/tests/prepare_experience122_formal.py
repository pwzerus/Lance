"""Refreeze the unchanged EXPERIENCE122 1000-trial design for a new source.

Offline only: reads HEAD without invoking Git, hashes files, writes a NEW plan.
No engine, process launch, outcome selection or modification of old evidence.
Example: --label e1 --revision FULL_HEAD --output docs/development/logs/experience122-formal-plan-e1.json
"""
from __future__ import annotations

import argparse
from copy import deepcopy
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import re
import sys

REPO = Path(__file__).resolve().parents[2]
BASE_RELATIVE = "docs/development/logs/experience122-formal-plan.json"
BASE_SHA256 = "885dfe5f4fb55974943c8ac217dfba43ac1188cc0020cfd91e39ee85ca4c35a9"
E_FILES = {
    "game/scripts/core/rider_rig115.gd", "game/scripts/core/mounted_body115.gd",
    "game/scripts/visual/head_fit.gd", "game/scripts/visual/rider_view.gd",
    "game/scripts/visual/fallen_rider.gd",
}
TOOLS = (
    "game/tests/prepare_experience122_formal.py",
    "game/tests/run_experience122_formal.ps1",
    "game/tests/summarize_experience122_throttle.py",
    "game/tests/summarize_experience122_counterplay.py",
)


def require(condition, message):
    if not condition:
        raise ValueError(message)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":"), allow_nan=False)


def frozen_base():
    data = (REPO / BASE_RELATIVE).read_bytes()
    require(digest(data) == BASE_SHA256, "Preserved a0 plan changed; do not silently redefine the protocol")
    return json.loads(data.decode("utf-8-sig"))


def task_for_label(task, label):
    result = deepcopy(task)
    require(re.fullmatch(r"[a-z][a-z0-9]*", label) is not None, "Unsafe batch label")
    old = result["name"]
    require(re.fullmatch(r"phys115-experience122-formal-(throttle|counter)-a0-\d{2}", old), "Unknown original batch name")
    result["name"] = old.replace("-a0-", "-" + label + "-")
    needle = "-Name '" + old + "'"
    require(result["command"].count(needle) == 1, "Original display command is not unambiguous")
    result["command"] = result["command"].replace(needle, "-Name '" + result["name"] + "'")
    return result


def protocol_payload(plan):
    """Ignore source metadata and run labels, never controls or expected rows."""
    return [{k: v for k, v in t.items() if k not in ("name", "command")} for t in plan["tasks"]]


def validate_plan(plan):
    """Used by both auditors; all 64 tasks must retain the original protocol."""
    base = frozen_base()
    require(isinstance(plan, dict), "Plan must be an object")
    mutable = {"status", "source_revision", "evidence_basis", "source_fingerprints",
               "driver_sha256", "project_settings_sha256", "tasks", "refreeze"}
    require(set(plan) <= set(base) | {"refreeze"} and set(base) <= set(plan), "Unexpected/missing plan fields")
    for key in set(base) - mutable:
        require(canonical(plan[key]) == canonical(base[key]), "Frozen protocol field changed: " + key)
    require(re.fullmatch(r"[0-9a-fA-F]{40}", str(plan["source_revision"])), "Full frozen HEAD required")
    require(len(plan["tasks"]) == 64, "Exactly 64 tasks required")
    match = re.fullmatch(r"phys115-experience122-formal-throttle-([a-z][a-z0-9]*)-01", plan["tasks"][0]["name"])
    require(match is not None, "Invalid explicit batch label")
    label = match.group(1)
    for old, task in zip(base["tasks"], plan["tasks"]):
        require(canonical(task) == canonical(task_for_label(old, label)),
                "Task controls, seed/phase/equipment, expected rows or identity counts changed: " + old["id"])
    source = plan["source_fingerprints"]
    require([e["path"] for e in source] == [e["path"] for e in base["source_fingerprints"]], "Source fingerprint coverage changed")
    require(all(set(e) == {"path", "sha256"} for e in source), "Malformed source fingerprints")
    require(set(plan["driver_sha256"]) == set(base["driver_sha256"]), "Driver fingerprint coverage changed")
    for value in [e["sha256"] for e in source] + list(plan["driver_sha256"].values()) + [plan["project_settings_sha256"]]:
        require(re.fullmatch(r"[0-9a-fA-F]{64}", str(value)), "Invalid source/project/driver SHA256")
    if label != "a0":
        refreeze = plan.get("refreeze", {})
        require(refreeze.get("base_plan_sha256") == BASE_SHA256 and refreeze.get("batch_label") == label,
                "New batch must identify its preserved source plan and label")
        require(refreeze.get("protocol_unchanged") is True
                and refreeze.get("protocol_payload_sha256") == digest(canonical(protocol_payload(base)).encode()),
                "Missing exact unchanged-protocol proof")
        tool_hashes = refreeze.get("tool_sha256", {})
        require(set(tool_hashes) == set(TOOLS) and all(re.fullmatch(r"[0-9a-fA-F]{64}", str(h)) for h in tool_hashes.values()),
                "Missing frozen preparation/runner/auditor hashes")
    return {task["name"]: task for task in plan["tasks"]}


def verify_audit_tools(plan):
    """Old plans had no tool snapshot. New plans lock the actual audit code."""
    for relative, expected in plan.get("refreeze", {}).get("tool_sha256", {}).items():
        require(digest((REPO / relative).read_bytes()).lower() == expected.lower(), "Frozen QA tool changed: " + relative)


def read_head():
    git_dir = REPO / ".git"
    require(git_dir.is_dir(), "Expected this repository's .git directory; worktree indirection needs explicit review")
    head = (git_dir / "HEAD").read_text(encoding="ascii").strip()
    require(head == "ref: refs/heads/codex/v0.5", "Expected codex/v0.5 before refreeze")
    ref = head.removeprefix("ref: ")
    path = git_dir / ref
    if path.is_file():
        revision = path.read_text(encoding="ascii").strip()
    else:
        records = [line.split() for line in (git_dir / "packed-refs").read_text(encoding="ascii").splitlines()
                   if line and not line.startswith(("#", "^"))]
        found = [parts[0] for parts in records if len(parts) == 2 and parts[1] == ref]
        require(len(found) == 1, "Cannot resolve the frozen branch HEAD")
        revision = found[0]
    require(re.fullmatch(r"[0-9a-f]{40}", revision), "Invalid repository HEAD")
    return revision


def prepare(label, revision):
    base = frozen_base()
    require(label != "a0" and re.fullmatch(r"[a-z][a-z0-9]*", label), "Use a new safe batch label")
    require(revision == read_head(), "Requested final revision differs from actual HEAD")
    plan = deepcopy(base)
    plan["source_revision"] = revision
    plan["status"] = "DECLARATIVE_ONLY_NOT_EXECUTED"
    plan["evidence_basis"] = (
        "Fresh paired replication after the reviewed E anatomical-registration repair. "
        "Original a0 evidence remains a separate baseline. All 64 tasks, 1000 planned rows, "
        "controls, seeds, phases, equipment and identity counts are unchanged; no historical runs reused. "
        "HEAD is read directly and observed source/driver bytes are separately fingerprinted; this is not a clean-worktree assertion.")
    changes = []
    for entry in plan["source_fingerprints"]:
        old = entry["sha256"].lower()
        entry["sha256"] = digest((REPO / entry["path"]).read_bytes()).upper()
        if entry["sha256"].lower() != old:
            changes.append({"path": entry["path"], "before": old, "after": entry["sha256"].lower()})
    require({e["path"] for e in changes} == E_FILES, "Expected only the five reviewed E production changes relative to a0")
    driver_changes = []
    for path, old in list(plan["driver_sha256"].items()):
        current = digest((REPO / path).read_bytes()).upper()
        plan["driver_sha256"][path] = current
        if current.lower() != old.lower():
            driver_changes.append({"path": path, "before": old.lower(), "after": current.lower()})
    require(not driver_changes, "Rule drivers/protected launchers changed; review before replicating the same protocol")
    project_hash = digest((REPO / "game/project.godot").read_bytes()).upper()
    require(project_hash == base["project_settings_sha256"].upper(), "Project settings changed beyond the five-file E repair")
    plan["project_settings_sha256"] = project_hash
    plan["tasks"] = [task_for_label(t, label) for t in base["tasks"]]
    for task in plan["tasks"]:
        require(not (REPO / "docs/development/logs" / task["name"]).exists(), "Preserve existing run: " + task["name"])
    plan["refreeze"] = {
        "created_utc": datetime.now(timezone.utc).isoformat(), "batch_label": label,
        "base_plan_path": BASE_RELATIVE, "base_plan_sha256": BASE_SHA256,
        "protocol_unchanged": True,
        "protocol_payload_sha256": digest(canonical(protocol_payload(base)).encode()),
        "source_changes": changes, "driver_changes": driver_changes,
        "tool_sha256": {path: digest((REPO / path).read_bytes()).upper() for path in TOOLS},
        "comparison_limit": "Same registered scripted-input protocol, not a claim that adaptive guard models all players or that fewer losses prove fairness.",
    }
    validate_plan(plan)
    verify_audit_tools(plan)
    require(read_head() == revision, "HEAD changed while preparing the plan")
    return plan


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--label", required=True)
    parser.add_argument("--revision", required=True)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args(argv)
    try:
        output = args.output.resolve()
        require(output.parent == (REPO / "docs/development/logs").resolve()
                and re.fullmatch(r"experience122-formal-[a-z0-9][a-z0-9-]*\.json", output.name), "Output must be a new formal-plan JSON in repository logs")
        require(not output.exists(), "Preserve existing plan; output already exists")
        plan = prepare(args.label, args.revision)
        encoded = (json.dumps(plan, ensure_ascii=False, indent=2, allow_nan=False) + "\n").encode()
        with output.open("xb") as stream:
            stream.write(encoded)
        print(json.dumps({"status": "prepared_not_executed", "plan": str(output), "sha256": digest(encoded),
                          "head": args.revision, "tasks": 64, "expected_rows": 1000,
                          "changed_production_files": len(plan["refreeze"]["source_changes"])}))
        return 0
    except (ValueError, KeyError, TypeError, OSError) as exc:
        print(json.dumps({"status": "blocked", "reason": str(exc)}))
        return 1


if __name__ == "__main__":
    sys.exit(main())
