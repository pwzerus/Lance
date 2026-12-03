"""Offline EXPERIENCE-122 motion index. No engine, media encoder, deletion or Git.

Usage: python -B summarize_experience122_motion.py --plan FROZEN_MEDIA_PLAN
       --output NEW_JSON RUN_DIRECTORY [RUN_DIRECTORY ...]

Historical a0 only: --legacy-a0 --reference-target ORIGINAL_FROZEN_TARGET.
Historical clips cannot enter a new planned audit. No engine is launched.

Up to ten explicit runs with distinct lossless video hashes. Exit 0: ten clips'
media integrity verified, 1: fewer/unfinished clips, 2: invalid evidence/arguments.
Coverage and complete action/settling readiness are reported separately. Neither
exit 0 nor media integrity establishes normal-playback human review or quality.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import re
import sys
from pathlib import Path

from prepare_experience122_video import timing_summary, verify_pts
from prepare_experience122_media import load_plan, read as strict_json

ROOT = Path("E:/GALUMU")
LOGS = ROOT / "docs/development/logs"
FINAL_REVISION = "14077f95ca9fe657e2f515064d528c9dba0f06ee"
LEGACY_REFERENCE_SHA = "6b59c0b2f7c708b1a8b15593821716867c4a823fa9235c68974f4148c0b990a9"
EARLY_REVISION = "b3241ba3f9eee0e013c8c82b65fdc26b66ba6025"
EARLY_MAIN = {
    "phys115-experience122-video100": "81afcae02e0b5cd52958b70eeB7f428cb16d5f240f04d67e54e310034d9a88e3".lower(),
    "phys115-experience122-video101": "dd1ee61aefe4d809142e43ca3e66baa7e163a97baf95ea6c7ce1804106634a24",
}
FINAL_MAIN = "dd1ee61aefe4d809142e43ca3e66baa7e163a97baf95ea6c7ce1804106634a24"
DRIVERS = {
    "test_experience122_video.gd": "c4495b38706e7a851cca7f4eacd37d7ade4b4d952694c5d2e19525bd546b92e5",
    "test_feel120_play.gd": "eee65c871874aa9dffb0a1f6676159085ed0bd3167554005433e16ba3c4df558",
    "test_games115.gd": "abae7219a82ec156668b34d3e75fadb599c9a7a4cF0de02cf239df30041555b0".lower(),
    "test_games114.gd": "f5ef161af61b3f1bf37d7138aab184585b1dc4d74440ab254461526f50ca4ab6",
}
COMMON = {"caparison": "caparison_none", "crest": "crest_bend"}
KITS = {
    "starter": dict(COMMON, armor="de_armor_0", helmet="fr_helmet_1", horse="horse_cob", lance="lance_long", shield="shield_basic"),
    "heavy": dict(COMMON, armor="de_armor_5", helmet="de_helmet_5", horse="horse_steady", lance="de_lance_stout_5", shield="de_shield_5"),
    "fast": dict(COMMON, armor="fr_armor_0", helmet="fr_helmet_0", horse="horse_courser", lance="fr_lance_light_0", shield="fr_shield_0"),
    "balanced": dict(COMMON, armor="eng_armor_2", helmet="eng_helmet_2", horse="horse_bay", lance="eng_lance_long_2", shield="eng_shield_2"),
}
COATS = dict(starter="flaxen", heavy="grey", fast="black", balanced="bay")
CATEGORIES = ("shield_center", "shield_edge", "chest_abdomen", "head", "unseating")
LABELS = dict(shield_center="盾心", shield_edge="盾缘", shield_face="普通盾面", chest_abdomen="胸腹", head="头部", unseating="离鞍落马")
GUARDS = ("memory", "encode-memory", "video_showinfo-memory", "decode_first-memory", "decode_sample-memory", "preview_showinfo-memory")


def require(ok: bool, message: str) -> None:
    if not ok:
        raise ValueError(message)


def read_json(path: Path):
    return strict_json(path)


def sha(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def normal_path(value: str) -> str:
    return value.replace("\\", "/")


def checked_hash(value) -> str:
    require(isinstance(value, str) and re.fullmatch(r"[0-9a-fA-F]{64}", value) is not None, "Invalid SHA256")
    return value.lower()


def fingerprint_map(target: dict) -> dict:
    result = {}
    for item in target["source_fingerprints"]:
        path = normal_path(item["path"])
        require(path.startswith("game/") and ".." not in Path(path).parts and path not in result, "Invalid/duplicate source path")
        result[path] = checked_hash(item["sha256"])
    require(len(result) == 64, "Frozen source target must contain its 64 recorded fingerprints")
    return result


def run_path(value: str) -> Path:
    path = Path(value)
    require(path.is_absolute(), "Run directories must be absolute")
    resolved = path.resolve()
    require(resolved.parent == LOGS.resolve() and re.fullmatch(r"phys115-experience122-video[0-9a-z-]+", resolved.name), "Unexpected run directory")
    require(not path.is_symlink(), "Run must not be a symlink")
    return resolved


def guard(path: Path, isolated: bool = False) -> dict:
    text = path.read_text(encoding="utf-8-sig")
    starts = re.findall(r"^START (.+)$", text, re.M)
    exits = re.findall(r"^EXIT code=(-?\d+) seconds=([\d.]+)$", text, re.M)
    require(len(starts) == len(exits) == 1 and exits[0][0] == "0", f"No unique normal guarded exit: {path.name}")
    values = dict(re.findall(r"(\w+)=([^ ]+)", starts[0]))
    require(values.get("jobMiB") == "1024" and int(values.get("reserveMiB", "0")) >= 500, f"Memory protection changed: {path.name}")
    require(values.get("longQa122") == "False" and int(values.get("timeoutSeconds", "0")) <= 180, f"Unexpected capture/media guard mode: {path.name}")
    require(0 < float(exits[0][1]) <= int(values["timeoutSeconds"]), f"Guard duration mismatch: {path.name}")
    require(not re.search(r"^(?:KILL|STOP|TIMEOUT|REJECT|ERROR)\b", text, re.M), f"Guard failure marker: {path.name}")
    if isolated:
        require("(not switched to input desktop)" in text and text.count("QA_DESKTOP_CLOSED=True") == 1, "Capture isolation not closed")
    return {"log": str(path), "sha256": sha(path), "pid": int(values["pid"]), "seconds": float(exits[0][1]), "job_mib": 1024, "reserve_mib": int(values["reserveMiB"])}


def extra_options(text: str) -> dict:
    options = {}
    for token in text.split():
        if token == "--brace": key, value = "brace", True
        else:
            match = re.fullmatch(r"--(first|count|tier|strategy|pace|kit)=([a-z0-9]+)", token)
            require(match is not None, f"Unexpected capture option: {token}")
            key, value = match.groups()
        require(key not in options, "Duplicate capture option")
        options[key] = value
    require(set(options) - {"brace"} == {"first", "count", "tier", "strategy", "pace", "kit"}, "Missing capture option")
    require(options["count"] == "1" and options["kit"] in KITS and options["pace"] in ("held", "cruise", "late", "release"), "Invalid capture preset")
    require(options["strategy"] in ("head", "body", "opening") and options["tier"] in ("0", "1", "2", "3"), "Invalid input policy")
    require(0 <= int(options["first"]) <= 99, "Invalid game index")
    return options


def check_target(run: Path, target: dict, reference: dict, plan: dict | None = None) -> dict:
    require(target["target"] == "source" and target["budget"] == "gpu" and target["long_qa122"] is False and target["timeout_seconds"] == 180, "Unexpected target mode/budget")
    require(target.get("external_inputs") == [] and target.get("pck_sha256") is None, "Unexpected external solver or package")
    actual, expected = fingerprint_map(target), fingerprint_map(reference)
    require(actual.keys() == expected.keys(), "Source fingerprint sets differ")
    require(checked_hash(target["project_settings_sha256"]) == checked_hash(reference["project_settings_sha256"]), "Project settings changed")
    differences = [{"path": key, "recorded_sha256": actual[key], "final_sha256": expected[key]} for key in actual if actual[key] != expected[key]]
    if plan is not None:
        tasks = {task["name"]: task for task in plan["motion_tasks"]}
        require(run.name in tasks, "Run is not one of the ten predeclared clips")
        require(target["extra"] == tasks[run.name]["extra"], "Predeclared capture inputs changed")
        require(target["source_revision"] == plan["source_revision"] and not differences, "Capture differs from explicitly frozen plan")
    elif run.name in EARLY_MAIN:
        require(target["source_revision"] == EARLY_REVISION, "Early named capture revision changed")
        require(actual["game/scripts/main.gd"] == EARLY_MAIN[run.name], "Early named capture main hash changed")
        require(all(item["path"] == "game/scripts/main.gd" for item in differences), "Early capture has non-display source changes")
    else:
        require(target["source_revision"] == FINAL_REVISION and not differences, "Capture differs from final frozen source")
    chain = target["external_driver_chain"]
    require(len(chain) == 4, "Unexpected driver inheritance depth")
    drivers = plan["motion_drivers"] if plan is not None else DRIVERS
    for row, name in zip(chain, DRIVERS):
        require(Path(row["path"]).resolve() == (ROOT / "game/tests" / name).resolve() and checked_hash(row["sha256"]) == drivers[name], "Unrecognized capture driver")
    return {"recorded_revision": target["source_revision"], "final_revision": plan["source_revision"] if plan is not None else FINAL_REVISION,
            "historical_display_exception": plan is None and run.name in EARLY_MAIN, "differences_from_final": differences,
            "source_fingerprints": actual, "project_settings_sha256": target["project_settings_sha256"], "driver_chain": chain}


def check_frames(results: Path, video: dict, events: list) -> tuple[list, str]:
    path = results / "frames.jsonl"
    require(path.stat().st_size <= 8 * 1024**2, "Frame journal exceeds bounded size")
    frames = [json.loads(line) for line in path.read_text(encoding="utf-8-sig").splitlines()]
    require(2 <= len(frames) <= 840 and len(frames) == video["frames"], "Invalid frame count")
    first = frames[0]["wall_usec"]
    previous_wall, previous_model, previous_event = -1, -1, -1
    for index, frame in enumerate(frames):
        require(frame["index"] == index and frame["file"] == f"frames/frame_{index:04d}.bmp", "Frame filename/index mismatch")
        require(type(frame["wall_usec"]) is int and frame["wall_usec"] > previous_wall and frame["elapsed_usec"] == frame["wall_usec"] - first, "Non-monotonic/inaccurate frame timestamps")
        require(0 <= frame["elapsed_usec"] < 35_000_000, "Capture exceeds 35 seconds")
        require(frame["width"] == 1280 and frame["height"] == 720 and frame["bytes"] == 1280 * 720 * 4 + 122, "Capture dimensions/size changed")
        require(math.isfinite(frame["model_time"]) and frame["model_time"] >= previous_model and 0 <= frame["time_scale"] <= 1, "Invalid game clock")
        require(type(frame["event_count"]) is int and previous_event <= frame["event_count"] <= len(events) and frame["event_last_index"] == frame["event_count"] - 1, "Invalid event sequence")
        require(len(frame["fighters"]) == 2 and frame["paused"] is False, "Capture paused or fighters missing")
        require(frame["capture_usec"] >= frame["readback_usec"] >= 0 and frame["frame_write_usec"] >= 0, "Invalid measured overhead")
        previous_wall, previous_model, previous_event = frame["wall_usec"], frame["model_time"], frame["event_count"]
    require(frames[0]["event_count"] == 0, "Capture began after an unrecorded event")
    require(video["first_display_usec"] == first and video["last_display_usec"] == frames[-1]["wall_usec"], "Report capture interval disagrees")
    require(video["recorded_event_count"] == frames[-1]["event_count"] and video["frame_bytes"] == sum(row["bytes"] for row in frames), "Report capture totals disagree")
    require(video["capture_total_usec"] == sum(row["capture_usec"] for row in frames), "Report overhead total disagrees")
    return frames, sha(path)


def media_checks(run: Path, frames: list, journal_sha: str) -> dict:
    results = run / "results"
    selected = [{"source_index": row["index"], "expected_pts_usec": row["elapsed_usec"]} for row in frames]
    fresh_pts = {}
    for prefix, log in (("frames_encode", "video_showinfo.log"), ("preview_timing", "preview_showinfo.log")):
        verified = read_json(results / f"{prefix}.verify.json")
        require(verified["passed"] is True and verified["failures"] == [] and checked_hash(verified["frame_index_sha256"]) == journal_sha, "Video verification receipt failed")
        require(verified["pts_check"]["passed"] is True and verified["pts_check"]["decoded_frames"] == len(frames), "PTS receipt incomplete")
        fresh_pts[prefix] = verify_pts(results, selected, log)
        require(fresh_pts[prefix]["passed"] is True, "Current showinfo timestamps failed independent replay")
        audit = read_json(results / f"{prefix}.audit.json")
        require(audit["format_validated"] is True and checked_hash(audit["frame_index_sha256"]) == journal_sha and len(audit["selected"]) == len(frames), "Original BMP audit incomplete")
        for original, recorded in zip(frames, audit["selected"]):
            require(recorded["source_index"] == original["index"] and recorded["file"] == original["file"] and recorded["bytes"] == original["bytes"] and recorded["expected_pts_usec"] == original["elapsed_usec"], "Original BMP audit selection changed")
        if prefix == "frames_encode":
            checks = verified["png_checks"]
            require(len(checks) == 2 and checks[0]["source_index"] == 0, "Two sampled lossless pixel checks missing")
            for check in checks:
                require(check["exact_rgba_equal"] is True and check["different_pixels"] == 0 and check["width"] == 1280 and check["height"] == 720, "Sampled pixel check failed")
                require(check["decoded_png"] in ("decoded_first.png", "decoded_sample.png") and (results / check["decoded_png"]).is_file(), "Decoded evidence missing")
    cleanup = read_json(results / "frame-cleanup.json")
    require(cleanup["verified"] is True and cleanup["completed"] is True and cleanup["frame_count"] == len(frames), "Cleanup receipt incomplete")
    require(checked_hash(cleanup["journal_sha256"]) == journal_sha and cleanup["frame_bytes"] == sum(x["bytes"] for x in frames), "Cleanup totals/hash differ")
    hashes = {}
    for filename, field in (("sequence_lossless.mkv", "lossless_sha256"), ("review.mp4", "preview_sha256")):
        path = results / filename
        require(path.is_file() and not path.is_symlink(), "Encoded video missing or linked")
        hashes[filename] = sha(path)
        require(hashes[filename] == checked_hash(cleanup[field]), "Encoded video differs from validated cleanup receipt")
    plan = read_json(results / "frame-cleanup-plan.json")
    require(plan["completed"] is False and len(plan["absolute_temporary_files"]) == len(frames), "Cleanup plan missing")
    for frame, path in zip(frames, plan["absolute_temporary_files"]):
        require(Path(path).resolve() == (results / frame["file"]).resolve() and not Path(path).exists(), "Cleanup list differs or temporary BMP remains")
    require(not list((results / "frames").iterdir()), "Unlisted temporary frame remains")
    for key, value in plan["receipt"].items():
        require(cleanup.get(key) == value, "Cleanup receipt changed after its exact plan")
    for filename in ("video_showinfo.log", "preview_showinfo.log"):
        text = (results / filename).read_text(encoding="utf-8", errors="replace")
        require(not re.search(r"Stream #.*Audio:", text), "Unexpected video audio stream")
    evidence_files = ("frames_encode.audit.json", "frames_encode.verify.json", "preview_timing.audit.json", "preview_timing.verify.json",
                      "video_showinfo.log", "preview_showinfo.log", "decoded_first.png", "decoded_sample.png", "frame-cleanup-plan.json", "frame-cleanup.json")
    return {"video_sha256": hashes, "journal_sha256": journal_sha, "all_frame_pts_rechecked": fresh_pts,
            "surviving_evidence_sha256": {name: sha(results / name) for name in evidence_files},
            "pixel_scope": "Original audit checked two decoded PNGs exactly against BMPs. BMPs were then removed by verified exact-list cleanup. This index checks the audit, surviving PNG presence, video hashes and every recorded PTS; it does not rerun all-frame pixel comparison."}


def event_categories(event: dict) -> list[str]:
    categories = []
    if event.get("type") == "hit":
        zone = event.get("zone")
        if zone == "shield" and event.get("shield_region") in ("center", "rim", "face"):
            categories.append({"center": "shield_center", "rim": "shield_edge", "face": "shield_face"}[event["shield_region"]])
        elif zone in ("body", "flank"): categories.append("chest_abdomen")
        elif zone == "head": categories.append("head")
    if event.get("unseated") is True: categories.append("unseating")
    return categories


def observed_coverage(frames: list, game: dict) -> dict:
    first_frames = {}
    previous = 0
    for frame in frames:
        for index in range(previous, frame["event_count"]): first_frames[index] = frame
        previous = frame["event_count"]
    captured, later = [], []
    categories = set()
    for index, event in enumerate(game["exchange"]):
        summary = {"event_index": index, "categories": event_categories(event),
                   **{key: event[key] for key in ("type", "pass", "zone", "shield_region", "attacker", "defender", "attacker_direction", "glanced", "attaint", "damage", "impulse", "broke", "shield_broke", "ko", "ko_reason", "unseated", "dead") if key in event}}
        if index in first_frames:
            frame = first_frames[index]
            summary.update(first_visible_frame=frame["index"], first_recorded_seconds=frame["elapsed_usec"] / 1_000_000,
                           remaining_recorded_seconds=(frames[-1]["wall_usec"] - frame["wall_usec"]) / 1_000_000)
            captured.append(summary); categories.update(summary["categories"])
        else: later.append(summary)
    fall_frames = [{"frame": f["index"], "seconds": f["elapsed_usec"] / 1_000_000, "side": side,
                    "remaining_recorded_seconds": (frames[-1]["wall_usec"] - f["wall_usec"]) / 1_000_000}
                   for f in frames for side, fighter in enumerate(f["fighters"]) if fighter.get("unseated") is True]
    fall_markers = [m for m in game["video122"]["markers"] if re.search(r"_fall\d+_(air|rest)$", m.get("name", "")) and frames[0]["wall_usec"] <= m["wall_usec"] <= frames[-1]["wall_usec"]]
    if fall_frames or fall_markers: categories.add("unseating")
    return {"captured_categories": sorted(categories), "missing_categories": [c for c in CATEGORIES if c not in categories],
            "captured_events": captured, "events_after_recording": later,
            "first_unseated_frame": fall_frames[0] if fall_frames else None, "detached_actor_markers_in_recording": fall_markers,
            "scope": "A contact category means a natural event entered the recorded event prefix. It does not prove visibility, readability or adequate follow-through. KO/death alone is not counted as a fall; only an actual unseated flag or observed detached-actor marker qualifies. No category is inferred from the aiming strategy."}


def inspect_run(run: Path, reference: dict, plan: dict | None = None) -> dict:
    result = {"run": str(run), "status": "incomplete", "errors": [], "links": {"preview": str(run / "results/review.mp4"), "lossless": str(run / "results/sequence_lossless.mkv"), "report": str(run / "results/report.json")}}
    required = [run / "receipt.json", run / "target.json", run / "results/report.json", run / "results/frame-cleanup.json"]
    missing = [str(p) for p in required if not p.is_file()]
    if missing:
        result["missing_files"] = missing
        return result
    try:
        receipt, target, report = (read_json(p) for p in required[:3])
        result["source"] = check_target(run, target, reference, plan)
        options = extra_options(target["extra"])
        require(type(receipt["exit_code"]) is int and receipt["exit_code"] == 0 and receipt["guardian_exit_zero"] is True and receipt["isolated_desktop_closed"] is True and receipt["unexpected_engine_error"] is False, "Capture receipt failed")
        require(receipt["long_qa122"] is False and receipt["timeout_seconds"] == 180 and report["passed"] is True and report["failures"] == [], "Invalid report/protection status")
        require(len(receipt["reports"]) == 1 and receipt["reports"][0]["passed"] is True and Path(receipt["reports"][0]["path"]).resolve() == (run / "results/report.json").resolve(), "Receipt does not identify this passed game report")
        require(len(report["games"]) == 1, "Capture must contain one natural game")
        game = report["games"][0]; video = game["video122"]
        require(game["result"].get("reason") in ("score", "terminal", "passes") and game["result"].get("winner") in (-1, 0, 1) and 0 < game["wall_seconds"] < 150, "Natural match did not complete")
        require(video["raw_events"] == game["exchange"], "Natural event logs differ")
        kit = options["kit"]; fixture = video["fixture"]
        require(video["kit"] == fixture["declared_kit"] == kit and fixture["requested_equipment"] == fixture["actual_equipped"] == video["equipped"] == KITS[kit], "Equipment fixture mismatch")
        require(len(fixture["fighters"]) == 2 and [f["side"] for f in fixture["fighters"]] == [0, 1], "Initial fighter evidence missing")
        for fighter in fixture["fighters"]:
            require(fighter["actual_coat"] == fighter["actual_stats"].get("horse_coat") and bool(fighter["actual_stats"]), "Initial coat/stats mismatch")
        player = fixture["fighters"][0]
        require(player["actual_coat"] == fixture["expected_player_coat"] == COATS[kit] and player["actual_stats"]["caparison_style"] == "none", "Horse coat concealed or wrong")
        require(video["game_index"] == game["game"] == int(options["first"]) and video["mode"] == game["mode"] == ("arena" if game["game"] % 2 == 0 else "war"), "Game index/mode mismatch")
        require(video["tier"] == int(options["tier"]) and video["strategy"] == options["strategy"] and video["pace"] == options["pace"] and video["brace"] is options.get("brace", False), "Declared inputs differ from target")
        require(video["model_rng_seed_after_initialization"] == 12001 + game["game"] and video["ai_rng_seed_after_initialization"] == 12432 + game["game"], "Seed mismatch")
        guards = {name: guard(run / f"{name}.log", name == "memory") for name in GUARDS}
        require(guards["memory"]["pid"] == receipt["engine_pid"] and abs(guards["memory"]["seconds"] - receipt["guardian_seconds"]) < .01, "Capture process receipt mismatch")
        require(game["wall_seconds"] <= guards["memory"]["seconds"], "Natural game duration exceeds guarded process")
        frames, journal_sha = check_frames(run / "results", video, game["exchange"])
        result.update(status="verified", inputs=options, fixture=fixture, result=game["result"], guards=guards,
                      media=media_checks(run, frames, journal_sha), capture=timing_summary(frames),
                      coverage=observed_coverage(frames, game), full_result_recorded=video["result_captured"],
                      stop_reason=video["stop_reason"], game_wall_seconds=game["wall_seconds"])
        result["action_review"] = {"status": "pending_human_normal_playback",
                                   "complete_follow_through_and_settle_confirmed": None,
                                   "scope": "Each captured event lists its remaining recorded seconds. Event presence, a final result frame, or a detached-actor marker alone does not prove a complete reaction, landing and settled pose. No arbitrary duration threshold is used to declare action quality."}
        result["artifact_sha256"] = {p.name: sha(p) for p in required}
    except (OSError, ValueError, KeyError, TypeError, IndexError) as error:
        result["status"] = "failed"; result["errors"].append(str(error))
    return result


def require_unique_media(rows: list[dict]) -> None:
    seen = {}
    for row in rows:
        value = checked_hash(row["media"]["video_sha256"]["sequence_lossless.mkv"])
        require(value not in seen, "Duplicate lossless video cannot count as a distinct clip: " + row["run"] + " duplicates " + seen.get(value, ""))
        seen[value] = row["run"]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    protocol = parser.add_mutually_exclusive_group(required=True)
    protocol.add_argument("--plan")
    protocol.add_argument("--legacy-a0", action="store_true")
    parser.add_argument("--reference-target")
    parser.add_argument("--output", required=True)
    parser.add_argument("runs", nargs="+")
    args = parser.parse_args()
    try:
        require(1 <= len(args.runs) <= 10, "Supply one to ten explicit run directories; fewer than ten is incomplete")
        runs = [run_path(value) for value in args.runs]
        require(len(set(runs)) == len(runs), "Duplicate run directory")
        output = Path(args.output)
        require(output.is_absolute() and output.suffix == ".json" and output.resolve().is_relative_to(LOGS.resolve()) and output.parent.is_dir() and not output.exists(), "Output must be a new JSON inside existing logs directory")
        plan = None
        if args.plan:
            require(args.reference_target is None, "New plan cannot use a historical reference override")
            reference_path = Path(args.plan).resolve(strict=True)
            plan = load_plan(reference_path, ROOT)
            reference = plan
        else:
            require(args.reference_target is not None, "Historical audit needs its original reference target")
            reference_path = Path(args.reference_target).resolve(strict=True)
            require(reference_path.is_relative_to(LOGS.resolve()) and reference_path.name == "target.json", "Unexpected reference target")
            require(sha(reference_path) == LEGACY_REFERENCE_SHA, "Historical frozen reference hash changed")
            reference = read_json(reference_path)
            require(reference["source_revision"] == FINAL_REVISION and fingerprint_map(reference)["game/scripts/main.gd"] == FINAL_MAIN, "Reference is not the frozen historical graph")
        rows = [inspect_run(run, reference, plan) for run in runs]
        good = [row for row in rows if row["status"] == "verified"]
        require_unique_media(good)
        covered = set(c for row in good for c in row["coverage"]["captured_categories"])
        missing = [c for c in CATEGORIES if c not in covered]
        kits = sorted({r["inputs"]["kit"] for r in good}); paces = sorted({r["inputs"]["pace"] for r in good})
        modes = sorted({"arena" if int(r["inputs"]["first"]) % 2 == 0 else "war" for r in good})
        media_complete = len(rows) == len(good) == 10
        coverage_complete = not missing and set(kits) == set(KITS) and len(paces) == 4 and len(modes) == 2
        status = "failed" if any(r["status"] == "failed" for r in rows) else ("media_integrity_complete" if media_complete else "incomplete")
        result = {"task": "EXPERIENCE-122 motion index", "status": status, "media_integrity_complete": media_complete, "requested_runs": len(rows), "verified_runs": len(good),
                  "review_readiness": {"status": "pending_human_action_review", "catalogue_coverage_complete": coverage_complete,
                                       "normal_playback_review": "not_performed", "complete_follow_through_and_settle_confirmed": None,
                                       "scope": "Media integrity and category presence are technical checks. Each clip still requires a person to watch at normal playback speed and confirm the full reaction/flight/landing/settling where applicable; a last-frame event is not a complete action pass."},
                  "reference_target": str(reference_path), "reference_target_sha256": sha(reference_path), "final_source_revision": reference["source_revision"],
                  "evidence_protocol": "frozen_media_plan_v1" if plan is not None else "historical_a0_only",
                  "current_workspace_matches_plan": plan is not None,
                  "category_labels": LABELS, "covered_categories": sorted(covered), "missing_categories": missing,
                  "kits": kits, "paces": paces, "modes": modes, "runs": rows,
                  "review_links": [{"run": r["run"], "preview_markdown": "[" + Path(r["run"]).name + "](/" + normal_path(r["links"]["preview"]) + ")"} for r in good],
                  "human_normal_playback_review": "not_performed", "audio": "No audio track; Master was muted. These clips cannot satisfy three-material blind listening.",
                  "limits": ["Media integrity completion is not complete-motion, gameplay-quality or release approval; review readiness is separate.", "Timing is actual sampled wall time, including game slow motion. Capture readback/file-write overhead is measured and must not be reported as uninstrumented FPS.", "Two lossless PNG samples plus all-frame PTS were validated; not all pixels of all frames.", "Images, event flags and automated captures do not establish human perception, normal-playback readability, fun or suitability for sale.", "A clip can stop at 35 seconds while the natural game completes later. Events after that cutoff are explicitly excluded from visual coverage.", "Planned audits permit no historical source exceptions. Explicit legacy-a0 mode audits its SHA-locked historical reference, not the current workspace; only that mode retains the two named early main-display exceptions.", "Plan pipeline hashes describe reviewed current capture/encoding tools; video target metadata proves the four executed Godot drivers and production inputs, not an independently recorded encoder source snapshot during every run."]}
        with output.open("x", encoding="utf-8") as stream:
            json.dump(result, stream, ensure_ascii=False, indent=2); stream.write("\n")
        print(json.dumps({"output": str(output), "status": status, "verified_runs": len(good), "missing_categories": missing}, ensure_ascii=False))
        return 2 if status == "failed" else (0 if media_complete else 1)
    except (OSError, ValueError, KeyError, TypeError) as error:
        print(f"MOTION122 index error: {error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
