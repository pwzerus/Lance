"""Read seven named C0 batches and the one frozen E1 audit; never run an engine.

One bounded JSON report is loaded at a time. Only compact physical-pair records
survive each batch. No historical log-directory discovery, winner substitution,
new fairness threshold, report rewriting or GPU/human acceptance claim.
"""
from __future__ import annotations

import argparse
import collections
import hashlib
import json
import math
from pathlib import Path
import re
import statistics
import sys

BATCHES = [(122000 + i * 8, 8 if i < 6 else 2) for i in range(7)]
SEEDS = set(range(122000, 122050))
BASE_COMMIT = "5db5ef00cf7c32bfa369a032af411f8015e996e8"
DRIVER = "res://tests/test_experience123_counter.gd"
DRIVER_SHA = "0a97a8bd2bee0d569a7605a84b89f9d0fbb99450433dfd41f8f4719c2811ea43"
OLD_AUDIT_SHA = "fd43a0895b9d2e99f58f6f9f7cfacf4a1ccd414822a99e376d2e27e867bbc17c"
OLD_PLAN_SHA = "f58c4a41acb23efa4100cd0f44d85a2af704f2255510b4faaa0fcb88bf5f89ee"
PINS = {
    DRIVER: DRIVER_SHA,
    "res://tests/test_strategy122.gd": "45e0f44657b2aadedde7de774d60196649a22e7a736f2c726f5344bb236bebab",
    "res://scripts/core/joust_match.gd": "7dd68893511cdd4972c602b31ef31d52d0dd84205578d92d24218476e2e90e99",
    "res://scripts/core/mounted_body115.gd": "7b0b513486fc1b47886d115de5ffb510905eac04c59e8084f148cf6d1cf0e200",
    "res://scripts/visual/rider_body114.gd": "ec13cc7da4603ba62715e8c0ae027059b883e379f234b340eabcbdc9e974d223",
}
CONTROLS = {
    "mode": "war", "reference_policy": "sustained", "lean": 0.0,
    "cadence": .30, "observation_delay": .25, "after_contact": "hold",
    "held_world_height": True, "first_pass_screen": True,
    "kit_selection": "balanced", "target_selection": "balanced",
    "guard_mode": "adaptive", "phase_pairs": "alternating",
    "max_seconds": 90.0, "switch_gap": 1500.0, "trials_per_seed_per_strategy": 2,
}
ROLE_KEYS = {"trial", "reference", "trial_attack", "trial_defender"}
PAIR_FIELDS = ("seed", "phase_swapped", "strategy", "target", "kit",
               "aim_error_pixels", "command_start_offset", "full_match_complete")
FINAL_FIELDS = ("hp", "shield", "arm", "stamina", "support", "dead", "ko",
                "unseated", "unconscious", "broken", "durability")


