"""Audit the explicit EXPERIENCE122 throttle plan and its 25 protected batches.

python -B -S game/tests/summarize_experience122_throttle.py \
  --plan docs/development/logs/experience122-formal-plan.json \
  --output NEW_AUDIT.json BATCH_01 ... BATCH_25

Offline only. Four policies x 50 paired seeds x two sides = 400 trials.
The sustained identity control has 100 rows and 50 paired checks. No discovery,
engine execution, outcome filtering, save edits, or claim about human skill.
"""
from __future__ import annotations

import argparse
from collections import Counter, defaultdict
import hashlib
import json
import math
from pathlib import Path
import random
import re
import sys

import summarize_experience122_counterplay as common
import prepare_experience122_formal as plan_lock

EvidenceError = common.EvidenceError
ensure, same, number, integer, boolean = (common.ensure, common.same, common.number,
                                         common.integer, common.boolean)
read_file, normalized, hash_value = common.read_file, common.normalized, common.hash_value
POLICIES = ("cruise", "sustained", "late", "early_release")
TARGETS = ("head", "body", "shield")
SEEDS = tuple(range(122000, 122050))
OUTCOMES = common.OUTCOMES
FIXED = {"mode": "war", "reference_policy": "sustained", "lean": 0.0,
         "cadence": .30, "observation_delay": .25, "after_contact": "hold",
         "held_world_height": True, "first_pass_screen": True,
         "kit_selection": "balanced", "target_selection": "balanced",
         "guard_mode": "adaptive", "phase_pairs": "alternating",
         "max_seconds": 90.0, "switch_gap": 1500.0, "trials_per_seed_per_strategy": 2}
EXTRA_METRICS = ("draw_fraction", "trial_minimum_stamina", "reference_minimum_stamina",
                 "trial_maximum_speed", "reference_maximum_speed",
                 "shield_loss_inflicted", "shield_loss_suffered")
METRICS = common.METRIC_NAMES + EXTRA_METRICS


def expected_row(policy, seed, side):
    return {"seed": seed, "side": side, "phase_swapped": bool(seed % 2),
            "strategy": policy, "target": TARGETS[seed % 3],
            "kit": "light" if seed % 6 < 3 else "heavy"}


def row_key(row):
    return (row["strategy"], integer(row["seed"], "seed"), integer(row["side"], "side"))


def validate_revision(value):
    ensure(isinstance(value, str) and re.fullmatch(r"[0-9a-fA-F]{40}", value) is not None,
           "Explicit frozen revision must be a complete40-digit Git SHA")
    return value


def validate_manifest(plan):
    plan_lock.validate_plan(plan)
    ensure(plan.get("protocol") == "experience122_formal_plan_v1", "Unknown explicit plan")
    # The final display-only patch is committed before formal runs begin.
    # Refreezing its revision must not alter any policy/seed/expected row.
    # Every batch still has to match this explicit plan's revision and ALL
    # production, project and driver fingerprints in Auditor.add below.
    validate_revision(plan.get("source_revision"))
    ensure(plan.get("total_tasks") == 64 and plan.get("total_expected_rows") == 1000,
           "Formal plan totals changed")
    ensure(plan.get("throttle_expected_rows") == 400 and plan.get("maximum_rows_per_task") == 16,
           "Formal throttle sample size changed")
    tasks = [t for t in plan["tasks"] if t.get("kind") == "throttle"]
    ensure(len(tasks) == 25, "Expected exactly 25 throttle batches")
    all_keys, names = set(), set()
    for index, task in enumerate(tasks):
        name = task["name"]  # Full 64-task label/order/protocol checked above.
        ensure(name not in names, "Duplicate planned batch name")
        names.add(name)
        ensure(task["script"] == "test_strategy122.gd" and task["target"] == "source"
               and task["budget"] == "small" and task["report_only"] is True
               and task["timeout_seconds"] == 600, "Changed protected task contract")
        ensure(task["expected_row_count"] == 16 and task["expected_identity_checks"] == 2,
               "Incorrect per-task row/identity count")
        first = 122000 + 2 * index
        expected = {(p, s, side): expected_row(p, s, side)
                    for s in (first, first + 1) for p in POLICIES for side in (0, 1)}
        actual = {}
        for row in task["expected_rows"]:
            key = row_key(row)
            ensure(key not in actual and key not in all_keys, "Duplicate expected manifest row")
            actual[key] = row
            all_keys.add(key)
        ensure(same(actual, expected), "Manifest rows differ from preregistered seed/target/kit/phase design")
    ensure(len(all_keys) == 400, "Incomplete manifest matrix")
    return {t["name"]: t for t in tasks}


