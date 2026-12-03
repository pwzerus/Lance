"""Audit explicit 1800-second, single-process play087 GPU runs, offline.

python -B -S game/tests/summarize_experience122_longqa.py \
  --starter RUN_A --heavy RUN_B --source-root E:/GALUMU --output NEW.json

Four predeclared difficulties: --plan PLAN --tier0 RUN_0 --tier1 RUN_1
  --tier2 RUN_2 --tier3 RUN_3 --source-root E:/GALUMU --output NEW.json

No run discovery, engine launch, save mutation, dependencies, or overwritten
reports. Exit 0 means complete consistent evidence, NOT stable 60 FPS or human
acceptance. A missing, short, mixed-source, or interrupted run exits 1/blocked.
"""
from __future__ import annotations

import argparse
from collections import Counter
from datetime import datetime, timedelta
import hashlib
import json
import math
from pathlib import Path
import re
import statistics
import sys

from prepare_experience122_media import load_plan, source_map as plan_sources


SCHEMA = "longqa122_v2"
MAX_BYTES = 32 * 1024 * 1024
CACHE_WARNING = "ERROR: Can't create shader cache folder, no shader caching will happen: user://"
ACTIVITIES = {"replay_transition", "result_menu", "unseated", "mounted_contact", "mounted_charge", "mounted_other"}
START = re.compile(r"^START utc=(\S+) pid=(\d+) jobMiB=(\d+) executable=(.+?) reserveMiB=(\d+) startupMiB=(\d+) timeoutSeconds=(\d+) longQa122=(True|False) requestedRunSeconds=(\d+)$")
MEM = re.compile(r"^MEM seconds=(\d+) privateMiB=([0-9.]+) workingMiB=([0-9.]+) availableRamMiB=(\d+) availableCommitMiB=(\d+)$")
EXIT = re.compile(r"^EXIT code=(-?\d+) seconds=([0-9.]+)$")
KITS = {
    "starter": {"armor": "mail_basic", "helmet": "helm_nasal", "shield": "shield_basic", "lance": "lance_ash", "horse": "horse_bay", "caparison": "caparison_none", "crest": "crest_bend"},
    "heavy": {"armor": "de_armor_5", "helmet": "de_helmet_5", "shield": "de_shield_5", "lance": "de_lance_stout_5", "horse": "horse_courser", "caparison": "caparison_velvet", "crest": "crest_bend"},
}


class EvidenceError(ValueError):
    pass


def need(value, message):
    if not value:
        raise EvidenceError(message)


def num(value, label):
    need(type(value) in (int, float) and math.isfinite(value), label + ": finite number required")
    return float(value)


def integer(value, label):
    value = num(value, label)
    need(value == int(value), label + ": integer required")
    return int(value)


def sha(path):
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest().upper()


def digest(value):
    need(isinstance(value, str) and re.fullmatch(r"[a-fA-F0-9]{64}", value), "Invalid SHA256")
    return value.upper()


def normalized(value):
    return str(value).replace("\\", "/").rstrip("/").casefold()


def object_pairs(pairs):
    result = {}
    for key, value in pairs:
        need(key not in result, "Duplicate JSON key: " + key)
        result[key] = value
    return result


def bad_constant(value):
    raise EvidenceError("Non-finite JSON constant: " + value)


def finite_float(value):
    result = float(value)
    need(math.isfinite(result), "Overflowing JSON number")
    return result


def parse(text):
    return json.loads(text, object_pairs_hook=object_pairs, parse_float=finite_float, parse_constant=bad_constant)


def read(path):
    need(path.is_file(), "Missing evidence: " + str(path))
    need(path.stat().st_size <= MAX_BYTES, "Oversized evidence: " + str(path))
    return path.read_text(encoding="utf-8-sig")


def load(path):
    result = parse(read(path))
    need(isinstance(result, dict), "Expected JSON object: " + str(path))
    return result


def near(a, b, label, tolerance=0.000005):
    # Timestamp/summary serialization consistency only, never source equality.
    need(abs(num(a, label) - num(b, label)) <= tolerance, label + ": inconsistent recorded timing")


def percent(count, total):
    return count * 100.0 / total if total else None


def slope(rows, time_key, value_key):
    if len(rows) < 2:
        return None
    xs = [row[time_key] for row in rows]
    ys = [row[value_key] for row in rows]
    xmean, ymean = statistics.fmean(xs), statistics.fmean(ys)
    denominator = sum((x - xmean) ** 2 for x in xs)
    return 60 * sum((x - xmean) * (y - ymean) for x, y in zip(xs, ys)) / denominator if denominator else None


