"""Stream recorded support traces; integrity checks are not gameplay acceptance.

Run with Python -B -S. Supply every report explicitly; output must be new.
Only the standard library is used. No engine, game state or source is modified.
"""

import argparse
import hashlib
import json
import math
from pathlib import Path
import sys


DT = 1.0 / 120.0
MAX_REPORT_BYTES = 32 * 1024 * 1024
MAX_LINE_BYTES = 2 * 1024 * 1024
MAX_FRAMES = 1401


def require(condition, message):
    if not condition:
        raise ValueError(message)


def finite(value):
    require(isinstance(value, (int, float)) and not isinstance(value, bool)
            and math.isfinite(value), "Expected finite numeric value")
    return float(value)


def wrap(value):
    return (value + math.pi) % (2 * math.pi) - math.pi


def angle(vector):
    require(isinstance(vector, list) and len(vector) == 2, "Invalid axis")
    x, y = (finite(item) for item in vector)
    require(x * x + y * y > 1e-12, "Zero-length axis")
    return math.atan2(y, x)


def sha_file(path):
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(65536), b""):
            digest.update(chunk)
    return digest.hexdigest()


def rider_metrics(index, trial_side):
    return {"index": index, "role": "trial" if index == trial_side else "reference",
            "prehit_initialized_ticks": 0, "no_saddle_ticks": 0,
            "max_abs_torso_desired_error": None, "max_abs_pelvis_target_error": None,
            "longest_no_saddle_interval": {"ticks": 0, "sampled_seconds": 0.0,
                                          "start_time": None, "end_time": None},
            "last": None, "_run_ticks": 0, "_run_start": None}


def update_metrics(metrics, fighter, frame, state_columns):
    body, desired, support = (fighter[key] for key in ("body", "desired", "support"))
    torso_axis = angle(body["down"])
    desired_axis = angle(desired["torso_down"])
    pelvis_axis = wrap(angle(body["hip_down"]) - math.pi / 2)
    pelvis_target = finite(support["pelvis_angle_target"])
    torso_error, pelvis_error = wrap(torso_axis - desired_axis), wrap(pelvis_axis - pelvis_target)
    require(abs(wrap(pelvis_error - finite(support["pelvis_axis_error"]))) < 1e-6,
            "Recomputed pelvis error disagrees with recorded axis error")
    sample = {"time": frame["time"], "tick": frame["tick"], "phase": frame["phase"]}
    for key, value in (("max_abs_torso_desired_error", torso_error),
                       ("max_abs_pelvis_target_error", pelvis_error)):
        if metrics[key] is None or abs(value) > metrics[key]["absolute_radians"]:
            metrics[key] = dict(sample, signed_radians=value, absolute_radians=abs(value),
                                absolute_degrees=math.degrees(abs(value)))
    contacts = fighter["mounted"]["support_contacts_in_tick"]
    require(isinstance(contacts, list) and all(isinstance(x, str) for x in contacts),
            "Invalid accumulated support contacts")
    if "saddle" not in contacts:
        metrics["no_saddle_ticks"] += 1
        if metrics["_run_ticks"] == 0:
            metrics["_run_start"] = frame["time"]
        metrics["_run_ticks"] += 1
        if metrics["_run_ticks"] > metrics["longest_no_saddle_interval"]["ticks"]:
            metrics["longest_no_saddle_interval"] = {
                "ticks": metrics["_run_ticks"], "sampled_seconds": metrics["_run_ticks"] * DT,
                "start_time": metrics["_run_start"], "end_time": frame["time"]}
    else:
        metrics["_run_ticks"], metrics["_run_start"] = 0, None
    state = dict(zip(state_columns, fighter["state"]))
    metrics["prehit_initialized_ticks"] += 1
    metrics["last"] = dict(sample, torso_actual_axis_radians=torso_axis,
        torso_desired_axis_radians=desired_axis, torso_desired_error_radians=torso_error,
        pelvis_axis_from_down_radians=pelvis_axis, pelvis_target_radians=pelvis_target,
        pelvis_target_error_radians=pelvis_error, support_contacts_in_tick=contacts,
        pelvis_minus_saddle=support["pelvis_minus_saddle"],
        state={key: state[key] for key in
               ("lean", "arm", "seat_strain", "unsteady", "injury", "speed", "hp", "seat_support")})