def validate_controller(controller, policy):
    ensure(integer(controller["count"], "controller count") > 0, "No delayed commands")
    ensure(number(controller["age_min"], "age_min") >= .25 - 1e-7, "Observation delay bypass")
    ensure(integer(controller["history_peak"], "history_peak") <= 33, "Unbounded observation queue")
    commands = controller["commands"]
    ensure(isinstance(commands, list) and 0 < len(commands) <= 16, "Invalid retained commands")
    previous = None
    for command in commands:
        at = number(command["at"], "command time")
        seen = number(command["observed_at"], "observation time")
        gap = number(command["gap"], "observed gap")
        ensure(at - seen >= .25 - 1e-7, "Live observation bypass")
        ensure(previous is None or at - previous >= .30 - 1e-7, "Input cadence bypass")
        previous = at
        wanted = {"cruise": False, "sustained": True,
                  "late": gap < 1500.0, "early_release": gap >= 1500.0}[policy]
        ensure(boolean(command["boost"], "boost") is wanted, "Throttle command disagrees with declared policy")
        ensure(integer(command["pass"], "command pass") == 1, "Multi-pass input in first-pass screen")
        number(command["height"], "height")
        ensure(0 <= number(command["guard"], "guard") <= 1, "Invalid shield command")
        boolean(command["contact_hold"], "contact_hold")


def validate_outcome(row, side):
    full = boolean(row["full_match_complete"], "full_match_complete")
    winner = integer(row["winner"], "winner")
    ensure(winner in OUTCOMES, "Unknown outcome")
    if full:
        absolute = integer(row["result"]["winner"], "absolute winner")
        ensure(absolute in (-1, 0, 1), "Invalid absolute outcome")
        ensure(winner == (-1 if absolute == -1 else (0 if absolute == side else 1)),
               "Raw and role result disagree")
    else:
        ensure(winner == -2 and row["result"] == {}, "Undecided pass converted into win/loss/draw")
    ensure(same(row["terminal_tail_seconds"], 1.0 if full else 0.0), "Terminal tail changed")
    return winner, full