def trend(rows, value_keys, width=300.0):
    result = []
    if not rows:
        return result
    final = rows[-1]["seconds"]
    for index in range(int(final // width) + 1):
        selected = [row for row in rows if index * width <= row["seconds"] < (index + 1) * width]
        if not selected:
            continue
        values = {}
        for key in value_keys:
            numbers = [row[key] for row in selected]
            values[key] = {"min": min(numbers), "max": max(numbers), "mean": statistics.fmean(numbers),
                           "first": numbers[0], "last": numbers[-1], "slope_per_minute": slope(selected, "seconds", key)}
        result.append({"from_seconds": index * width, "to_seconds": min(final, (index + 1) * width),
                       "full_300s_window": final >= (index + 1) * width, "samples": len(selected), "values": values})
    return result


def stats(value, label):
    need(isinstance(value, dict), label + ": missing frame summary")
    frames = integer(value.get("frames"), label + ".frames")
    fps = num(value.get("fps"), label + ".fps")
    need(frames > 0 and fps > 0, label + ": empty/nonpositive timing")
    quantiles = [num(value.get(key), label + "." + key) for key in ("p50_ms", "p95_ms", "p99_ms", "max_ms")]
    need(0 < quantiles[0] <= quantiles[1] <= quantiles[2] <= quantiles[3], label + ": unordered timing quantiles")
    counts = {key: integer(value.get(key), label + "." + key) for key in ("over_16_7ms", "over_33ms", "over_50ms")}
    need(0 <= counts["over_50ms"] <= counts["over_33ms"] <= counts["over_16_7ms"] <= frames, label + ": impossible frame counts")
    for key, threshold in (("over_16_7ms", 16.7), ("over_33ms", 33.334), ("over_50ms", 50.0)):
        for p, q in zip((.5, .95, .99), quantiles):
            index = int((frames - 1) * p)
            need(counts[key] >= frames - index if q > threshold else counts[key] <= frames - index - 1,
                 label + ": quantile contradicts exact threshold count")
    return {**value, "over_16_7ms_percent": percent(counts["over_16_7ms"], frames),
            "over_33_334ms_percent": percent(counts["over_33ms"], frames),
            "over_50ms_percent": percent(counts["over_50ms"], frames),
            "summed_frame_seconds": frames / fps,
            "p99_within_16_7ms": quantiles[2] <= 16.7,
            "p99_within_33_334ms": quantiles[2] <= 33.334,
            "every_observed_frame_within_16_7ms": counts["over_16_7ms"] == 0}


def partition(groups, whole, label):
    need(isinstance(groups, dict) and groups, label + ": missing groups")
    parsed = {key: stats(value, label + "." + key) for key, value in groups.items()}
    for key in ("frames", "over_16_7ms", "over_33ms", "over_50ms"):
        need(sum(row[key] for row in parsed.values()) == whole[key], label + ": non-partitioned " + key)
    near(sum(row["summed_frame_seconds"] for row in parsed.values()), whole["summed_frame_seconds"], label + " timing sum", .0001)
    near(max(row["max_ms"] for row in parsed.values()), whole["max_ms"], label + " maximum")
    return parsed


def control_parameters(extra, kit):
    need(isinstance(extra, str), "Missing recorded user parameters")
    tokens = extra.split()
    flags = {"--long-qa122", "--blood", "--no-slow", "--no-shake", "--capture-render", "--fullscreen"}
    values = {}
    for token in tokens:
        if token in flags:
            key, value = token, True
        else:
            match = re.fullmatch(r"(--seconds|--kit|--mode|--difficulty|--free-tier)=([a-z0-9_]+)", token)
            need(match is not None, "Unexpected/ambiguous QA parameter: " + token)
            key, value = match.groups()
        need(key not in values, "Duplicate QA parameter: " + key)
        values[key] = value
    need(values.get("--long-qa122") is True and values.get("--seconds") == "1800", "Must explicitly request one 1800-second long run")
    need(values.get("--kit") == kit, "Explicit run kit differs from assigned input")
    need(values.get("--mode", "arena") in ("arena", "war"), "Invalid mode")
    need(values.get("--difficulty", "1") in ("0", "1", "2"), "Invalid legacy difficulty")
    need(values.get("--free-tier", "0") in ("0", "1", "2", "3"), "Invalid free-duel tier")
    return values


def source_contract(target, report, root, plan=None):
    need(target.get("target") == "source" and target.get("budget") == "gpu" and target.get("pck_sha256") is None, "Expected protected source GPU run")
    recorded = {}
    for row in target.get("source_fingerprints", []):
        path = str(row["path"]).replace("\\", "/")
        need(path not in recorded and not Path(path).is_absolute() and ".." not in Path(path).parts, "Invalid/duplicate recorded source path")
        recorded[path] = digest(row["sha256"])
    actual = {path.relative_to(root).as_posix(): sha(path) for folder in (root / "game/scripts", root / "game/data")
              for path in folder.rglob("*") if path.is_file() and path.suffix in (".gd", ".json")}
    need(recorded and recorded == actual, "Recorded production sources differ from the explicit current source root/inventory")
    revision = target.get("source_revision")
    need(isinstance(revision, str) and re.fullmatch(r"[a-f0-9]{40}", revision), "Missing full source revision")
    need(target.get("external_inputs") == [], "Unexpected external solver inputs")
    need(digest(target.get("project_settings_sha256")) == sha(root / "game/project.godot"), "Project settings changed")
    chain = target.get("external_driver_chain")
    need(isinstance(chain, list) and len(chain) == 2, "Expected exact play087/live084 driver chain")
    driver_hashes = {}
    for row, name in zip(chain, ("test_play087.gd", "test_live084.gd")):
        path = root / "game/tests" / name
        need(normalized(row.get("path")) == normalized(path), "Driver path differs from explicit workspace")
        need(digest(row.get("sha256")) == sha(path), "Executed driver differs from current reviewed driver: " + name)
        driver_hashes[name] = digest(row["sha256"])
    harness = {name: sha(root / name) for name in ("Start-MemoryBound.ps1", "game/tests/run_phys115.ps1")}
    for key in ("harness_sha256_start", "harness_sha256_end"):
        value = report.get(key)
        need(isinstance(value, dict) and value.keys() == harness.keys(), "Missing guard/wrapper source evidence")
        need({name: digest(value[name]) for name in value} == harness, "QA guard/wrapper changed during or since the run")
    if plan is not None:
        need(revision == plan["source_revision"], "Long run revision differs from frozen plan")
        need(recorded == {name: value.upper() for name, value in plan_sources(plan).items()}, "Long run production differs from frozen plan")
        need(digest(target["project_settings_sha256"]) == digest(plan["project_settings_sha256"]), "Long run project differs from frozen plan")
        need(driver_hashes == {name: value.upper() for name, value in plan["longqa_drivers"].items()}, "Long run drivers differ from frozen plan")
        need(harness == {name: digest(plan["harnesses"][name]) for name in harness}, "Long run protection differs from frozen plan")
    guard = read(root / "Start-MemoryBound.ps1")
    need(re.search(r"Rate\s*=\s*2500\b", guard) and r'Local\GALUMU.MemoryBound' in guard and '0x2200' in guard,
         "Reviewed guard no longer configures CPU25%, single instance and kill-on-close Job memory")
    return {"revision": revision, "production": recorded, "project": digest(target["project_settings_sha256"]),
            "driver": driver_hashes, "harness": harness}


def memory_evidence(text, pid, timeout, wall, executable):
    lines = text.splitlines()
    starts = [START.fullmatch(line) for line in lines if line.startswith("START ")]
    exits = [EXIT.fullmatch(line) for line in lines if line.startswith("EXIT ")]
    need(len(starts) == len(exits) == 1 and starts[0] and exits[0], "Need one actual process START and normal EXIT")
    start, end = starts[0], exits[0]
    need(int(start[2]) == pid and normalized(start[4]) == normalized(executable), "Memory trace PID/executable mismatch")
    need((int(start[3]), int(start[5]), int(start[6]), int(start[7]), start[8], int(start[9])) == (1024, 500, 1780, timeout, "True", 1800), "Protected resource/start budget or explicit long marker differs")
    duration = float(end[2])
    need(int(end[1]) == 0 and wall <= duration <= timeout, "Guardian did not normally contain the entire measured run")
    need(sum(line.startswith("QA_DESKTOP ") for line in lines) == 1 and lines.count("QA_DESKTOP_CLOSED=True") == 1,
         "Missing unique isolated-desktop creation/closure")
    need(not any(word in text for word in ("STOP ", "TIMEOUT", "QA_DESKTOP_CLOSED=False")), "Guard stopped/expired the run")
    rows = []
    for line in lines:
        if not line.startswith("MEM "):
            continue
        match = MEM.fullmatch(line)
        need(match is not None, "Malformed memory sample")
        values = [float(v) for v in match.groups()]
        need(all(math.isfinite(v) and v >= 0 for v in values), "Nonfinite/negative memory telemetry")
        row = dict(zip(("seconds", "private_mib", "working_mib", "available_ram_mib", "available_commit_mib"), values))
        need(not rows or row["seconds"] > rows[-1]["seconds"], "Memory sample time restarted/repeated")
        need(row["private_mib"] <= 900 and row["available_ram_mib"] >= 500 and row["available_commit_mib"] >= 512, "Recorded sample breached runtime protection")
        rows.append(row)
    # MEM rounds process age to whole seconds; EXIT retains one decimal.
    need(rows and rows[0]["seconds"] <= 5 and -.5 <= duration - rows[-1]["seconds"] <= 2.0, "Memory trace does not cover process start through normal exit")
    gaps = [b["seconds"] - a["seconds"] for a, b in zip(rows, rows[1:])]
    need(not gaps or max(gaps) <= 5, "Memory telemetry has an unexplained gap exceeding 5 seconds")
    start_utc = datetime.fromisoformat(start[1].replace("Z", "+00:00"))
    need(start_utc.tzinfo is not None, "START needs a timezone")
    return {"engine_pid": pid, "start_utc": start_utc.isoformat(), "end_utc": (start_utc + timedelta(seconds=duration)).isoformat(),
            "guardian_seconds": duration, "samples": len(rows), "largest_sample_gap_seconds": max(gaps, default=0),
            "sampled_peak_private_mib": max(row["private_mib"] for row in rows),
            "sampled_peak_working_mib": max(row["working_mib"] for row in rows),
            "minimum_available_ram_mib": min(row["available_ram_mib"] for row in rows),
            "minimum_available_commit_mib": min(row["available_commit_mib"] for row in rows),
            "private_slope_after_process_second60_mib_per_minute": slope([r for r in rows if r["seconds"] >= 60], "seconds", "private_mib"),
            "windows": trend(rows, ("private_mib", "working_mib", "available_ram_mib", "available_commit_mib")),
            "scope": "Every MEM line, including startup/cleanup; sampled peaks are not continuous allocation maxima. Trend alone does not prove or disprove a leak. Time is guardian process age, not match time."}


def heartbeat_evidence(run, report):
    lines = read(run / "results/heartbeats.ndjson").splitlines()
    # The real scheduler uses elapsed+60, so sub-20s late frames can accumulate
    # drift. Do not turn a fixed count into an unstated FPS acceptance gate.
    # Contiguous PID/sequence, each real interval and the final endpoint below
    # establish coverage without inventing catch-up observations.
    need(len(lines) >= 2 and all(lines), "Missing periodic/final heartbeat history")
    beats = [parse(line) for line in lines]
    progress = report.get("progress_monitor")
    need(isinstance(progress, dict) and progress.get("enforced") is True, "Progress watchdog was not enforced")
    need(progress.get("stop_reason") == "", "Run stopped for lost model/result progress")
    need(integer(progress.get("heartbeat_count"), "heartbeat_count") == len(beats), "Final heartbeat count differs from retained history")
    need(progress.get("no_progress_limit_seconds") == 20.0 and progress.get("no_result_limit_seconds") == 180.0, "Progress thresholds changed")
    intervals = progress.get("result_intervals_seconds")
    need(isinstance(intervals, list) and len(intervals) == len(report["matches"]), "Real result intervals missing")
    last_time = 0.0
    for index, beat in enumerate(beats):
        need(isinstance(beat, dict) and beat.get("partial") is True and beat.get("long_qa_completed") is False, "Heartbeat is not a partial observation")
        need(integer(beat.get("engine_pid"), "heartbeat pid") == report["engine_pid"] and integer(beat.get("sequence"), "heartbeat sequence") == index + 1, "Heartbeat process/sequence discontinuity")
        elapsed = num(beat.get("elapsed_wall_seconds"), "heartbeat elapsed")
        need(last_time < elapsed <= report["wall_seconds"] and elapsed - last_time < 80, "Heartbeat stalled or repeated")
        if index < len(beats) - 1:
            need(round(elapsed * 1000000) - round(last_time * 1000000) >= 60000000,
                 "Periodic heartbeat ran before its declared cadence")
        p = beat.get("progress")
        need(isinstance(p, dict) and p.get("enforced") is True and p.get("stop_reason") == "", "Heartbeat records a failed/stopped watchdog")
        need(integer(p.get("heartbeat_count"), "prior heartbeat count") == index, "Heartbeat history was spliced")
        observed = integer(beat.get("results_observed"), "observed results")
        expected_observed = sum(num(row["seconds"], "result time") <= elapsed for row in report["matches"])
        need(observed == expected_observed and p.get("result_intervals_seconds") == intervals[:observed], "Heartbeat result history differs from actual Main result records")
        need(p.get("started_usec") == progress.get("started_usec"), "Heartbeat timer restarted")
        for key, limit in (("maximum_no_progress_seconds", 20), ("no_progress_seconds", 20), ("maximum_no_result_seconds", 180), ("no_result_seconds", 180)):
            need(0 <= num(p.get(key), key) < limit and 0 <= num(progress.get(key), key) < limit, "Watchdog limit reached: " + key)
        last_time = elapsed
    need(load(run / "results/heartbeat.json") == beats[-1], "Latest heartbeat does not match final history record")
    near(last_time, report["wall_seconds"], "Final heartbeat wall time")
    for key in ("battle_id", "last_result_battle", "last_progress_usec", "last_result_usec", "model_time", "phase", "pass", "result_visible"):
        need(beats[-1]["progress"].get(key) == progress.get(key), "Final progress differs from heartbeat: " + key)
    need(num(progress.get("heartbeat_write_usec"), "heartbeat cost") >= num(beats[-1]["progress"].get("heartbeat_write_usec"), "prior heartbeat cost"), "Heartbeat IO time reversed")
    return {"retained_observations": len(beats), "first_seconds": beats[0]["elapsed_wall_seconds"], "last_seconds": last_time,
            "maximum_gap_seconds": max(b["elapsed_wall_seconds"] - a["elapsed_wall_seconds"] for a, b in zip(beats, beats[1:])),
            "maximum_no_progress_seconds": progress["maximum_no_progress_seconds"], "maximum_no_result_seconds": progress["maximum_no_result_seconds"],
            "total_heartbeat_write_ms": progress["heartbeat_write_usec"] / 1000.0,
            "scope": "Retained minute/final observations from one PID; final heartbeat remains partial, completion is proved by report plus protected normal EXIT."}


def audit_run(run, kit, root, plan=None, expected_tier=None):
    target, receipt, report = (load(run / name) for name in ("target.json", "receipt.json", "results/report.json"))
    if plan is not None:
        need(type(expected_tier) is int and 0 <= expected_tier <= 3, "Explicit planned tier required")
        task = plan["longqa_tasks"][expected_tier]
        need(run.parent == root / "docs/development/logs" and run.name == task["name"], "Run is not the explicitly planned tier directory")
        need(target.get("extra") == task["extra"] and target.get("timeout_seconds") == task["timeout_seconds"], "Predeclared long-QA settings changed")
        need(kit == task["kit"] and report.get("free_difficulty") == expected_tier, "Actual difficulty/kit differs from planned tier")
    need(report.get("passed") is True and report.get("failures") == [], "Run reports failed checks")
    need(report.get("long_qa_schema") == SCHEMA, "Missing longqa122_v2 frame/activity/history evidence")
    for owner in (target, receipt, report):
        need(owner.get("long_qa122") is True, "Ordinary/short test cannot satisfy long QA")
    need(receipt.get("long_qa_completed") is True and report.get("long_qa_completed") is True, "Long run did not complete")
    need(report.get("requested_seconds") == 1800 and target.get("required_run_seconds") == 1800, "Not one requested 1800-second run")
    wall = num(report.get("wall_seconds"), "measured wall")
    timeout = integer(target.get("timeout_seconds"), "timeout")
    need(1800 <= wall < timeout and 1860 <= timeout <= 2100 and receipt.get("timeout_seconds") == timeout, "Wall/timeout duration mismatch")
    params = control_parameters(target.get("extra"), kit)
    need(report.get("kit") == kit and report.get("equipped") == KITS[kit], "Actual equipped kit differs from the named representative case")
    need(report.get("mode") == params.get("--mode", "arena") and report.get("difficulty") == int(params.get("--difficulty", "1")) and report.get("free_difficulty") == int(params.get("--free-tier", "0")), "Reported mode/difficulty differs from actual request")
    need(report.get("blood") is bool(params.get("--blood", False)), "Blood setting differs")
    settings = report.get("settings")
    need(isinstance(settings, dict) and settings.get("sound") is True and settings.get("blood") is report["blood"] and settings.get("slow_motion") is ("--no-slow" not in params) and settings.get("shake") is ("--no-shake" not in params), "Effects/settings do not match the requested quality conditions")
    pid = integer(report.get("engine_pid"), "engine pid")
    need(pid > 0 and receipt.get("engine_pid") == pid, "Driver/wrapper PID differs")
    need(normalized(report.get("executable")) == normalized(target.get("executable")), "Executable mismatch")
    need(receipt.get("exit_code") == 0 and receipt.get("guardian_exit_zero") is True and receipt.get("isolated_desktop_closed") is True and receipt.get("unexpected_engine_error") is False, "Missing normal protected GPU completion")
    report_receipts = receipt.get("reports")
    need(isinstance(report_receipts, list) and len(report_receipts) == 1 and normalized(report_receipts[0].get("path")) == normalized(run / "results/report.json") and report_receipts[0].get("passed") is True, "Receipt points to a different/missing report")
    memory = memory_evidence(read(run / "memory.log"), pid, timeout, wall, target["executable"])
    near(receipt.get("guardian_seconds"), memory["guardian_seconds"], "wrapper/guard duration", .051)
    near(receipt.get("measured_run_seconds"), wall, "wrapper/report duration")
    engine = read(run / "engine.log")
    classified_engine = "\n".join("KNOWN_CACHE_WARNING" if line == CACHE_WARNING else line for line in engine.splitlines())
    need(not re.search(r"SCRIPT ERROR|ERROR:", classified_engine), "Unclassified engine error")
    need(engine.count(CACHE_WARNING) == receipt.get("cache_warning_count"), "Cache warning count mismatch")
    need("Godot Engine v4.5.1.stable" in engine and "OpenGL API" in engine and "GALUMU_BUILD v" + str(report.get("version")) in engine, "Missing actual GPU/engine/build startup evidence")
    matches = report.get("matches")
    need(isinstance(matches, list) and len(matches) >= 10, "Insufficient actual Main result history for watchdog-compliant 30 minutes")
    need("PLAY087 results=" + str(len(matches)) + " failures=[]" in engine, "Engine completion marker differs from result ledger")
    intervals = report.get("progress_monitor", {}).get("result_intervals_seconds", [])
    need(len(intervals) == len(matches), "Missing per-result timing intervals")
    previous = 0.0
    for index, row in enumerate(matches):
        seconds = num(row.get("seconds"), "Main result time")
        need(previous < seconds <= wall and seconds - previous < 180, "Actual Main results stopped/repeated")
        near(intervals[index], seconds - previous, "result watchdog interval")
        need(row.get("seed") == 87000 + index * 97 and row.get("profile_matches") == index + 1 and row.get("save_pending") is False and row.get("bus_count") == 5, "Main replay/reward/audio ledger is inconsistent")
        need(isinstance(row.get("result"), dict) and type(row["result"].get("winner")) in (int, float) and row["result"]["winner"] in (-1, 0, 1) and isinstance(row.get("hits"), list), "Missing actual match result/contact list")
        previous = seconds
    saved = load(run / "results/qa_profile.json")
    need(saved.get("matches") == len(matches) and saved.get("coins") == matches[-1].get("coins") and saved.get("renown") == matches[-1].get("renown") and saved.get("equipped") == report["equipped"], "Final actual QA save differs from reward/equipment ledger")
    heartbeat = heartbeat_evidence(run, report)
    whole = stats(report.get("all_frames"), "all_frames")
    need(0 <= wall - whole["summed_frame_seconds"] <= 1 + whole["max_ms"] / 1000, "Frame wall time does not cover the measured run")
    phases = partition(report.get("phases"), whole, "phases")
    need(set(report.get("activities", {})) <= ACTIVITIES, "Unknown activity attribution")
    activities = partition(report.get("activities"), whole, "activities")
    need({"replay_transition", "result_menu", "mounted_charge"} <= activities.keys(), "Missing genuine replay/result/charge frame coverage")
    contact_events = sum(event.get("type") == "hit" for row in matches for event in row["hits"] if isinstance(event, dict))
    unseat_events = sum(event.get("type") == "unseat" for row in matches for event in row["hits"] if isinstance(event, dict))
    coverage = {"actual_contact_events_in_completed_matches": contact_events,
                "actual_unseat_events_in_completed_matches": unseat_events,
                "contact_phase_frames": phases.get("contact", {}).get("frames", 0),
                "unseated_activity_frames": activities.get("unseated", {}).get("frames", 0)}
    coverage["contact_observed"] = contact_events > 0 and coverage["contact_phase_frames"] > 0
    coverage["fall_observed"] = unseat_events > 0 and coverage["unseated_activity_frames"] > 0
    coverage["complete"] = coverage["contact_observed"] and coverage["fall_observed"]
    coverage["scope"] = "Actual resolved events AND measured frame groups must exist; an ended phase alone is not a fall. Observation at least once is coverage, not representative sample size or animation approval. No outcome is forced."
    contract = report.get("timing_contract", {})
    need(contract.get("percentile") == "sorted[floor((frames-1)*p)]" and contract.get("over_16_7ms") == "strictly greater than 16.7 wall milliseconds" and contract.get("ended_is_not_fall") is True and contract.get("raw_frame_arrays_saved") is False, "Unknown timing interpretation")
    samples = report.get("samples")
    need(isinstance(samples, list) and samples, "Missing per-second resource/node samples")
    sampled, last_time, last_matches = [], -1.0, 0
    for row in samples:
        time = num(row.get("seconds"), "sample time")
        count = integer(row.get("matches"), "sample matches")
        need(last_time < time <= wall and last_matches <= count <= len(matches), "Resource sample time/match count reversed")
        need(row.get("phase") in phases, "Unknown resource-sample phase")
        item = {"seconds": time, "resources": integer(row.get("resources"), "resource count"), "nodes": integer(row.get("nodes"), "node count"), "sampled_fps": num(row.get("fps"), "sampled FPS")}
        need(min(item["resources"], item["nodes"], item["sampled_fps"]) >= 0, "Negative resource sample")
        sampled.append(item); last_time, last_matches = time, count
    need(samples[0]["seconds"] < 20 and wall - samples[-1]["seconds"] < 20, "Resource telemetry does not span the run")
    signature = source_contract(target, report, root, plan)
    window = report.get("window", {})
    picture = None
    if "--capture-render" in params:
        path = run / "results/after_timing.png"
        need(path.is_file(), "Requested post-timing picture missing")
        with path.open("rb") as stream:
            header = stream.read(24)
        need(header[:8] == b"\x89PNG\r\n\x1a\n" and header[12:16] == b"IHDR", "Invalid PNG header")
        size = [int.from_bytes(header[16:20], "big"), int.from_bytes(header[20:24], "big")]
        need(window.get("image_size") == "(%d, %d)" % tuple(size), "Actual image dimensions differ")
        picture = {"path": str(path), "sha256": sha(path), "size": size, "scope": "Post-timing frame only; no pixel content review by this offline tool."}
    evidence_files = ("target.json", "receipt.json", "engine.log", "memory.log", "results/report.json", "results/heartbeat.json", "results/heartbeats.ndjson", "results/qa_profile.json")
    return {"directory": str(run), "kit": kit, "source_revision_label": target.get("source_revision"), "version": report.get("version"),
            "wall_seconds": wall, "configuration": {"mode": report["mode"], "difficulty": report["difficulty"], "free_difficulty": report["free_difficulty"], "blood": report["blood"], "settings": settings, "equipped": report["equipped"], "window": window},
            "evidence_sha256": {name: sha(run / name) for name in evidence_files}, "source_signature": signature,
            "guard": {"job_memory_mib": 1024, "private_stop_mib": 900, "system_reserve_mib": 500, "commit_reserve_mib": 512, "configured_cpu_percent": 25, "timeout_seconds": timeout, "single_instance": True},
            "memory": memory, "heartbeat": heartbeat, "actual_main_results": len(matches),
            "runtime_completed": True, "hotspot_coverage": coverage,
            "outcomes_not_human_win_rates": dict(Counter(str(row["result"]["winner"]) for row in matches)),
            "frames": whole, "phases": phases, "activities": activities,
            "resource_samples": {"count": len(sampled), "peak_resources": max(r["resources"] for r in sampled), "peak_nodes": max(r["nodes"] for r in sampled), "windows": trend(sampled, ("resources", "nodes"))},
            "timing_contract": contract, "post_timing_image": picture,
            "activity_scope": "Unseated uses actual fighter flags outside visible results/replay intervals. It is not all ended frames; includes any remaining recovery/settling time and does not prove animation quality."}


def audit(starter, heavy, root):
    runs, blockers, warnings = [], [], []
    if starter == heavy:
        blockers.append({"scope": "pair", "reason": "Starter and heavy must be distinct explicit runs"})
    for kit, path in (("starter", starter), ("heavy", heavy)):
        try:
            runs.append(audit_run(path, kit, root))
        except (EvidenceError, OSError, KeyError, IndexError, AttributeError, TypeError, json.JSONDecodeError, ValueError) as error:
            blockers.append({"kit": kit, "directory": str(path), "reason": str(error)})
    if len(runs) == 2:
        if runs[0]["source_signature"] != runs[1]["source_signature"] or runs[0]["version"] != runs[1]["version"]:
            blockers.append({"scope": "pair", "reason": "Runs have different production/project/driver/guard sources"})
        a, b = sorted(runs, key=lambda row: row["memory"]["start_utc"])
        if datetime.fromisoformat(a["memory"]["end_utc"]) > datetime.fromisoformat(b["memory"]["start_utc"]):
            blockers.append({"scope": "pair", "reason": "Protected run wall intervals overlap"})
        differing_conditions = [key for key in ("mode", "difficulty", "free_difficulty", "blood", "settings", "window")
                                if runs[0]["configuration"][key] != runs[1]["configuration"][key]]
        if differing_conditions:
            warnings.append({"kind": "different_representative_conditions", "fields": differing_conditions,
                             "message": "Both runs remain individually recorded, but this is not a kit-only causal performance comparison."})
    for run in runs:
        if not run["hotspot_coverage"]["complete"]:
            blockers.append({"scope": "hotspot_coverage", "kit": run["kit"], "runtime_completed": True,
                             "reason": "Full run completed, but actual contact or unseat events/frame groups did not cover the requested hot paths", "coverage": run["hotspot_coverage"]})
    return {"passed": not blockers and len(runs) == 2, "status": "blocked" if blockers or len(runs) != 2 else "complete_two_kit_longqa_evidence",
            "explicit_inputs": {"starter": str(starter), "heavy": str(heavy), "source_root": str(root)}, "blockers": blockers, "warnings": warnings, "runs": runs,
            "two_runtime_sessions_completed": len(runs) == 2,
            "both_hotspot_coverage_complete": len(runs) == 2 and all(run["hotspot_coverage"]["complete"] for run in runs),
            "performance_acceptance": {"stable_60fps_claim": False, "reason": "Audit success means complete evidence, not a performance target. Inspect whole-run and activity P95/P99, >16.7ms counts and maximum stalls; average FPS alone is insufficient."},
            "limits": ["Two representative authored equipment fixtures, not all four free-duel difficulties, every horse, earned progression, or human players.",
                       "Real Main/Battle/result/reward/replay paths with production autoplay and muted hardware audio; no OS-input or human motion/impact assessment.",
                       "Full memory log is sampled approximately once per second; observed peaks and slopes do not prove absence of transient allocation or a leak.",
                       "Frame quantiles/counts are driver-produced summaries, checked for consistency; raw per-frame values are not retained and cannot be independently re-quantiled.",
                       "Phases and activities are separate complete partitions of the same frames; do not add them together. Replay transition covers the interval after a replay click, not every possible scene transition.",
                       "Startup before the measured loop is excluded; replay intervals are retained. GPU isolation and CPU25% are part of these conditions.",
                       "SHA/ledger consistency is local evidence, not signed attestation against deliberately fabricated reports or a release-readiness verdict."]}


def audit_tiers(paths, root, plan):
    """Retain the same full per-run gate, then require all four planned tiers."""
    runs, blockers = [], []
    if len(paths) != 4 or len(set(paths)) != 4:
        blockers.append({"scope": "tiers", "reason": "Four distinct explicit tier runs required"})
    for tier, path in enumerate(paths):
        kit = "starter" if tier < 2 else "heavy"
        try:
            run = audit_run(path, kit, root, plan, tier)
            run["planned_tier"] = tier
            runs.append(run)
        except (EvidenceError, OSError, KeyError, IndexError, AttributeError, TypeError, json.JSONDecodeError, ValueError) as error:
            blockers.append({"tier": tier, "kit": kit, "directory": str(path), "reason": str(error)})
    if runs:
        reference = runs[0]
        for run in runs[1:]:
            if run["source_signature"] != reference["source_signature"] or run["version"] != reference["version"]:
                blockers.append({"scope": "tiers", "reason": "Tier runs differ in production/project/driver/guard sources"})
            # Difficulty and authored equipment intentionally vary. The render
            # window and other presentation controls must remain comparable.
            for key in ("mode", "difficulty", "blood", "window"):
                if run["configuration"][key] != reference["configuration"][key]:
                    blockers.append({"scope": "tiers", "tier": run["planned_tier"], "reason": "Unexpected presentation change: " + key})
            for key in ("sound", "blood", "slow_motion", "shake"):
                if run["configuration"]["settings"].get(key) != reference["configuration"]["settings"].get(key):
                    blockers.append({"scope": "tiers", "tier": run["planned_tier"], "reason": "Effect quality changed: " + key})
        ordered = sorted(runs, key=lambda row: row["memory"]["start_utc"])
        for before, after in zip(ordered, ordered[1:]):
            if datetime.fromisoformat(before["memory"]["end_utc"]) > datetime.fromisoformat(after["memory"]["start_utc"]):
                blockers.append({"scope": "tiers", "reason": "Protected process wall intervals overlap"})
    for run in runs:
        if not run["hotspot_coverage"]["complete"]:
            blockers.append({"scope": "hotspot_coverage", "tier": run["planned_tier"], "runtime_completed": True,
                             "reason": "Actual contact and unseat event/frame coverage incomplete", "coverage": run["hotspot_coverage"]})
    complete = len(runs) == 4 and not blockers
    return {"passed": complete, "status": "complete_four_tier_longqa_evidence" if complete else "blocked",
            "explicit_inputs": {"tiers": {str(i): str(p) for i, p in enumerate(paths)}, "source_root": str(root)},
            "blockers": blockers, "warnings": [], "runs": runs,
            "four_runtime_sessions_completed": len(runs) == 4,
            "all_hotspot_coverage_complete": len(runs) == 4 and all(r["hotspot_coverage"]["complete"] for r in runs),
            "performance_acceptance": {"stable_60fps_claim": False,
                                       "reason": "Evidence completeness is separate from the unchanged 16.7ms frame budget. Inspect each tier's P95/P99, exact >16.7ms counts, activity hot paths, maximum stalls and memory windows."},
            "limits": ["Four distinct 1800-second processes, one per free-duel tier; not one two-hour process or a causal equipment-only comparison.",
                       "Tier0/1 use starter and tier2/3 heavy authored equipment. This does not cover every horse/equipment combination, earned progression or human players.",
                       "Real Main/Battle/result/reward/replay with production autoplay and muted hardware audio; no OS input, human motion review or listening.",
                       "Observed memory samples and slopes cannot establish the absence of every transient allocation or leak.",
                       "Frame quantiles/counts are driver summaries; raw frame arrays are not saved. Phases and activities are separate partitions, not additive durations.",
                       "Startup before the measured loop is excluded; replay intervals remain included. Isolated rendering, CPU25%, unchanged quality and memory protection are part of these measured conditions.",
                       "A complete audit is not commercial release approval, stable 60FPS, independent attestation, or human acceptance."]}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--starter", type=Path)
    parser.add_argument("--heavy", type=Path)
    parser.add_argument("--plan", type=Path)
    for tier in range(4):
        parser.add_argument("--tier" + str(tier), type=Path)
    parser.add_argument("--source-root", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    if args.output.exists():
        parser.error("Preserve existing evidence: choose a new output file")
    root = args.source_root.resolve()
    tiers = [getattr(args, "tier" + str(tier)) for tier in range(4)]
    if args.plan:
        if args.starter or args.heavy or not all(tiers):
            parser.error("--plan requires exactly --tier0..--tier3; do not mix the legacy two-kit interface")
        try:
            plan = load_plan(args.plan, root)
            result = audit_tiers([path.resolve() for path in tiers], root, plan)
            result["plan_file"] = str(args.plan.resolve())
            result["plan_sha256"] = sha(args.plan)
            result["frozen_source_revision"] = plan["source_revision"]
        except (ValueError, OSError, KeyError, TypeError) as error:
            parser.error(str(error))
    else:
        if any(tiers) or not args.starter or not args.heavy:
            parser.error("Choose --plan with all four tiers, or the original --starter/--heavy pair")
        result = audit(args.starter.resolve(), args.heavy.resolve(), root)
    try:
        with args.output.open("x", encoding="utf-8", newline="\n") as stream:
            json.dump(result, stream, ensure_ascii=False, indent=2, allow_nan=False)
            stream.write("\n")
    except OSError as error:
        parser.error(str(error))
    print(result["status"] + ": " + str(len(result["blockers"])) + " blockers; " + str(args.output))
    return 0 if result["passed"] else 1


if __name__ == "__main__":
    sys.exit(main())
