"""Freeze the ten motion clips and four 30-minute QA tiers; never launch tools.

Usage: python -B -S game/tests/prepare_experience122_media.py --source-root E:/GALUMU
       --revision FULL_SHA --label e1 --output NEW_PLAN.json
Existing plans and runs are never replaced. A plan is a protocol, not a result.
"""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import re

SCHEMA = "experience122_media_plan_v1"
MOTION_DRIVERS = ("test_experience122_video.gd", "test_feel120_play.gd", "test_games115.gd", "test_games114.gd")
LONG_DRIVERS = ("test_play087.gd", "test_live084.gd")
HARNESSES = ("Start-MemoryBound.ps1", "game/tests/run_phys115.ps1", "game/tests/run_experience122_video.ps1", "game/tests/prepare_experience122_video.py")
MOTION_CASES = (
    (0, 0, "opening", "held", "starter", True),
    (1, 0, "opening", "held", "starter", True),
    (2, 2, "body", "cruise", "balanced", True),
    (3, 2, "body", "cruise", "balanced", True),
    (4, 2, "opening", "late", "fast", True),
    (5, 2, "opening", "late", "fast", True),
    (6, 3, "body", "release", "heavy", True),
    (7, 3, "body", "release", "heavy", False),
    (8, 3, "head", "held", "heavy", False),
    (9, 3, "head", "held", "heavy", True),
)


def need(value, message):
    if not value:
        raise ValueError(message)


def sha(path):
    h = hashlib.sha256()
    with Path(path).open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            h.update(block)
    return h.hexdigest()


def pairs(items):
    value = {}
    for key, item in items:
        need(key not in value, "Duplicate JSON key: " + key)
        value[key] = item
    return value


def invalid_constant(value):
    raise ValueError("Nonfinite JSON number: " + value)


def read(path):
    path = Path(path)
    need(path.is_file() and path.stat().st_size < 16 * 1024**2, "Missing/oversized plan")
    value = json.loads(path.read_text(encoding="utf-8-sig"), object_pairs_hook=pairs, parse_constant=invalid_constant)
    need(isinstance(value, dict), "Plan must be an object")
    return value


def digest(value):
    need(isinstance(value, str) and re.fullmatch(r"[a-f0-9]{64}", value), "Plan SHA must be lowercase SHA256")
    return value


def exact_json(a, b):
    # Python equality conflates True with 1. A frozen protocol does not.
    return json.dumps(a, sort_keys=True, allow_nan=False) == json.dumps(b, sort_keys=True, allow_nan=False)


def inventory(root):
    return {path.relative_to(root).as_posix(): sha(path)
            for folder in (root / "game/scripts", root / "game/data")
            for path in sorted(folder.rglob("*")) if path.is_file() and path.suffix in (".gd", ".json")}


def source_map(plan):
    result = {}
    for row in plan.get("source_fingerprints", []):
        path = row["path"]
        need(isinstance(path, str) and path.startswith(("game/scripts/", "game/data/"))
             and "\\" not in path and ".." not in Path(path).parts and path not in result,
             "Invalid/duplicate plan source path")
        need(Path(path).suffix in (".gd", ".json"), "Unexpected plan source extension")
        result[path] = digest(row["sha256"])
    need(len(result) == 64, "This frozen protocol requires exactly the reviewed 64 production inputs")
    return result


def tasks(label):
    motion = []
    for index, tier, target, pace, kit, brace in MOTION_CASES:
        extra = f"--first={index} --count=1 --tier={tier} --strategy={target} --pace={pace} --kit={kit}"
        if brace:
            extra += " --brace"
        motion.append(dict(name=f"phys115-experience122-video-{label}-{index:02d}", index=index,
                           tier=tier, target=target, pace=pace, kit=kit, brace=brace,
                           mode="arena" if index % 2 == 0 else "war", extra=extra,
                           script="test_experience122_video.gd", timeout_seconds=180,
                           budget="gpu", state_at_declaration="not_started"))
    longqa = []
    for tier in range(4):
        kit = "starter" if tier < 2 else "heavy"
        longqa.append(dict(name=f"phys115-experience122-longqa-{label}-tier{tier}", tier=tier, kit=kit,
                           extra=f"--seconds=1800 --long-qa122 --kit={kit} --free-tier={tier} --capture-render",
                           script="test_play087.gd", timeout_seconds=1950, requested_seconds=1800,
                           budget="gpu", long_qa122=True, state_at_declaration="not_started"))
    return motion, longqa


def validate(plan, root, *, current=True):
    need(plan.get("schema") == SCHEMA, "Unexpected media plan schema")
    label = plan.get("label")
    need(isinstance(label, str) and re.fullmatch(r"[a-z][a-z0-9]*", label), "Unsafe plan label")
    need(isinstance(plan.get("source_revision"), str) and re.fullmatch(r"[a-f0-9]{40}", plan["source_revision"]), "Invalid source revision")
    need(exact_json(plan.get("motion_tasks"), tasks(label)[0]) and exact_json(plan.get("longqa_tasks"), tasks(label)[1]), "Predeclared motion or tier protocol changed")
    need(exact_json(plan.get("capture_contract"), {"seconds": 35, "frames": 840, "sample_hz": 24, "width": 1280, "height": 720, "audio_track": False}), "Capture protocol changed")
    recorded = source_map(plan)
    for key, names in (("motion_drivers", MOTION_DRIVERS), ("longqa_drivers", LONG_DRIVERS)):
        values = plan.get(key)
        need(isinstance(values, dict) and set(values) == set(names), "Unexpected driver inventory")
        for name, value in values.items():
            digest(value)
            if current:
                need(sha(root / "game/tests" / name) == value, "Frozen driver changed: " + name)
    harness = plan.get("harnesses")
    need(isinstance(harness, dict) and set(harness) == set(HARNESSES), "Unexpected harness inventory")
    for name, value in harness.items():
        digest(value)
        if current:
            need(sha(root / name) == value, "Frozen harness changed: " + name)
    digest(plan.get("project_settings_sha256"))
    if current:
        need(recorded == inventory(root), "Frozen production source/inventory changed")
        need(plan["project_settings_sha256"] == sha(root / "game/project.godot"), "Frozen project settings changed")
    return plan