def validate_row(row, expected, batch, report_hash):
    for key, value in expected.items():
        ensure(same(row.get(key), value), "Planned row mismatch: " + key)
    policy, seed, side = row_key(row)
    for key in ("mode", "after_contact", "first_pass_screen", "phase_pairs", "guard_mode"):
        ensure(same(row.get(key), FIXED[key]), "Row control mismatch: " + key)
    ensure(row.get("complete") is True and row.get("complete_pass") is True
           and row.get("timeout") is False, "Incomplete natural pass")
    winner, full = validate_outcome(row, side)
    seconds = number(row["seconds"], "seconds")
    ensure(0 < seconds <= 91.1 and abs(integer(row["ticks"], "ticks") / 120 - seconds) < .00001,
           "Simulation tick/time mismatch")
    ensure(-5 <= number(row["aim_error_pixels"], "aim error") <= 5, "Aim-error contract changed")
    ensure(0 <= number(row["command_start_offset"], "command offset") <= .30, "Command phase changed")
    phase = expected["phase_swapped"]
    ensure(same(row["initial_phases"], [{"pass": 1, "left": 1.1 if phase else 0.0,
                                       "right": 0.0 if phase else 1.1}]), "Initial physical phase changed")
    ensure(set(row["per_pass"]) == {"1"}, "Missing/extra pass ledger")
    passage = row["per_pass"]["1"]
    ensure(passage["complete_pass"] is True, "Incomplete ledger")
    roles = {}
    for role in ("trial", "reference"):
        validate_controller(row[role + "_controller"], policy if role == "trial" else "sustained")
        end = row[role]
        for key in ("hp", "shield", "durability", "support", "stamina", "arm", "speed", "stability"):
            number(end[key], role + "." + key)
        for flag in ("broken", "dead", "ko", "unseated", "unconscious"):
            boolean(end[flag], role + "." + flag)
        ensure(same(end, passage[role]["end"]), "Final/pass snapshot disagreement")
        roles[role] = {"final": end, "start": passage[role]["start"], "hits": []}
        for field in ("minimum_support", "minimum_stamina", "maximum_speed"):
            roles[role][field] = number(passage[role][field], field)
        number(row[role + "_boost_seconds"], "boost duration")
    events = row["events"]
    ensure(isinstance(events, list) and same(passage["event_indices"], list(range(len(events)))),
           "Missing/duplicate event ledger entries")
    previous = -1.0
    for index, event in enumerate(events):
        elapsed = number(event["simulation_time"], "event time")
        ensure(previous <= elapsed <= seconds + row["terminal_tail_seconds"] + 1e-7, "Event time/order mismatch")
        previous = elapsed
        event_pass = integer(event["pass_id"], "event pass") - (1 if event.get("phase") == "turn" else 0)
        ensure(event_pass == 1, "Non-first-pass event")
        if event["type"] != "hit":
            continue
        attacker, defender = integer(event["attacker"], "attacker"), integer(event["defender"], "defender")
        ensure(attacker in (0, 1) and defender == 1 - attacker, "Invalid contact actors")
        ensure(event["trial_attack"] is (attacker == side)
               and event["trial_defender"] is (defender == side), "Contact role mismatch")
        ensure(isinstance(event["zone"], str) and event["zone"], "Actual contact zone missing")
        ensure(isinstance(event["contact_geometry"], dict) and event["contact_geometry"].get("point"),
               "Actual sweep geometry missing")
        for key in ("glanced", "attaint", "broke", "shield_broke"):
            boolean(event[key], "contact." + key)
        for key in ("impulse", "speed", "defender_hp_before", "defender_hp_after", "shield_before", "shield_after"):
            number(event[key], "contact." + key)
        hp_loss = event["defender_hp_before"] - event["defender_hp_after"]
        shield_loss = event["shield_before"] - event["shield_after"]
        ensure(hp_loss >= -1e-7 and shield_loss >= -1e-7, "Contact increased health/shield")
        if event["zone"] == "shield":
            ensure(isinstance(event.get("shield_region"), str) and event["shield_region"], "Actual shield region missing")
        roles["trial" if attacker == side else "reference"]["hits"].append(
            {"event_index": index, "hp_loss": max(0.0, hp_loss), "shield_loss": max(0.0, shield_loss), "event": event})
    for decision in passage["body_decisions"]:
        index = integer(decision["event_index"], "body event index")
        ensure(0 <= index < len(events) and events[index]["type"] == "unseat"
               and events[index]["defender"] == decision["defender"], "Invalid body decision ledger")
    return {**expected, "batch": str(batch), "report_sha256": report_hash,
            "shield_fixture": "baseline", "outcome": OUTCOMES[winner], "winner": winner,
            "full_match_complete": full, "seconds": seconds, "ticks": row["ticks"],
            "aim_error_pixels": row["aim_error_pixels"], "command_start_offset": row["command_start_offset"],
            "roles": roles, "body_decisions": passage["body_decisions"], "raw_result": row["result"],
            "_absolute_events": [{k: v for k, v in e.items() if k not in
                                  ("trial", "reference", "trial_attack", "trial_defender")} for e in events]}


