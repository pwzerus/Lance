"""Audit explicitly named, completed C14 R2 E1 batches without running Godot.

Use --run once per directory and --plan for the frozen R2 plan. --partial permits
a valid subset, but never sets passed/full_matrix_passed for an incomplete 50.
Only one bounded report is retained at a time. Captured workspace paths are
mapped by full relative path, permitting relocation without changing evidence.
"""
from __future__ import annotations

import argparse
import collections
import hashlib
import importlib.util
import json
import math
from pathlib import Path
import re
import sys

HELPER_SHA = "450319bccd14d70c5fe19d0f1fa6f9ae19308eab3d706a6a7885962ddbe433ac"
PLAN_SHA = "01af96fbbf5208bd59d4b43c8a2d5084b6b2b6467fa5cae27e90ca2b89f831dd"
DRIVER = "res://tests/test_counter_legacy123.gd"
DRIVER_SHA = "5ac3ea05a1d7f67dcf89a3210499108b036de4cecba1d3a3788cb55c2ada8ceb"
BASELINE = "b3f27a865c3dcffc6a877f90af44257bfbc2e0f0"
PROTOCOL = "experience123_e1_sustained_replication_c14_legacy_v2"
SEEDS = set(range(122000, 122050))
RANGES = [(122000 + i * 8, 8 if i < 6 else 2) for i in range(7)]
ARTIFACTS = ("report.json", "receipt.json", "target.json", "engine.log", "memory.log")
PINS = {
    "res://tests/test_strategy122.gd": "45e0f44657b2aadedde7de774d60196649a22e7a736f2c726f5344bb236bebab",
    "res://scripts/core/joust_match.gd": "cc70a9dd37d7c4c2ab4d2c7237075d6390b27c6dd531e73cb36c2ebdbaaaf4c9",
    "res://scripts/core/mounted_body115.gd": "5a010fc69b611c5f9b0ba31560381ba3b8b78b5ea7c6baa48bbea84fd427c607",
    "res://scripts/visual/rider_body114.gd": "ff28432851b315168f2375782a578a7ee41e23d34b288f52dc08ebb903db1fac",
    "res://scripts/core/rider_rig115.gd": "3ab9dfc5b3a8da46b8e9f390a721833a703165a192a322c77226ee21eb2d82c6",
    "res://scripts/visual/fallen_rider.gd": "9ed80399ca34d43a439caa92842f577da426a2d5da48f81eb32e2535b6614be6",
}

# No pycache or other helper-side artifacts. The old auditor's CLI is never run.
sys.dont_write_bytecode = True
helper_path = Path(__file__).with_name("audit_counter123.py")
if helper_path.stat().st_size > 128 * 1024 or hashlib.sha256(helper_path.read_bytes()).hexdigest() != HELPER_SHA:
    raise SystemExit("Frozen pure helper changed; review before auditing")
spec = importlib.util.spec_from_file_location("counter123_frozen_helpers", helper_path)
core = importlib.util.module_from_spec(spec)
spec.loader.exec_module(core)


def require(condition, message):
    if not condition:
        raise ValueError(message)


def exact_int(value):
    return type(value) is int


def finite_tree(value):
    if isinstance(value, float):
        require(math.isfinite(value), "Non-finite numeric evidence")
    elif isinstance(value, dict):
        for item in value.values():
            finite_tree(item)
    elif isinstance(value, list):
        for item in value:
            finite_tree(item)


def unique_object(items):
    result = {}
    for key, value in items:
        require(key not in result, f"Duplicate JSON key: {key}")
        result[key] = value
    return result


def read_json(path, maximum=8 * 1024 * 1024):
    require(path.stat().st_size <= maximum, f"JSON exceeds bounded read size: {path}")
    result = json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=unique_object)
    finite_tree(result)  # Includes NaN, Infinity and overflow such as 1e999.
    return result