def load_plan(path, root, *, current=True):
    path, root = Path(path).resolve(), Path(root).resolve()
    logs = root / "docs/development/logs"
    need(path.parent == logs and re.fullmatch(r"experience122-media-plan-[a-z][a-z0-9]*\.json", path.name), "Plan must be an explicit named media plan in workspace logs")
    return validate(read(path), root, current=current)


def read_head(root):
    """Read this checkout's branch without Git execution or metadata changes."""
    git_entry = Path(root) / ".git"
    if git_entry.is_dir():
        git_dir = git_entry
    else:
        pointer = git_entry.read_text(encoding="utf-8").strip()
        need(pointer.startswith("gitdir: ") and "\n" not in pointer and "\r" not in pointer,
             "Invalid .git directory pointer")
        value = pointer.removeprefix("gitdir: ").strip()
        need(value and "\x00" not in value, "Empty/invalid .git directory pointer")
        git_dir = (git_entry.parent / value).resolve()
    need(git_dir.is_dir(), "Missing Git metadata directory")

    # A linked worktree owns HEAD, but ordinary branch refs belong to commondir.
    common_dir = git_dir
    common_file = git_dir / "commondir"
    if common_file.exists():
        value = common_file.read_text(encoding="utf-8").strip()
        need(value and "\n" not in value and "\r" not in value and "\x00" not in value,
             "Empty/invalid Git common directory pointer")
        common_dir = (git_dir / value).resolve()
        need(common_dir.is_dir(), "Missing Git common metadata directory")

    head = (git_dir / "HEAD").read_text(encoding="ascii").strip()
    need(head == "ref: refs/heads/codex/v0.5", "Unexpected development branch")
    ref = head.removeprefix("ref: ")
    loose_ref = common_dir / ref
    if loose_ref.exists():
        need(loose_ref.is_file(), "Branch ref is not a file")
        revision = loose_ref.read_text(encoding="ascii").strip()
    else:
        records = [line.split() for line in (common_dir / "packed-refs").read_text(encoding="ascii").splitlines()
                   if line and not line.startswith(("#", "^"))]
        found = [parts[0] for parts in records if len(parts) == 2 and parts[1] == ref]
        need(len(found) == 1, "Cannot uniquely resolve the frozen branch HEAD")
        revision = found[0]
    need(re.fullmatch(r"[0-9a-f]{40}", revision), "Invalid repository HEAD")
    return revision


def create(root, revision, label):
    need(re.fullmatch(r"[a-f0-9]{40}", revision), "Full lower-case source revision required")
    need(re.fullmatch(r"[a-z][a-z0-9]*", label), "Unsafe batch label")
    need(read_head(root) == revision, "Requested revision is not current HEAD")
    motion, longqa = tasks(label)
    for task in motion + longqa:
        need(not (root / "docs/development/logs" / task["name"]).exists(), "Do not predeclare an already started run: " + task["name"])
    plan = dict(schema=SCHEMA, label=label, source_revision=revision,
                declared_utc=datetime.now(timezone.utc).isoformat(),
                source_fingerprints=[dict(path=path, sha256=value) for path, value in sorted(inventory(root).items())],
                project_settings_sha256=sha(root / "game/project.godot"),
                motion_drivers={name: sha(root / "game/tests" / name) for name in MOTION_DRIVERS},
                longqa_drivers={name: sha(root / "game/tests" / name) for name in LONG_DRIVERS},
                harnesses={name: sha(root / name) for name in HARNESSES},
                capture_contract=dict(seconds=35, frames=840, sample_hz=24, width=1280, height=720, audio_track=False),
                motion_tasks=motion, longqa_tasks=longqa,
                scope="Predeclared technical evidence only. No old-source exceptions; no engine/media launch. Each long run is one process for 1800 seconds. Natural missing coverage remains missing; no human perception, listening, fun or release claim.")
    return validate(plan, root)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-root", type=Path, required=True)
    parser.add_argument("--revision", required=True)
    parser.add_argument("--label", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    root, output = args.source_root.resolve(), args.output.resolve()
    try:
        need(output.parent == root / "docs/development/logs" and output.name == f"experience122-media-plan-{args.label}.json", "Unexpected new plan output path")
        need(not output.exists(), "Preserve existing plan")
        plan = create(root, args.revision, args.label)
        with output.open("x", encoding="utf-8", newline="\n") as stream:
            json.dump(plan, stream, ensure_ascii=False, indent=2, allow_nan=False)
            stream.write("\n")
        print(str(output) + " SHA256=" + sha(output))
    except (ValueError, OSError, KeyError, TypeError) as error:
        parser.error(str(error))


if __name__ == "__main__":
    main()