def validate_execution(target, receipt, report, engine, memory, directory):
    ensure(receipt.get("guardian_exit_zero") is True and same(receipt.get("exit_code"), 0)
           and receipt.get("unexpected_engine_error") is False, "Abnormal protected exit")
    ensure(report.get("passed") is True and report.get("complete") is True
           and report.get("failures") == [], "Failed/incomplete report")
    refs = [r for r in receipt.get("reports", []) if normalized(r.get("path")) == normalized(directory / "report.json")]
    ensure(len(refs) == 1 and refs[0].get("passed") is True, "Receipt lacks this completed report")
    warnings = sum(s.strip() == common.CACHE_WARNING for s in engine.splitlines())
    remaining = "\n".join(s for s in engine.splitlines() if s.strip() != common.CACHE_WARNING)
    ensure(not re.search(r"SCRIPT ERROR|(?:^|\n)\s*ERROR:|Parse Error|FATAL", remaining, re.I), "Unclassified engine error")
    ensure(integer(receipt["cache_warning_count"], "cache warnings") == warnings, "Warning receipt mismatch")
    starts = re.findall(r"^START .*?pid=(\d+)\b.*?jobMiB=(\d+)\b.*?reserveMiB=(\d+)\b.*?timeoutSeconds=(\d+)\b", memory, re.M)
    exits = re.findall(r"^EXIT code=(-?\d+) seconds=([0-9.]+)\s*$", memory, re.M)
    ensure(len(starts) == len(exits) == 1, "Ambiguous guardian start/exit")
    pid, limit, reserve, timeout = map(int, starts[0])
    ensure(pid == integer(receipt["engine_pid"], "pid") and limit > 0 and reserve >= 500, "Guardian budget/PID mismatch")
    ensure(timeout == target["timeout_seconds"] == receipt["timeout_seconds"] == 600, "Timeout contract changed")
    ensure(exits[0][0] == "0" and 0 < float(exits[0][1]) <= 603, "Guardian did not complete normally")
    ensure(not re.search(r"^.*(?:\bSTOP\b|\bTIMEOUT\b|QA_DESKTOP_CLOSED=False).*$", memory, re.M), "Guardian failure")
    return {"engine_pid": pid, "job_mib": limit, "reserve_mib": reserve,
            "guardian_seconds": float(exits[0][1]), "cache_warnings": warnings}


def metrics(row):
    result = common.metrics(row)
    result["draw_fraction"] = float(row["winner"] == -1)
    for role in ("trial", "reference"):
        for field in ("minimum_stamina", "maximum_speed"):
            result[role + "_" + field] = row["roles"][role][field]
    result["shield_loss_inflicted"] = sum(h["shield_loss"] for h in row["roles"]["trial"]["hits"])
    result["shield_loss_suffered"] = sum(h["shield_loss"] for h in row["roles"]["reference"]["hits"])
    return result


def intervals(clusters, label, replicates):
    groups = defaultdict(list)
    for seed, value in sorted(clusters.items()):
        expected = expected_row("sustained", seed, 0)
        groups[(expected["target"], expected["kit"], expected["phase_swapped"])].append(value)
    if not groups:
        return {"seed_clusters": 0, "intervals": {}}
    random_seed = int.from_bytes(hashlib.sha256(("throttle122/" + label).encode()).digest()[:8], "big")
    rng, draws = random.Random(random_seed), {name: [] for name in METRICS}
    for _ in range(replicates):
        total = {name: 0.0 for name in METRICS}
        for _, group in sorted(groups.items()):
            for _ in group:
                value = group[rng.randrange(len(group))]
                for name in METRICS:
                    total[name] += value[name]
        for name in METRICS:
            draws[name].append(total[name] / len(clusters))
    def percentile(values, probability):
        values = sorted(values)
        at = (len(values) - 1) * probability
        low = int(at)
        return values[low] + (values[min(low + 1, len(values) - 1)] - values[low]) * (at - low)
    return {"seed_clusters": len(clusters), "bootstrap_replicates": replicates,
            "deterministic_rng_seed": random_seed,
            "strata": {t + "/" + k + "/phase=" + str(int(p)): len(v) for (t, k, p), v in sorted(groups.items())},
            "scope": "Descriptive95% seed-cluster percentile intervals conditional on this coupled target/armour/phase design. Sides averaged within seed; not independent gear/phase effects or human win rates.",
            "intervals": {name: {"mean": common.mean([v[name] for v in clusters.values()]),
                                  "lower_95": percentile(draws[name], .025),
                                  "upper_95": percentile(draws[name], .975)} for name in METRICS}}