def audit_row(report_path, row, row_index, schema):
    descriptor = row["support_trace122"]
    require(descriptor["format"] == "compact_jsonl_per_row_v2", "Unknown sidecar format")
    require(descriptor["first_hit_observed"] is True and descriptor["truncated"] is False
            and descriptor["write_failed"] is False, "Incomplete support trace")
    identity = descriptor["identity"]
    require(identity["row"] == row_index, "Descriptor row index mismatch")
    for key in ("side", "seed", "phase_swapped", "target", "configuration"):
        require(identity[key] == row[key], "Descriptor identity mismatch: " + key)
    require(identity["policy"] == row["strategy"], "Descriptor policy mismatch")
    require(identity["side"] in (0, 1), "Invalid trial side")
    path = Path(descriptor["file"]).resolve(strict=True)
    require(path.parent == report_path.parent, "Sidecar outside report directory")
    require(path.suffix == ".jsonl", "Unexpected sidecar extension")
    first_hit = next((event for event in row["events"] if event.get("type") == "hit"), None)
    require(first_hit is not None, "No original natural hit event")
    hit_time = finite(first_hit["simulation_time"])
    require(abs(hit_time - finite(descriptor["first_hit_time"])) < 1e-8,
            "Descriptor hit time differs from original event")
    fighters = [rider_metrics(index, identity["side"]) for index in range(2)]
    digest, byte_count, line_count, post_steps, hit_frames = hashlib.sha256(), 0, 0, 0, 0
    previous_time = None
    with path.open("rb") as stream:
        while True:
            raw = stream.readline(MAX_LINE_BYTES + 1)
            if not raw:
                break
            require(len(raw) <= MAX_LINE_BYTES, "Sidecar line exceeds memory bound")
            line_count += 1
            require(line_count <= MAX_FRAMES, "Sidecar exceeds recorded frame limit")
            digest.update(raw)
            byte_count += len(raw)
            frame = json.loads(raw)
            require(frame["identity"] == identity, "Stream identity differs from descriptor")
            require(frame["line"] == line_count and frame["tick"] == line_count - 1,
                    "Noncontiguous line/tick sequence")
            time = finite(frame["time"])
            if previous_time is not None:
                require(abs(time - previous_time - DT) < 1e-8, "Non-120Hz sample interval")
            else:
                require(abs(time) < 1e-8, "Missing model-created time zero")
            previous_time = time
            require(frame["moment"] == ("model_created" if line_count == 1 else "post_step"),
                    "Unexpected observation moment")
            if line_count > 1:
                post_steps += 1
            require(len(frame["fighters"]) == 2, "Expected two fighter records")
            hit_indices = frame["hit_event_indices"]
            require(isinstance(hit_indices, list), "Invalid hit event references")
            require(hit_frames == 0, "Extra frame after first-hit boundary")
            if hit_indices:
                hit_frames += 1
                require(abs(time - hit_time) < 1e-8, "Hit frame time differs from original event")
                for event_index in hit_indices:
                    require(isinstance(event_index, int) and 0 <= event_index < len(row["events"]),
                            "Hit event index out of bounds")
                    event = row["events"][event_index]
                    require(event["type"] == "hit" and
                            abs(finite(event["simulation_time"]) - time) < 1e-8,
                            "Invalid natural hit event reference")
            else:
                require(time < hit_time, "Unlabelled frame at or after first hit")
            for index, fighter in enumerate(frame["fighters"]):
                require(fighter["index"] == index, "Fighter index mismatch")
                require(len(fighter["state"]) == len(schema["state_columns"])
                        and len(fighter["flags"]) == len(schema["flag_columns"]),
                        "State/flag column mismatch")
                for value in fighter["state"]:
                    finite(value)
                require(all(isinstance(flag, bool) for flag in fighter["flags"]), "Invalid flags")
                require(isinstance(fighter["body_initialized"], bool), "Invalid body flag")
                if line_count > 1:
                    require(fighter["body_initialized"], "Missing body after original step")
                    if not hit_indices:
                        update_metrics(fighters[index], fighter, frame, schema["state_columns"])
    actual_sha = digest.hexdigest()
    require(actual_sha == descriptor["sha256"].lower(), "Sidecar SHA mismatch")
    require(byte_count == descriptor["bytes"] == path.stat().st_size, "Sidecar size mismatch")
    require(line_count == descriptor["frames"] == descriptor["last_line"]
            and descriptor["first_line"] == 1, "Sidecar line count mismatch")
    require(post_steps == descriptor["post_steps_recorded"] and
            post_steps <= descriptor["post_step_limit"], "Sidecar step count mismatch")
    require(hit_frames == 1, "Missing first-hit boundary frame")
    for fighter in fighters:
        require(fighter["prehit_initialized_ticks"] > 0, "No measurable pre-hit body samples")
        del fighter["_run_ticks"], fighter["_run_start"]
    return {"identity": identity, "first_hit_time": hit_time,
            "sidecar": {"file": str(path), "sha256": actual_sha, "bytes": byte_count,
                        "frames": line_count, "post_steps": post_steps, "integrity_passed": True},
            "fighters": fighters}