def recorded_path(value):
    require(isinstance(value, str), "Recorded path is not a string")
    path = value.replace("\\", "/")
    require(path.startswith("/") or re.match(r"^[A-Za-z]:/", path), "Recorded path is not absolute")
    require(not any(part in (".", "..") for part in path.split("/")), "Unnormalized recorded path")
    return path.casefold() if re.match(r"^[A-Za-z]:/", path) else path


def outcome_bins(pairs):
    result = core.summarize(pairs)
    return {key: result[key] for key in ("physical_configs", "side0_wins", "side1_wins", "draws", "undecided")} | {"timeouts": 0}


def wrapper_order(order):
    return {"side0_first": order.get("side0_first", 0) + order.get("side0_only", 0),
            "side1_first": order.get("side1_first", 0) + order.get("side1_only", 0),
            "same_emission_tick": order.get("same_emission_tick", 0), "neither": order.get("neither", 0)}


def first_hit(event):
    if not event:
        return {}
    return {key: event[key] for key in ("emission_time", "zone", "shield_region", "glanced", "impulse", "speed")}


class AuditC14:
    def __init__(self, workspace, plan, directories, partial=False):
        self.workspace = Path(workspace).resolve()
        self.plan_path = Path(plan).resolve()
        self.directories = [Path(path).resolve() for path in directories]
        self.partial = partial
        self.blockers = []
        self.notes = []
        self.pairs = {}
        self.batches = []
        self.seen_ranges = set()
        self.sources = {}
        self.plan = {}
        self.row_count = 0

    def source_gate(self):
        actual = {"res://project.godot", "res://tests/test_strategy122.gd", DRIVER}
        for folder in ("scripts", "data"):
            base = self.workspace / "game" / folder
            actual.update("res://" + path.relative_to(self.workspace / "game").as_posix()
                          for path in base.rglob("*") if path.is_file() and path.suffix in (".gd", ".json"))
        require(actual == set(self.sources) and len(actual) == 67, "Current source inventory differs from the frozen 67")
        for resource, expected in self.sources.items():
            path = core.resource_path(self.workspace, resource)
            require(core.sha(path) == expected, f"Current raw source differs: {resource}")
        for resource, expected in PINS.items():
            path = core.resource_path(self.workspace, resource)
            normalized = hashlib.sha256(path.read_bytes().replace(b"\r\n", b"\n")).hexdigest()
            require(normalized == expected, f"Frozen normalized source/factory differs: {resource}")

    def plan_gate(self):
        require(core.sha(self.plan_path) == PLAN_SHA, "R2 pre-registration plan SHA differs")
        self.plan = read_json(self.plan_path, 256 * 1024)
        plan = self.plan
        require(plan["schema"] == "experience123-e1-current-production-plan-v1" and plan["revision"] == 2, "Wrong plan revision")
        require(plan["entry"] == DRIVER and plan["entry_sha256"] == DRIVER_SHA, "Wrong R2 driver")
        require(plan["baseline"]["base_commit"] == BASELINE and plan["source_pins_normalized"] == PINS, "Frozen baseline/factory pins differ")
        require([(b["first_seed"], b["cases"]) for b in plan["batches"]] == RANGES, "Registered seven batch ranges differ")
        self.sources = plan["expected_runtime_source_sha256"]
        require(self.sources.get(DRIVER) == DRIVER_SHA, "Source inventory lacks R2 driver")
        require(1 <= len(self.directories) <= 7, "Supply one to seven completed run directories")
        require(len(set(self.directories)) == len(self.directories), "Duplicate supplied run directory")
        for directory in self.directories:
            directory.relative_to(self.workspace / "docs/development/logs")
        self.source_gate()

    def receipts(self, directory, report, receipt, target, engine, memory, batch):
        require(report.get("complete") is True and report.get("passed") is True and report.get("failures") == [], "Incomplete/failed report")
        require(receipt.get("exit_code") == 0 and receipt.get("guardian_exit_zero") is True and receipt.get("unexpected_engine_error") is False, "Failed engine/guardian receipt")
        require(receipt.get("timeout_seconds") == target.get("timeout_seconds") == 600, "Registered 600-second watchdog differs")
        require(receipt.get("cache_warning_count") == 0 and "ERROR:" not in engine and "SCRIPT ERROR" not in engine and "WARNING:" not in engine, "Engine error or unclassified warning")
        require(engine.startswith("Godot Engine v4.5.1.stable.official.f62fdbde1"), "Wrong engine version")
        require(target.get("target") == "source" and target.get("budget") == "small" and target.get("pck_sha256") is None, "Wrong source/budget target")
        require(target.get("long_qa122") is False and receipt.get("long_qa122") is False and target.get("required_run_seconds") == 0, "Unexpected long-QA mode")
        require(target.get("external_inputs") == [], "Unexpected external runtime input")
        require(re.fullmatch(r"[0-9a-f]{40}", target.get("source_revision", "")), "Actual source revision missing")
        chain = target.get("external_driver_chain", [])
        require(len(chain) == 1 and chain[0].get("sha256", "").lower() == DRIVER_SHA, "External driver SHA differs")
        captured_driver = recorded_path(chain[0]["path"])
        suffix = "/game/" + DRIVER.removeprefix("res://")
        require(captured_driver.endswith(suffix), "Different external driver resource")
        captured_root = captured_driver[:-len(suffix)]
        refs = receipt.get("reports", [])
        relative = directory.relative_to(self.workspace).as_posix()
        require(len(refs) == 1 and refs[0].get("passed") is True and refs[0].get("complete") in (None, True), "Receipt report gate differs")
        require(recorded_path(refs[0].get("path", "")) == recorded_path(captured_root + "/" + relative + "/report.json"), "Receipt points to a different report")
        # The wrapper leaves receipt.complete null; report.complete above is mandatory.
        expected_args = [arg for arg in batch["user_arguments"] if arg != "--test-profile" and not arg.startswith("--report=")]
        require(target.get("extra", "").split() == expected_args, "Wrapper arguments changed from registered E1 protocol")
        starts = re.findall(r"^START .*? pid=(\d+) .*?$", memory, re.M)
        require(len(starts) == 1 and exact_int(receipt.get("engine_pid")) and int(starts[0]) == receipt["engine_pid"] > 0, "Guardian/receipt process identity differs")
        start = next(line for line in memory.splitlines() if line.startswith("START "))
        for token in ("jobMiB=512", "reserveMiB=500", "timeoutSeconds=600", "longQa122=False", "requestedRunSeconds=0"):
            require(token in start.split(), f"Missing protected-start setting: {token}")
        require("STOP " not in memory and len(re.findall(r"^EXIT code=0 seconds=\d+(?:\.\d+)?$", memory, re.M)) == 1, "Protected normal exit absent")
        require(memory.splitlines()[-1].startswith("EXIT code=0 seconds="), "Guardian log lacks final normal exit")
        require(recorded_path(start.split("executable=", 1)[1].split(" reserveMiB=", 1)[0]) == recorded_path(target["executable"]), "Guardian executable differs from target")
        fingerprints = target.get("source_fingerprints", [])
        mapped = {}
        for item in fingerprints:
            path = item["path"].replace("\\", "/")
            require(path.startswith("game/") and ".." not in path.split("/"), "Invalid wrapper source path")
            resource = "res://" + path.removeprefix("game/")
            require(resource not in mapped, "Duplicate wrapper source fingerprint")
            mapped[resource] = item["sha256"].lower()
        wanted = {p: value for p, value in self.sources.items() if p.startswith(("res://scripts/", "res://data/"))}
        require(mapped == wanted and len(mapped) == 64, "Wrapper source fingerprints incomplete/different")
        require(target.get("project_settings_sha256", "").lower() == self.sources["res://project.godot"], "Wrapper project settings differ")
        if "GPU" in target.get("scope", ""):
            self.notes.append(f"{directory.name}: wrapper has generic GPU wording; this E1 run supplies rule-simulation evidence only.")

    def protocol(self, report, first, count):
        for key, value in core.CONTROLS.items():
            require(report.get(key) == value, f"Changed E1 protocol: {key}")
        require(report.get("strategies") == ["sustained"], "Wrong strategies")
        require(report.get("planned_trials") == count * 2, "Wrong planned role count")
        require(report.get("planned_phase_seed_counts") == [sum(s % 2 == 0 for s in range(first, first + count)), sum(s % 2 == 1 for s in range(first, first + count))], "Wrong phase counts")
        provenance = report["replication123"]
        expected = {"protocol": PROTOCOL, "baseline_commit": BASELINE, "source_pins_normalized": PINS,
                    "formal_model": "res://scripts/core/joust_match.gd", "formal_mounted": "res://scripts/core/mounted_body115.gd",
                    "formal_body": "res://scripts/visual/rider_body114.gd", "registered_first_seed": 122000,
                    "registered_last_seed": 122049, "registered_unique_pairs": 50, "batch_first_seed": first,
                    "batch_pairs": count, "max_batch_trials": 16}
        for key, value in expected.items():
            require(provenance.get(key) == value, f"Provenance/factory changed: {key}")
        require(report.get("source_sha256") == report.get("source_sha256_after") == self.sources, "Start/end/plan complete source dictionary differs")

    def rows(self, report, first, count, engine):
        rows = report["rows"]
        require(isinstance(rows, list) and len(rows) == count * 2, "Wrong role count")
        grouped = collections.defaultdict(dict)
        for row in rows:
            seed, side = row["seed"], row["side"]
            require(exact_int(seed) and seed in range(first, first + count) and exact_int(side) and side in (0, 1), "Invalid seed/role")
            require(side not in grouped[seed], f"Duplicate seed/role: {seed}/{side}")
            grouped[seed][side] = row
            require(row["complete"] is True and row["complete_pass"] is True and row["timeout"] is False and type(row["full_match_complete"]) is bool, f"Unfinished natural pass: {seed}/{side}")
            require(row["strategy"] == "sustained" and row["target"] == ("head", "body", "shield")[seed % 3] and row["kit"] == ("light" if seed % 6 < 3 else "heavy") and row["phase_swapped"] is (seed % 2 == 1), f"Seeded mapping changed: {seed}/{side}")
            for key, value in {"mode": "war", "guard_mode": "adaptive", "after_contact": "hold", "first_pass_screen": True, "phase_pairs": "alternating"}.items():
                require(row.get(key) == value, f"Row protocol differs: {seed}/{side}/{key}")
            require(-5 <= row["aim_error_pixels"] <= 5 and 0 <= row["command_start_offset"] <= .30, "Input perturbation outside original bounds")
            require(exact_int(row["ticks"]) and 0 < row["ticks"] <= 10800 and 0 < row["seconds"] <= 90.000001, "Simulation bounds differ")
            require(row["initial_phases"] == [{"pass": 1, "left": 1.1 if seed % 2 else 0.0, "right": 0.0 if seed % 2 else 1.1}], "Initial gait mapping differs")
            complete = row["full_match_complete"]
            winner = row["result"].get("winner") if complete else -2
            require(exact_int(winner) and winner in ((-1, 0, 1) if complete else (-2,)), "Invalid natural absolute winner")
            expected_winner = (-1 if winner == -1 else 0 if winner == side else 1) if complete else -2
            require(exact_int(row["winner"]) and row["winner"] == expected_winner, "Role winner differs from natural result")
            require(row["terminal_tail_seconds"] == (1.0 if complete else 0.0), "Natural terminal tail changed")
            for control in (row["trial_controller"], row["reference_controller"]):
                require(exact_int(control["count"]) and control["count"] > 0 and control["age_min"] + .000001 >= .25, "Delayed controller gate failed")
                require(exact_int(control["history_peak"]) and control["history_peak"] <= 33 and len(control["commands"]) <= 16, "Controller bounded-history gate failed")
                require(control["pass_resets"] == 1, "Controller pass reset differs")
                for command in control["commands"]:
                    require(command["at"] - command["observed_at"] + .000001 >= .25 and command["boost"] is True, "Controller command violates delayed sustained policy")
            for event in row["events"]:
                if event.get("type") == "hit":
                    require(exact_int(event["attacker"]) and event["attacker"] in (0, 1) and exact_int(event["defender"]) and event["defender"] == 1 - event["attacker"], "Invalid absolute hit participants")
                    require(event["zone"] in ("head", "body", "flank", "shield"), "Invalid actual hit zone")
        require(set(grouped) == set(range(first, first + count)), "Missing/extra batch seed")
        checks = report["same_policy_checks"]
        require(len(checks) == count and len({c["seed"] for c in checks}) == count, "Missing/duplicate original identity checks")
        by_seed = {c["seed"]: c for c in checks}
        local = []
        for seed, pair in sorted(grouped.items()):
            require(set(pair) == {0, 1}, f"Unpaired seed: {seed}")
            left, right = pair[0], pair[1]
            require(left["result"] == right["result"] and core.absolute_events(left) == core.absolute_events(right), f"Exact absolute event/result identity failed: {seed}")
            for key in core.PAIR_FIELDS + ("initial_phases", "complete", "complete_pass", "timeout", "ticks", "seconds", "terminal_tail_seconds"):
                require(left[key] == right[key], f"Exact pair field differs: {seed}/{key}")
            for left_key, right_key in (("trial", "reference"), ("reference", "trial"), ("trial_controller", "reference_controller"), ("reference_controller", "trial_controller")):
                require(left[left_key] == right[right_key], f"Exact swapped state/controller differs: {seed}/{left_key}")
            identity = {key: left[key] for key in ("seed", "phase_swapped", "strategy", "target", "kit", "mode")}
            identity.update(complete=True, raw_result_equal=True, absolute_events_equal=True,
                            left_event_count=len(left["events"]), right_event_count=len(right["events"]), first_event_mismatch=-1, passed=True)
            require(by_seed.get(seed) == identity, f"Original identity record differs: {seed}")
            require(seed not in self.pairs, f"Duplicate physical seed across batches: {seed}")
            local.append(core.compact(left))  # Only side0 maps trial/reference to absolute0/1.
        printed = re.findall(r"^STRATEGY122 war sustained (\d+) (\w+) (\w+) side=(\d) phase=(true|false) winner=(-?\d+) wall_s=([0-9.]+)$", engine, re.M)
        expected = [(str(r["seed"]), r["target"], r["kit"], str(r["side"]), str(r["phase_swapped"]).lower(), str(r["winner"])) for r in rows]
        require([item[:6] for item in printed] == expected, "Engine completion lines differ from role rows")
        return local, grouped

    def summary_gate(self, report, local, grouped):
        stored = report["absolute_fairness123"]
        require(stored["role_records"] == len(local) * 2 and stored["completed_physical_pairs"] == len(local) and stored["pending_seeds"] == [], "Stored summary coverage differs")
        require(stored["absolute_outcomes"] == outcome_bins(local), "Absolute outcome summary differs")
        for name, field in (("by_requested_target", "requested_target"), ("by_armour", "kit"), ("by_gait", "phase_swapped")):
            groups = collections.defaultdict(list)
            for pair in local:
                key = ("swapped" if pair[field] else "original") if field == "phase_swapped" else pair[field]
                groups[key].append(pair)
            require(stored[name] == {key: outcome_bins(values) for key, values in groups.items()}, f"Stored stratum differs: {name}")
        actual = core.summarize(local)
        require(stored["first_hit_order"] == wrapper_order(actual["first_hit_order"]), "First actual hit order differs")
        for side in (0, 1):
            a, b = actual["sides"][side], stored["contacts_by_absolute_side"][side]
            for key in ("recorded_hits", "no_hit_configs", "glances", "actual_zones", "shield_regions"):
                require(a[key] == b[key], f"Stored contact summary differs: {side}/{key}")
            require(a["non_glancing_hits"] == b["solid_hits"], "Solid-hit summary differs")
            require(b["first_hit_emit_times"] == [p["sides"][side]["first_hit"]["emission_time"] for p in local if p["sides"][side]["first_hit"]], "Stored first-hit times differ")
            # Serialized operands can sum differently from Godot's pre-serialization
            # total. ONLY these totals have the reviewed C2 1e-9 allowance. Every
            # paired result/event, winner, count and first-hit datum remains exact.
            for key in ("damage_inflicted", "shield_loss_inflicted"):
                require(math.isclose(a[key], b[key], rel_tol=0.0, abs_tol=1e-9), f"Serialized contact total differs: {side}/{key}")
        require(len(stored["pairs"]) == len(local), "Stored physical-pair count differs")
        for compact, stated in zip(local, stored["pairs"]):
            row = grouped[compact["seed"]][0]
            expected = {"seed": row["seed"], "requested_target": row["target"], "kit": row["kit"], "phase_swapped": row["phase_swapped"],
                        "same_policy_identity": True, "complete": row["complete"], "full_match_complete": row["full_match_complete"], "timeout": False,
                        "absolute_winner": compact["absolute_winner"], "natural_result": row["result"],
                        "first_actual_hits": [first_hit(s["first_hit"]) for s in compact["sides"]],
                        "first_hit_order": {"side0_only": "side0_first", "side1_only": "side1_first"}.get(compact["first_hit_order"], compact["first_hit_order"]),
                        "side0_final": row["trial"], "side1_final": row["reference"]}
            require(stated == expected, f"Stored pair differs from raw events/result: {compact['seed']}")
        return actual

    def batch(self, directory):
        before = {name: core.sha(directory / name) for name in ARTIFACTS}
        report = read_json(directory / "report.json")
        receipt = read_json(directory / "receipt.json", 1024 * 1024)
        target = read_json(directory / "target.json", 1024 * 1024)
        engine, memory = (core.read_log(directory / name) for name in ("engine.log", "memory.log"))
        first, count = report["first_seed"], report["seed_count"]
        require(exact_int(first) and exact_int(count) and (first, count) in RANGES, "Unregistered batch range")
        require((first, count) not in self.seen_ranges, "Duplicate supplied batch/seed range")
        self.seen_ranges.add((first, count))
        batch = self.plan["batches"][RANGES.index((first, count))]
        self.receipts(directory, report, receipt, target, engine, memory, batch)
        self.protocol(report, first, count)
        local, grouped = self.rows(report, first, count, engine)
        summary = self.summary_gate(report, local, grouped)
        require(before == {name: core.sha(directory / name) for name in ARTIFACTS}, "Evidence changed while reading batch")
        self.pairs.update((p["seed"], p) for p in local)
        self.row_count += len(report["rows"])
        self.batches.append({"directory": str(directory), "registered_batch": batch["batch"], "first_seed": first,
                             "included_evidence_passed": True, "pairs": len(local), "role_records": len(report["rows"]),
                             "artifact_sha256": before, "source_revision": target["source_revision"], "source_count": len(self.sources),
                             "wall_seconds": report["wall_seconds"], "guardian_seconds": receipt["guardian_seconds"], "summary": summary})

    def run(self):
        try:
            self.plan_gate()
        except (OSError, ValueError, KeyError, TypeError, RecursionError) as error:
            self.blockers.append(f"Plan/source: {type(error).__name__}: {error}")
        if not self.blockers:
            for directory in self.directories:
                try:
                    self.batch(directory)
                except (OSError, ValueError, KeyError, TypeError, IndexError, StopIteration, RecursionError) as error:
                    self.blockers.append(f"{directory.name}: {type(error).__name__}: {error}")
                    self.batches.append({"directory": str(directory), "included_evidence_passed": False})
            try:
                self.source_gate()
                require(core.sha(self.plan_path) == PLAN_SHA and core.sha(helper_path) == HELPER_SHA, "Plan/helper changed during audit")
            except (OSError, ValueError, KeyError, TypeError) as error:
                self.blockers.append(f"Final source integrity: {error}")
        missing = sorted(SEEDS - set(self.pairs))
        incomplete = bool(missing) or self.row_count != 100 or len(self.pairs) != 50
        if incomplete and not self.partial:
            self.blockers.append("Full audit requires exactly seven valid batches, 50 unique seeds and 100 roles; use --partial to audit an explicit subset")
        valid = not self.blockers
        full = valid and not incomplete
        values = [self.pairs[s] for s in sorted(self.pairs)]
        summary = {"overall": core.summarize(values),
                   "by_requested_target": {t: core.summarize([p for p in values if p["requested_target"] == t]) for t in ("head", "body", "shield")},
                   "by_armour": {k: core.summarize([p for p in values if p["kit"] == k]) for k in ("light", "heavy")},
                   "by_gait": {str(g): core.summarize([p for p in values if p["phase_swapped"] == g]) for g in (False, True)}}
        return {"schema": "experience123_counter_c14_r2_audit_v1", "passed": full,
                "included_evidence_passed": valid, "full_matrix_passed": full, "incomplete": incomplete,
                "partial_requested": self.partial, "status": "evidence_complete" if full else "partial_evidence_valid" if valid else "blocked_or_incomplete",
                "blockers": self.blockers, "notes": self.notes, "auditor_sha256": core.sha(Path(__file__)), "pure_helper_sha256": HELPER_SHA,
                "plan": {"path": str(self.plan_path), "sha256": PLAN_SHA}, "source_sha256": self.sources,
                "registered_unique_pairs": 50, "registered_role_rows": 100, "included_unique_pairs": len(values), "included_role_rows": self.row_count,
                "included_seeds": sorted(self.pairs), "missing_seeds": missing, "supplied_runs": [str(p) for p in self.directories],
                "batches": self.batches, "current_c14_r2": summary, "physical_pairs": values,
                "limits": ["Valid included evidence is not complete-matrix, fairness, fun or player-win-rate acceptance.",
                           "One seed is one physical configuration; identical policy role labels do not create two independent samples.",
                           "Only explicitly supplied completed runs are read. No directory discovery or historical winner comparison.",
                           "Complete literal result/event identity has zero tolerance. Only re-summed serialized damage/shield totals allow abs_tol=1e-9.",
                           "Sources, normalized factory pins, driver, protected receipts and raw events were audited; no engine was run here.",
                           "Target Git revisions may differ through docs commits; admission uses the same frozen 67 source hashes, not a misleading commit equality.",
                           "Original E1 pre-observation aim=-0.08, coupled target/armour/gait and delayed controllers remain unchanged.",
                           "Requested target differs from actual hit zone. First-hit order is emitted tick, not substep geometry.",
                           "Undecided remains -2; no score-derived wins, fairness threshold or missing-seed extrapolation.",
                           "Rule simulation only; no rendered, audio, OS-input or human acceptance. The headless E1 driver does not exercise Fallen rendering."]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--workspace", type=Path, required=True)
    parser.add_argument("--plan", type=Path, required=True)
    parser.add_argument("--run", action="append", type=Path, required=True, help="Explicit completed run directory; repeat at most seven times")
    parser.add_argument("--partial", action="store_true")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    workspace, output = args.workspace.resolve(), args.output.resolve()
    try:
        output.relative_to(workspace / "docs/development")
    except ValueError:
        parser.error("Output must remain in workspace/docs/development")
    if output.exists() or not output.parent.is_dir():
        parser.error("Output must be new in an existing directory")
    result = AuditC14(workspace, args.plan, args.run, args.partial).run()
    with output.open("x", encoding="utf-8", newline="\n") as stream:
        json.dump(result, stream, ensure_ascii=False, indent=2, allow_nan=False)
        stream.write("\n")
    overall = result["current_c14_r2"]["overall"]
    print(json.dumps({"included_evidence_passed": result["included_evidence_passed"], "full_matrix_passed": result["full_matrix_passed"],
                      "incomplete": result["incomplete"], "pairs": result["included_unique_pairs"], "missing_seeds": result["missing_seeds"],
                      "outcomes": {k: overall[k] for k in ("side0_wins", "side1_wins", "draws", "undecided")},
                      "blockers": result["blockers"], "output": str(output)}))
    return 0 if result["included_evidence_passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