class Auditor:
    def __init__(self, plan_path, replicates=2000):
        self.plan_path, self.replicates = Path(plan_path).resolve(), replicates
        self.plan, self.plan_hash = read_file(self.plan_path, True)
        self.tasks = validate_manifest(self.plan)
        plan_lock.verify_audit_tools(self.plan)
        self.production = common.fingerprint_list(self.plan["source_fingerprints"])
        self.driver_hash = hash_value(self.plan["driver_sha256"]["game/tests/test_strategy122.gd"])
        self.blockers, self.batches, self.rows, self.kits = [], [], {}, None

    def add(self, directory):
        directory = Path(directory).resolve()
        batch = {"directory": str(directory), "included_trials": 0, "blockers": [], "artifact_sha256": {}}
        self.batches.append(batch)
        try:
            ensure(directory.name in self.tasks, "Directory not explicitly registered for this fresh matrix")
            task = self.tasks[directory.name]
            items = {}
            for name in ("target.json", "receipt.json", "report.json", "engine.log", "memory.log"):
                items[name], batch["artifact_sha256"][name] = read_file(directory / name, name.endswith(".json"))
            target, receipt, report = (items[k] for k in ("target.json", "receipt.json", "report.json"))
            ensure(target.get("target") == "source" and target.get("budget") == "small"
                   and target.get("source_revision") == self.plan["source_revision"]
                   and target.get("long_qa122") is False, "Changed target/protection/revision")
            ensure(target.get("extra") == task["extra"], "Arguments differ from explicit task")
            ensure(same(common.fingerprint_list(target["source_fingerprints"]), self.production), "Mixed production/data fingerprint")
            ensure(hash_value(target["project_settings_sha256"]) == hash_value(self.plan["project_settings_sha256"]), "Mixed project settings")
            drivers = common.fingerprint_list(target["external_driver_chain"])
            ensure(len(drivers) == 1 and next(iter(drivers)).endswith("/game/tests/test_strategy122.gd")
                   and next(iter(drivers.values())) == self.driver_hash, "Wrong driver fingerprint")
            for key, value in FIXED.items():
                ensure(same(report.get(key), value), "Report controls changed: " + key)
            ensure(same(report["strategies"], list(POLICIES)), "Policy list/order changed")
            expected = {row_key(r): r for r in task["expected_rows"]}
            seeds = sorted({k[1] for k in expected})
            ensure(report["first_seed"] == seeds[0] and report["seed_count"] == len(seeds)
                   and report["planned_trials"] == len(expected) == 16
                   and same(report["planned_phase_seed_counts"], [1, 1]), "Batch sample plan mismatch")
            for kit in ("light", "heavy"):
                expected_gear = {"armor": "de_armor_0" if kit == "light" else "de_armor_5",
                                 "helmet": "de_helmet_0" if kit == "light" else "de_helmet_5",
                                 "horse": "horse_bay", "lance": "lance_ash", "shield": "shield_basic", "crest": "crest_bend"}
                ensure(same(report["kits"][kit]["equipped"], expected_gear), "Matched equipment changed")
            if self.kits is None:
                self.kits = report["kits"]
            ensure(same(report["kits"], self.kits), "Equipment stats drift between batches")
            batch["execution"] = validate_execution(target, receipt, report, items["engine.log"], items["memory.log"], directory)
            ensure(isinstance(report["rows"], list) and len(report["rows"]) == 16, "Missing/excess batch rows")
            staged = {}
            for row in report["rows"]:
                key = row_key(row)
                ensure(key in expected and key not in staged and key not in self.rows, "Unplanned/duplicate row")
                staged[key] = validate_row(row, expected[key], directory, batch["artifact_sha256"]["report.json"])
            ensure(set(staged) == set(expected), "Incomplete batch identities")
            seen = set()
            ensure(len(report["same_policy_checks"]) == task["expected_identity_checks"] == 2, "Identity count mismatch")
            for check in report["same_policy_checks"]:
                seed = integer(check["seed"], "identity seed")
                ensure(seed in seeds and seed not in seen, "Identity seed missing/duplicated")
                seen.add(seed)
                expected_id = expected_row("sustained", seed, 0)
                for key in ("strategy", "target", "kit", "phase_swapped"):
                    ensure(same(check[key], expected_id[key]), "Identity metadata mismatch")
                ensure(check["mode"] == "war" and check["first_event_mismatch"] == -1,
                       "Identity did not compare equal raw events")
                ensure(all(check.get(k) is True for k in ("complete", "raw_result_equal", "absolute_events_equal", "passed")), "Identity assertion failed")
                left, right = staged[("sustained", seed, 0)], staged[("sustained", seed, 1)]
                ensure(check["left_event_count"] == len(left["_absolute_events"])
                       and check["right_event_count"] == len(right["_absolute_events"]), "Identity event count mismatch")
                ensure(same(left["raw_result"], right["raw_result"])
                       and same(left["_absolute_events"], right["_absolute_events"]), "Independent raw identity comparison failed")
            ensure(seen == set(seeds), "Missing same-policy identity seed")
            self.rows.update(staged)
            batch["included_trials"] = len(staged)
        except (EvidenceError, KeyError, TypeError, ValueError, OSError, UnicodeError) as exc:
            batch["blockers"].append(str(exc))
        self.blockers.extend(str(directory) + ": " + b for b in batch["blockers"])

    def finish(self):
        expected = {(p, s, side) for p in POLICIES for s in SEEDS for side in (0, 1)}
        missing = sorted(expected - self.rows.keys())
        if missing:
            self.blockers.append("Incomplete fixed matrix: " + str(len(missing)) + "/400 missing")
        clocks = {}
        for row in self.rows.values():
            values = [row["aim_error_pixels"], row["command_start_offset"]]
            if row["seed"] in clocks and not same(clocks[row["seed"]], values):
                self.blockers.append("Same seed has different error/clock across sides/policies: " + str(row["seed"]))
            clocks[row["seed"]] = values
        summaries, differences = {}, {}
        for policy in POLICIES:
            selected = [r for k, r in sorted(self.rows.items()) if k[0] == policy]
            summary = common.aggregate(selected)
            summary["by_target_kit_phase"] = {}
            for target in TARGETS:
                for kit in ("light", "heavy"):
                    for phase in (False, True):
                        cell = [r for r in selected if r["target"] == target and r["kit"] == kit and r["phase_swapped"] is phase]
                        summary["by_target_kit_phase"][target + "/" + kit + "/phase=" + str(int(phase))] = common.aggregate(cell)
            clusters, deltas, pairs = {}, {}, []
            for seed in SEEDS:
                left, right = self.rows.get((policy, seed, 0)), self.rows.get((policy, seed, 1))
                if left is None or right is None:
                    continue
                l, r = metrics(left), metrics(right)
                clusters[seed] = {k: (l[k] + r[k]) / 2 for k in METRICS}
                pairs.append({"seed": seed, "target": left["target"], "kit": left["kit"], "phase_swapped": left["phase_swapped"],
                              "side0_outcome": left["outcome"], "side1_outcome": right["outcome"],
                              "side1_minus_side0": {k: r[k] - l[k] for k in METRICS}})
                refs = [self.rows.get(("sustained", seed, s)) for s in (0, 1)]
                if all(ref is not None for ref in refs):
                    a, b = metrics(refs[0]), metrics(refs[1])
                    deltas[seed] = {k: clusters[seed][k] - (a[k] + b[k]) / 2 for k in METRICS}
            summary["paired_seed_intervals"] = intervals(clusters, policy, self.replicates)
            summary["side_pairs"] = pairs
            summary["side_outcome_crosstab"] = dict(Counter(p["side0_outcome"] + "/" + p["side1_outcome"] for p in pairs))
            summaries[policy] = summary
            differences[policy] = {"direction": policy + " minus sustained, same seed/side/target/kit/phase before averaging sides",
                                   "paired_seed_intervals": intervals(deltas, policy + "-sustained", self.replicates)}
        return {"audit": "EXPERIENCE122_throttle_formal_matrix", "passed": not self.blockers,
                "status": "evidence_complete" if not self.blockers else "blocked",
                "auditor_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest().upper(),
                "utility_sha256": hashlib.sha256(Path(common.__file__).read_bytes()).hexdigest().upper(),
                "plan": str(self.plan_path), "plan_sha256": self.plan_hash,
                "fixed_controls": FIXED, "expected_trials": 400, "expected_paired_seeds_per_policy": 50,
                "same_policy_rows_expected": 100, "same_policy_checks_expected": 50,
                "included_trials": len(self.rows), "blockers": self.blockers, "batches": self.batches,
                "missing_trials": [{"strategy": p, "seed": s, "side": i} for p, s, i in missing],
                "policies": summaries, "matched_policy_vs_sustained": differences,
                "trial_ledger": [{k: v for k, v in row.items() if not k.startswith("_")} for _, row in sorted(self.rows.items())],
                "limits": ["Natural headless first-pass simulation, not human, AI, full-match, GPU or sound acceptance.",
                           "-2 undecided remains separate from draw; all trials remain in outcome denominators.",
                           "Each policy has50 seed clusters and100 rows; paired sides/contact counts are not independent samples.",
                           "Target/armour/phase are deterministically coupled. Cell descriptions and stratified intervals do not identify independent gear or phase effects.",
                           "Intervals are descriptive conditional95% percentile intervals, not simultaneous guarantees or population win rates.",
                           "Full raw contact zones/geometry, breakage and body decisions remain attributed; requested target is not relabeled as an actual hit.",
                           "Source fingerprints and protected runtime logs are checked against the plan; no old strategy61 rows are reused."]}