def audit_report(path):
    path = path.resolve(strict=True)
    require(path.stat().st_size <= MAX_REPORT_BYTES, "Report exceeds memory bound")
    raw = path.read_bytes()
    report_sha = hashlib.sha256(raw).hexdigest()
    report = json.loads(raw)
    del raw
    require(report["complete"] is True and report["passed"] is True, "Report not complete/passed")
    require(0 < len(report["rows"]) <= 4, "Unexpected row count")
    schema = report["support_observer122"]
    require(len(schema["state_columns"]) == len(set(schema["state_columns"])), "Duplicate state column")
    rows = [audit_row(path, row, index, schema) for index, row in enumerate(report["rows"], 1)]
    require(len({row["sidecar"]["file"] for row in rows}) == len(rows), "Repeated sidecar path")
    return {"report": str(path), "report_sha256": report_sha,
            "source_sha256": report["source_sha256"], "observer": schema,
            "integrity_passed": True, "rows": rows}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--reports", nargs="+", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    require(not args.output.exists(), "Refusing to overwrite existing output")
    require(args.output.parent.is_dir(), "Output directory must already exist")
    require(len(args.reports) == len({path.resolve() for path in args.reports}), "Duplicate report input")
    result = {"schema": "experience122_support_metrics_v1", "integrity_passed": True,
        "acceptance_status": "not_assessed", "summarizer_sha256": sha_file(Path(__file__)),
        "definitions": {
            "prehit": "Initialized post-step samples strictly before the first natural hit; hit tick excluded.",
            "torso_error": "Wrapped angle(body.down) minus angle(desired.torso_down), in radians.",
            "pelvis_error": "Wrapped angle(body.hip_down) minus pi/2 minus support.pelvis_angle_target.",
            "no_saddle": "No saddle in support_contacts_in_tick, which accumulates across all substeps/sweeps; not terminal contact, airborne time, or absence of stirrup/rein support.",
            "interval": "Consecutive sampled ticks; sampled_seconds=ticks/120, endpoints are sample times.",
            "limits": "Maximum errors and last values are descriptive observations, not new acceptance thresholds. No averages, force/energy inference, engine run, visual or gameplay acceptance."},
        "reports": [], "errors": []}
    for path in args.reports:
        try:
            result["reports"].append(audit_report(path))
        except (ValueError, KeyError, TypeError, IndexError, OSError, StopIteration) as error:
            result["integrity_passed"] = False
            result["errors"].append({"report": str(path), "error": str(error)})
    with args.output.open("x", encoding="utf-8", newline="\n") as stream:
        json.dump(result, stream, ensure_ascii=False, indent=2, allow_nan=False)
        stream.write("\n")
    print(json.dumps({"output": str(args.output.resolve()), "integrity_passed": result["integrity_passed"],
                      "reports": len(result["reports"]), "errors": result["errors"]}))
    return 0 if result["integrity_passed"] else 1


if __name__ == "__main__":
    sys.exit(main())