def sha(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as source:
        for chunk in iter(lambda: source.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def read_json(path: Path, maximum: int = 8 * 1024 * 1024):
    if path.stat().st_size > maximum:
        raise ValueError(f"JSON exceeds bounded read size: {path}")
    return json.loads(path.read_text(encoding="utf-8"),
                      parse_constant=lambda value: (_ for _ in ()).throw(ValueError(value)))


def read_log(path: Path) -> str:
    if path.stat().st_size > 1024 * 1024:
        raise ValueError(f"Log exceeds bounded read size: {path}")
    return path.read_text(encoding="utf-8")


def resource_path(workspace: Path, resource: str) -> Path:
    if not resource.startswith("res://"):
        raise ValueError(f"Non-repository source: {resource}")
    base = (workspace / "game").resolve()
    path = (base / resource[6:]).resolve()
    path.relative_to(base)
    return path


def absolute_events(row: dict) -> list:
    return [{k: v for k, v in event.items() if k not in ROLE_KEYS}
            for event in row["events"]]


def historic_hits(row: dict) -> list:
    hits = sorted([hit for role in ("trial", "reference")
                   for hit in row["roles"][role]["hits"]], key=lambda hit: hit["event_index"])
    if len({hit["event_index"] for hit in hits}) != len(hits):
        raise ValueError("Duplicate historic hit event index")
    return [{k: v for k, v in hit["event"].items() if k not in ROLE_KEYS} for hit in hits]


def compact(row: dict, old: bool = False) -> dict:
    result = row["raw_result" if old else "result"]
    winner = int(result["winner"]) if row["full_match_complete"] else -2
    if winner not in (-2, -1, 0, 1):
        raise ValueError("Invalid natural absolute winner")
    hits = historic_hits(row) if old else [event for event in row["events"] if event.get("type") == "hit"]
    if len(hits) > 16:
        raise ValueError("First-pass hit count exceeds compact evidence budget")
    sides = []
    for side, role in enumerate(("trial", "reference")):
        final = row["roles"][role]["final"] if old else row[role]
        selected = []
        for event in hits:
            if int(event["attacker"]) != side:
                continue
            selected.append({
                "emission_time": event["simulation_time"], "zone": event["zone"],
                "shield_region": event.get("shield_region", ""), "glanced": event.get("glanced", False),
                "impulse": event.get("impulse", 0.0), "speed": event.get("speed", 0.0),
                "hp_loss": max(0.0, event["defender_hp_before"] - event["defender_hp_after"]),
                "shield_loss": max(0.0, event.get("shield_before", 0.0) - event.get("shield_after", 0.0)),
                "combat_elevation": event.get("combat_elevation", None),
                "shaft_alignment": event.get("shaft_alignment", None),
                "angle_factor": event.get("angle_factor", None), "position_factor": event.get("position_factor", None),
                "impulse_ratio": event.get("impulse_ratio", None),
                "attacker_speed": event.get("attacker_speed", None), "defender_speed": event.get("defender_speed", None),
                "defender_dead": event.get("dead", False), "defender_ko": event.get("ko", False),
                "defender_unseated_at_hit": event.get("unseated", False),
            })
        sides.append({"hits": selected, "first_hit": selected[0] if selected else None,
                      "final": {key: final[key] for key in FINAL_FIELDS}})
    first0, first1 = (entry["first_hit"] for entry in sides)
    delta = first0["emission_time"] - first1["emission_time"] if first0 and first1 else None
    order = ("same_emission_tick" if delta == 0 else "side0_first" if delta < 0 else "side1_first") if delta is not None else (
        "side0_only" if first0 else "side1_only" if first1 else "neither")
    return {"seed": int(row["seed"]), "requested_target": row["target"], "kit": row["kit"],
            "phase_swapped": row["phase_swapped"], "aim_error_pixels": row["aim_error_pixels"],
            "command_start_offset": row["command_start_offset"], "absolute_winner": winner,
            "full_match_complete": row["full_match_complete"], "first_hit_order": order,
            "first_side0_minus_side1_ms": None if delta is None else delta * 1000.0, "sides": sides}


def distribution(values: list) -> dict:
    if not values:
        return {"count": 0, "min": None, "median": None, "mean": None, "max": None}
    if not all(isinstance(value, (int, float)) and math.isfinite(value) for value in values):
        raise ValueError("Non-finite numeric evidence")
    return {"count": len(values), "min": min(values), "median": statistics.median(values),
            "mean": statistics.fmean(values), "max": max(values)}


def summarize(pairs: list) -> dict:
    outcomes = collections.Counter(pair["absolute_winner"] for pair in pairs)
    result = {"physical_configs": len(pairs), "side0_wins": outcomes[0], "side1_wins": outcomes[1],
              "draws": outcomes[-1], "undecided": outcomes[-2],
              "first_hit_order": dict(collections.Counter(pair["first_hit_order"] for pair in pairs)),
              "first_side0_minus_side1_ms": distribution([pair["first_side0_minus_side1_ms"] for pair in pairs
                                                          if pair["first_side0_minus_side1_ms"] is not None]), "sides": []}
    for side in (0, 1):
        records = [pair["sides"][side] for pair in pairs]
        hits = [hit for record in records for hit in record["hits"]]
        result["sides"].append({
            "absolute_side": side, "no_hit_configs": sum(not record["hits"] for record in records),
            "recorded_hits": len(hits), "actual_zones": dict(collections.Counter(hit["zone"] for hit in hits)),
            "first_actual_zones": dict(collections.Counter(record["first_hit"]["zone"] for record in records if record["first_hit"])),
            "shield_regions": dict(collections.Counter(hit["shield_region"] for hit in hits if hit["zone"] == "shield")),
            "glances": sum(bool(hit["glanced"]) for hit in hits),
            "non_glancing_hits": sum(not hit["glanced"] for hit in hits),
            "impulse": distribution([hit["impulse"] for hit in hits]),
            "head_impulse": distribution([hit["impulse"] for hit in hits if hit["zone"] == "head"]),
            "contact_speed": distribution([hit["speed"] for hit in hits]),
            "damage_inflicted": sum(hit["hp_loss"] for hit in hits),
            "shield_loss_inflicted": sum(hit["shield_loss"] for hit in hits),
            "final_flags": {key: sum(bool(record["final"][key]) for record in records)
                            for key in ("dead", "ko", "unseated", "unconscious", "broken")},
        })
    return result


class Audit:
    def __init__(self, workspace: Path):
        self.workspace = workspace
        self.logs = workspace / "docs/development/logs"
        self.blockers: list[str] = []
        self.notes: list[str] = []
        self.sources: dict = {}
        self.batches: list[dict] = []
        self.new: dict[int, dict] = {}
        self.row_count = 0

    def check(self, condition, message: str):
        if not condition and message not in self.blockers and len(self.blockers) < 256:
            self.blockers.append(message)

    def batch(self, index: int, first: int, count: int):
        directory = self.logs / f"phys115-experience123-counter-c0-{index:02d}"
        label = directory.name
        report = read_json(directory / "report.json")
        receipt = read_json(directory / "receipt.json", 1024 * 1024)
        target = read_json(directory / "target.json", 1024 * 1024)
        engine = read_log(directory / "engine.log")
        memory = read_log(directory / "memory.log")
        # Root used a stricter 300s watchdog for the final two-pair batch.
        # Natural protocol/max-seconds and all completed rows are unchanged;
        # require this exact recorded budget, never accept a timeout/retry.
        expected_timeout = 300 if index == 7 else 600
        self.check(report.get("complete") is True and report.get("passed") is True and report.get("failures") == [], f"{label}: incomplete/failed report")
        self.check(receipt.get("exit_code") == 0 and receipt.get("guardian_exit_zero") is True and receipt.get("unexpected_engine_error") is False, f"{label}: failed guardian/engine receipt")
        self.check(receipt.get("timeout_seconds") == expected_timeout and target.get("timeout_seconds") == expected_timeout and receipt.get("cache_warning_count") == 0, f"{label}: unexpected receipt budget/cache state")
        receipt_reports = receipt.get("reports", [])
        self.check(len(receipt_reports) == 1 and Path(receipt_reports[0].get("path", "").replace("\\", "/")).resolve() == (directory / "report.json").resolve() and receipt_reports[0].get("passed") is True, f"{label}: receipt refers to a different/failed report")
        self.check("jobMiB=512" in memory and "reserveMiB=500" in memory and f"timeoutSeconds={expected_timeout}" in memory and "EXIT code=0" in memory and "STOP " not in memory, f"{label}: missing protected completion")
        if index == 7:
            self.notes.append("Final two-pair batch used a stricter 300s watchdog; it exited normally in 23.6s with the unchanged natural simulation protocol.")
        pid = re.search(r"^START .*? pid=(\d+) ", memory)
        self.check(pid is not None and int(pid.group(1)) == receipt.get("engine_pid"), f"{label}: guardian/receipt process identity mismatch")
        self.check("ERROR:" not in engine and "SCRIPT ERROR" not in engine, f"{label}: engine errors")
        self.check(target.get("target") == "source" and target.get("budget") == "small", f"{label}: wrong source/budget")
        if "GPU on an isolated desktop" in target.get("scope", ""):
            self.notes.append(f"{label}: wrapper scope has generic GPU wording; this report is rule simulation, not visual evidence")
        chain = target.get("external_driver_chain", [])
        self.check(len(chain) == 1 and chain[0].get("sha256", "").lower() == DRIVER_SHA, f"{label}: unexpected external driver")
        self.check(len(chain) == 1 and Path(chain[0].get("path", "").replace("\\", "/")).resolve() == resource_path(self.workspace, DRIVER), f"{label}: different driver path")
        for key, value in CONTROLS.items():
            self.check(report.get(key) == value, f"{label}: protocol changed: {key}")
        self.check(report.get("strategies") == ["sustained"], f"{label}: strategy mismatch")
        self.check((report.get("first_seed"), report.get("seed_count"), report.get("planned_trials")) == (first, count, count * 2), f"{label}: wrong batch range")
        provenance = report["replication123"]
        self.check(provenance.get("protocol") == "experience123_e1_sustained_replication_v1" and provenance.get("baseline_commit") == BASE_COMMIT, f"{label}: wrong provenance")
        sources = report["source_sha256"]
        self.check(sources == report.get("source_sha256_after"), f"{label}: sources changed during run")
        if not self.sources:
            self.sources = sources
        self.check(sources == self.sources, f"{label}: different source set across batches")
        for key, value in PINS.items():
            self.check(sources.get(key) == value, f"{label}: frozen source mismatch: {key}")
        self.check(target.get("project_settings_sha256", "").lower() == sources.get("res://project.godot"), f"{label}: wrapper project source mismatch")
        for item in target.get("source_fingerprints", []):
            resource = "res://" + item["path"].replace("\\", "/").removeprefix("game/")
            expected_source = sources.get(resource)
            if expected_source is None:
                expected_source = sha(resource_path(self.workspace, resource))
            self.check(item["sha256"].lower() == expected_source, f"{label}: wrapper source mismatch: {resource}")
        rows = report["rows"]
        self.row_count += len(rows)
        self.check(len(rows) == count * 2, f"{label}: wrong row count")
        checks = report["same_policy_checks"]
        self.check(len(checks) == count and all(check.get("passed") is True and check.get("absolute_events_equal") is True and check.get("raw_result_equal") is True for check in checks), f"{label}: original identity gate incomplete/failed")
        self.check({int(check["seed"]) for check in checks} == set(range(first, first + count)), f"{label}: original identity gate seed coverage differs")
        grouped = collections.defaultdict(dict)
        for row in rows:
            seed, side = int(row["seed"]), int(row["side"])
            self.check(side in (0, 1) and side not in grouped[seed], f"{label}: duplicate/invalid role")
            grouped[seed][side] = row
            self.check(row["complete"] is True and row["complete_pass"] is True and row["timeout"] is False, f"{label}: unfinished natural pass {seed}/{side}")
            self.check(row["strategy"] == "sustained" and row["target"] == ("head", "body", "shield")[seed % 3] and row["kit"] == ("light" if seed % 6 < 3 else "heavy") and row["phase_swapped"] == (seed % 2 == 1), f"{label}: seed mapping changed {seed}/{side}")
        self.check(set(grouped) == set(range(first, first + count)), f"{label}: missing/extra seeds")
        local = []
        for seed, pair in sorted(grouped.items()):
            if set(pair) != {0, 1}:
                self.check(False, f"{label}: unpaired seed {seed}")
                continue
            left, right = pair[0], pair[1]
            self.check(left["result"] == right["result"] and absolute_events(left) == absolute_events(right), f"{label}: absolute events/results not identical {seed}")
            for key in PAIR_FIELDS + ("initial_phases", "complete", "complete_pass", "timeout"):
                self.check(left[key] == right[key], f"{label}: pair field mismatch {seed}/{key}")
            self.check(left["trial"] == right["reference"] and left["reference"] == right["trial"], f"{label}: physical final states differ by role {seed}")
            record = compact(left)
            self.check(seed not in self.new, f"Duplicate physical seed across batches: {seed}")
            self.new[seed] = record
            local.append(record)
        recomputed = summarize(local)
        stored = report["absolute_fairness123"]
        self.check(stored["completed_physical_pairs"] == count and not stored["pending_seeds"], f"{label}: incomplete stored summary")
        for key in ("physical_configs", "side0_wins", "side1_wins", "draws", "undecided"):
            self.check(stored["absolute_outcomes"][key] == recomputed[key], f"{label}: absolute outcome summary mismatch {key}")
        for side in (0, 1):
            actual = recomputed["sides"][side]
            stated = stored["contacts_by_absolute_side"][side]
            for new_key, old_key in (("recorded_hits", "recorded_hits"), ("no_hit_configs", "no_hit_configs"), ("glances", "glances"), ("actual_zones", "actual_zones"), ("shield_regions", "shield_regions")):
                self.check(actual[new_key] == stated[old_key], f"{label}: contact summary mismatch {side}/{new_key}")
        order = recomputed["first_hit_order"]
        original_order = {"side0_first": order.get("side0_first", 0) + order.get("side0_only", 0),
                          "side1_first": order.get("side1_first", 0) + order.get("side1_only", 0),
                          "same_emission_tick": order.get("same_emission_tick", 0), "neither": order.get("neither", 0)}
        self.check(stored["first_hit_order"] == original_order, f"{label}: first actual hit order summary differs")
        self.batches.append({"directory": label, "first_seed": first, "pairs": len(local), "role_records": len(rows),
                             "artifact_sha256": {name: sha(directory / name) for name in ("report.json", "receipt.json", "target.json", "engine.log", "memory.log")},
                             "source_revision": target.get("source_revision"), "source_count": len(sources),
                             "wall_seconds": report["wall_seconds"], "engine_warnings": engine.count("WARNING:"),
                             "absolute_outcomes": {key: recomputed[key] for key in ("side0_wins", "side1_wins", "draws", "undecided")}})

    def historic(self) -> tuple[dict, list]:
        audit_path = self.logs / "experience122-throttle-e1-audit.json"
        plan_path = self.logs / "experience122-formal-plan-e1.json"
        self.check(sha(audit_path) == OLD_AUDIT_SHA and sha(plan_path) == OLD_PLAN_SHA, "Frozen E1 audit/plan SHA mismatch")
        old = read_json(audit_path)
        plan = read_json(plan_path)
        self.check(old.get("passed") is True and old.get("status") == "evidence_complete" and not old.get("blockers") and old.get("included_trials") == 400, "Historic E1 audit is not complete")
        self.check(old.get("fixed_controls") == CONTROLS, "Historic E1 protocol differs")
        self.check(plan["driver_sha256"]["game/tests/test_strategy122.gd"].lower() == PINS["res://tests/test_strategy122.gd"], "Historic simulation driver differs")
        grouped = collections.defaultdict(dict)
        for row in old["trial_ledger"]:
            if row["strategy"] != "sustained":
                continue
            seed, side = int(row["seed"]), int(row["side"])
            self.check(side in (0, 1) and side not in grouped[seed], "Duplicate historic sustained role")
            grouped[seed][side] = row
        self.check(set(grouped) == SEEDS and all(set(pair) == {0, 1} for pair in grouped.values()), "Historic sustained coverage is not 50 pairs/100 rows")
        result = {}
        for seed, pair in sorted(grouped.items()):
            if set(pair) != {0, 1}:
                continue
            left, right = pair[0], pair[1]
            for key in PAIR_FIELDS:
                self.check(left[key] == right[key], f"Historic role pair mismatch {seed}/{key}")
            self.check(left["raw_result"] == right["raw_result"] and historic_hits(left) == historic_hits(right), f"Historic absolute hit/result mismatch {seed}")
            result[seed] = compact(left, old=True)
        changes = []
        for item in plan["source_fingerprints"]:
            resource = "res://" + item["path"].replace("\\", "/").removeprefix("game/")
            if resource in self.sources and item["sha256"].lower() != self.sources[resource]:
                changes.append({"path": resource, "e1_sha256": item["sha256"].lower(), "current_sha256": self.sources[resource]})
        self.check({item["path"] for item in changes} == {"res://scripts/core/joust_match.gd", "res://scripts/visual/rider_body114.gd"}, "E1 comparison differs beyond registered Y Body and C0 Model")
        return result, changes

    def run(self) -> dict:
        for index, (first, count) in enumerate(BATCHES, 1):
            try:
                self.batch(index, first, count)
            except (OSError, ValueError, KeyError, TypeError, IndexError) as error:
                self.check(False, f"Batch {index:02d}: {type(error).__name__}: {error}")
        self.check(set(self.new) == SEEDS and self.row_count == 100 and len(self.batches) == 7, "Need exactly seven complete batches, 50 unique seeds and 100 role records")
        for resource, expected in self.sources.items():
            try:
                self.check(sha(resource_path(self.workspace, resource)) == expected, f"Current source differs from completed run: {resource}")
            except (OSError, ValueError) as error:
                self.check(False, f"Source read: {error}")
        old, changes = {}, []
        try:
            old, changes = self.historic()
        except (OSError, ValueError, KeyError, TypeError, IndexError) as error:
            self.check(False, f"Historic audit: {type(error).__name__}: {error}")
        matched = []
        for seed in sorted(set(old) & set(self.new)):
            before, after = old[seed], self.new[seed]
            for key in ("requested_target", "kit", "phase_swapped", "aim_error_pixels", "command_start_offset"):
                self.check(before[key] == after[key], f"E1/new matched fixture differs {seed}/{key}")
            matched.append({"seed": seed, "before_e1": before, "current_y_c0": after,
                            "outcome_changed": before["absolute_winner"] != after["absolute_winner"],
                            "first_order_changed": before["first_hit_order"] != after["first_hit_order"]})
        self.check(len(matched) == 50, "Historic comparison needs 50 matched seeds")
        versions = {}
        for name, pairs in (("e1", list(old.values())), ("current_y_c0", list(self.new.values()))):
            versions[name] = {"overall": summarize(pairs),
                              "by_requested_target": {target: summarize([pair for pair in pairs if pair["requested_target"] == target]) for target in ("head", "body", "shield")},
                              "by_armour": {kit: summarize([pair for pair in pairs if pair["kit"] == kit]) for kit in ("light", "heavy")},
                              "by_gait": {str(swapped): summarize([pair for pair in pairs if pair["phase_swapped"] == swapped]) for swapped in (False, True)}}
        return {"schema": "experience123_counter_audit_v1", "passed": not self.blockers,
                "status": "evidence_complete" if not self.blockers else "blocked_or_incomplete", "blockers": self.blockers,
                "auditor_sha256": sha(Path(__file__)), "registered_unique_pairs": 50, "registered_role_rows": 100,
                "included_unique_pairs": len(self.new), "included_role_rows": self.row_count, "batches": self.batches,
                "source_sha256": self.sources, "current_sources_checked": True, "versions": versions,
                "outcome_transitions": dict(collections.Counter(f"{row['before_e1']['absolute_winner']}->{row['current_y_c0']['absolute_winner']}" for row in matched)),
                "changed_outcome_seeds": [row["seed"] for row in matched if row["outcome_changed"]],
                "historical_evidence": {"audit": "experience122-throttle-e1-audit.json", "audit_sha256": OLD_AUDIT_SHA,
                                        "plan": "experience122-formal-plan-e1.json", "plan_sha256": OLD_PLAN_SHA,
                                        "read_contract": "Only these two frozen historical files; no historical run directories discovered or loaded"},
                "source_changes_vs_e1": changes, "matched_pairs": matched, "metadata_notes": self.notes,
                "limits": ["Technical evidence gates only: no post-hoc fairness pass rate or human win-rate claim.",
                           "One unique seed is one physical configuration; its two role records are not two independent outcomes.",
                           "Y+C0 is the current composite version. Historical E1 comparison does not isolate C0 causality; source differences are listed.",
                           "Requested head/body/shield is separate from actual head/body/flank/shield and shield region. Body means chest centre.",
                           "First-hit time is event-emission time, not sub-tick geometric contact. Same emission tick does not establish simultaneous force.",
                           "Non-glancing does not mean lethal or independently define a heavy blow. Report impulse/HP/KO without inventing thresholds.",
                           "Head-line strength is described by actual zone, no-hit, glance, impulse and outcome per absolute side; it is not inferred from requested aim.",
                           "Natural first-pass undecided remains -2. No score-derived winner; no AI, GPU, sound or player-experience acceptance.",
                           "The six separate counterplay configurations and the other throttle policies remain outside this 50-pair replication."]}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--workspace", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    workspace = args.workspace.resolve()
    output = args.output.resolve()
    try:
        output.relative_to((workspace / "docs/development/logs").resolve())
    except ValueError:
        parser.error("output must stay within workspace/docs/development/logs")
    if output.exists() or not output.parent.is_dir():
        parser.error("output must be a new file in an existing directory")
    audit = Audit(workspace).run()
    with output.open("x", encoding="utf-8", newline="\n") as stream:
        json.dump(audit, stream, ensure_ascii=False, indent=2, allow_nan=False)
        stream.write("\n")
    current = audit["versions"]["current_y_c0"]["overall"]
    print(json.dumps({"passed": audit["passed"], "status": audit["status"], "pairs": audit["included_unique_pairs"],
                      "rows": audit["included_role_rows"], "outcomes": {key: current[key] for key in ("side0_wins", "side1_wins", "draws", "undecided")},
                      "blockers": audit["blockers"], "output": str(output)}, ensure_ascii=True))
    return 0 if audit["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