def self_test():
    """Small in-memory contract cases. These are not engine/test-run evidence."""
    import copy
    checks = []
    def rejects(name, function):
        try:
            function()
        except (EvidenceError, KeyError, TypeError, ValueError):
            checks.append(name)
            return
        raise AssertionError("Negative contract unexpectedly accepted: " + name)
    command = {"at": 1.0, "observed_at": .75, "gap": 1400.0, "height": -200.0,
               "guard": .43, "boost": True, "contact_hold": False, "pass": 1}
    controller = {"count": 1, "age_min": .25, "history_peak": 31, "commands": [command]}
    validate_controller(controller, "late")
    rejects("policy_boost_mismatch", lambda: validate_controller(controller, "early_release"))
    fast = copy.deepcopy(controller); fast["commands"][0]["observed_at"] = .9
    rejects("live_observation", lambda: validate_controller(fast, "late"))
    rate = copy.deepcopy(controller); rate["commands"].append({**command, "at": 1.1})
    rejects("fast_cadence", lambda: validate_controller(rate, "late"))
    result = {"full_match_complete": False, "winner": -2, "result": {}, "terminal_tail_seconds": 0}
    validate_outcome(result, 0)
    rejects("undecided_relabel", lambda: validate_outcome({**result, "winner": 0}, 0))
    rejects("missing_tail", lambda: validate_outcome({"full_match_complete": True, "winner": 0,
                                                     "result": {"winner": 0}, "terminal_tail_seconds": 0}, 0))
    rejects("boolean_as_number", lambda: number(True, "value"))
    validate_revision("a0ecda38807b828ed7183a6d4563161154fd3357")
    validate_revision("1" * 40)  # Synthetic format-only example, not an approved baseline.
    rejects("short_revision", lambda: validate_revision("a0ecda3"))
    rejects("nonhex_revision", lambda: validate_revision("z" * 40))
    rejects("missing_revision", lambda: validate_revision(None))
    ensure(not same(True, 1), "bool/number distinction failed")
    ensure(expected_row("cruise", 122000, 0)["target"] == "shield", "Absolute seed mapping changed")
    print(json.dumps({"status": "in_memory_contract_cases_passed", "negative_cases": checks,
                      "scope": "Synthetic schema checks only; zero engines and zero formal-run evidence"}))
    return 0


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--plan", type=Path)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--bootstrap", type=int, default=2000)
    parser.add_argument("--self-test", action="store_true")
    parser.add_argument("directories", nargs="*", type=Path, help="Exactly25 explicit registered batch directories")
    args = parser.parse_args(argv)
    if args.self_test:
        if args.plan or args.output or args.directories:
            parser.error("--self-test is standalone synthetic validation")
        return self_test()
    if args.plan is None or args.output is None or len(args.directories) != 25:
        parser.error("Provide --plan, new --output and exactly25 explicit directories; no discovery")
    if not 100 <= args.bootstrap <= 10000 or args.output.exists():
        parser.error("Bootstrap must be100..10000 and output must not exist")
    try:
        auditor = Auditor(args.plan, args.bootstrap)
        paths = [p.resolve() for p in args.directories]
        ensure(len(set(paths)) == 25 and {p.name for p in paths} == set(auditor.tasks), "Duplicate/missing/unplanned directory")
        for path in paths:
            auditor.add(path)
        result = auditor.finish()
    except (EvidenceError, KeyError, TypeError, ValueError, OSError, UnicodeError) as exc:
        result = {"audit": "EXPERIENCE122_throttle_formal_matrix", "passed": False,
                  "status": "blocked", "blockers": [str(exc)], "included_trials": 0}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with args.output.open("x", encoding="utf-8", newline="\n") as stream:
        json.dump(result, stream, ensure_ascii=False, indent=2, allow_nan=False)
        stream.write("\n")
    print(json.dumps({"status": result["status"], "included_trials": result["included_trials"],
                      "blockers": len(result["blockers"]), "audit": str(args.output.resolve())}))
    return 0 if result["passed"] else 1


if __name__ == "__main__":
    sys.exit(main())
