"""Audit explicit counterplay122_v2 main-matrix batch directories, offline.

  python -B -S game/tests/summarize_experience122_counterplay.py \
    --baseline FIRST_BATCH --output NEW_AUDIT.json FIRST_BATCH OTHER_BATCHES

Six configurations, 50 paired seeds and both physical sides give 600 trials,
NOT 600 independent samples. No discovery, best-outcome selection, engine
execution or save edits. Exit 1 means missing/invalid evidence. Exit 0 only
certifies this rule-simulation evidence, never player difficulty or fun.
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

import prepare_experience122_formal as plan_lock

PROTOCOL = "counterplay122_v2"
CONFIGS = tuple(a + "_" + g for g in ("chest", "head", "adaptive") for a in ("head", "flank"))
SEEDS = tuple(range(122000, 122050))
OUTCOMES = {-2: "undecided", -1: "draw", 0: "win", 1: "loss"}
FIXED = {"protocol": PROTOCOL, "mode": "war", "lean": .66,
         "cadence": .30, "observation_delay": .25, "after_contact": "hold",
         "held_world_height": True, "first_pass_screen": True,
         "kit_selection": "light", "shield_selection": "paired", "phase_pairs": "crossed",
         "max_seconds": 90.0, "switch_gap": 1500.0}
SOURCE_PATHS = ("tests/test_counterplay122.gd", "tests/test_strategy122.gd",
                "scripts/core/joust_match.gd", "scripts/core/mounted_body115.gd",
                "scripts/core/rider_rig115.gd", "scripts/visual/rider_body114.gd",
                "scripts/core/shield_geometry.gd", "scripts/core/catalogue.gd",
                "scripts/core/horse_condition.gd", "scripts/core/rider_condition.gd",
                "scripts/visual/horse_gait.gd", "data/equipment.json",
                "data/equipment_expansion.json", "data/equipment_weights_v066.json",
                "data/helmet_vision_v090.json", "data/history_v051_de_it.json")
MAX_BYTES = 32 * 1024 * 1024
CACHE_WARNING = "ERROR: Can't create shader cache folder, no shader caching will happen: user://"
METRIC_NAMES = ("win_fraction", "loss_fraction", "undecided_fraction", "trial_unseated",
                "reference_unseated", "hp_inflicted", "hp_suffered", "trial_minimum_support",
                "reference_minimum_support", "trial_broken", "reference_broken")


class EvidenceError(ValueError):
    pass


def ensure(condition, label):
    if not condition:
        raise EvidenceError(label)


def number(value, label):
    ensure(type(value) in (int, float) and math.isfinite(value), label + ": finite number required")
    return float(value)


def integer(value, label):
    result = number(value, label)
    ensure(result == int(result), label + ": integral number required")
    return int(result)


def boolean(value, label):
    ensure(type(value) is bool, label + ": bool required")
    return value


def same(a, b):
    # JSON floats and ints are numbers; bool is never 0 or 1.
    if type(a) in (int, float) and type(b) in (int, float):
        return a == b
    if type(a) is not type(b):
        return False
    if isinstance(a, dict):
        return a.keys() == b.keys() and all(same(a[k], b[k]) for k in a)
    if isinstance(a, list):
        return len(a) == len(b) and all(same(x, y) for x, y in zip(a, b))
    return a == b


def normalized(value):
    return str(value).replace("\\", "/").rstrip("/").casefold()


def hash_value(value):
    ensure(isinstance(value, str) and re.fullmatch(r"[0-9a-fA-F]{64}", value), "Invalid SHA256")
    return value.upper()


def unique_object(pairs):
    result = {}
    for key, value in pairs:
        ensure(key not in result, "Duplicate JSON key: " + key)
        result[key] = value
    return result


def bad_constant(value):
    raise EvidenceError("Non-finite JSON constant: " + value)


def finite_float(value):
    result = float(value)
    ensure(math.isfinite(result), "Overflowing JSON number: " + value)
    return result


def read_file(path, is_json=False):
    ensure(path.is_file() and path.stat().st_size <= MAX_BYTES, "Missing/oversized evidence: " + str(path))
    data = path.read_bytes()
    text = data.decode("utf-8-sig")
    result = json.loads(text, object_pairs_hook=unique_object, parse_constant=bad_constant,
                        parse_float=finite_float) if is_json else text
    if is_json:
        ensure(isinstance(result, dict), "Expected object: " + str(path))
    return result, hashlib.sha256(data).hexdigest().upper()


def fingerprint_list(entries):
    ensure(isinstance(entries, list) and entries, "Missing source/driver fingerprints")
    result = {}
    for entry in entries:
        path = normalized(entry["path"])
        ensure(path not in result, "Duplicate source/driver fingerprint: " + path)
        result[path] = hash_value(entry["sha256"])
    return result


def signature(target, report):
    ensure(target.get("target") == "source", "Expected protected source target")
    ensure(re.fullmatch(r"[0-9a-fA-F]{40}", str(target.get("source_revision"))), "Missing complete source revision")
    ensure(target.get("budget") in ("small", "gpu"), "Unknown protected rules-test budget")
    ensure(report.get("protocol") == PROTOCOL, "Not counterplay122_v2; legacy/default-shield matrices are excluded")
    production = fingerprint_list(target.get("source_fingerprints"))
    drivers = fingerprint_list(target.get("external_driver_chain"))
    sources = report["source_sha256"]
    ensure(isinstance(sources, dict), "Missing report source hashes")
    sources = {k: hash_value(v) for k, v in sources.items()}
    for path in SOURCE_PATHS:
        key = "res://" + path
        ensure(key in sources, "Missing rule/fixture dependency fingerprint: " + key)
        if not path.startswith("tests/"):
            ensure(production.get("game/" + path) == sources[key], "Report/target source mismatch: " + path)
    main = [v for k, v in drivers.items() if k.endswith("/game/tests/test_counterplay122.gd")]
    ensure(main == [sources["res://tests/test_counterplay122.gd"]], "Counterplay driver fingerprint mismatch")
    return {"source_revision": target["source_revision"], "production": production, "drivers": drivers, "report_sources": sources,
            "project_settings": hash_value(target.get("project_settings_sha256")),
            "kits": report["kits"], "fixed_controls": {k: report.get(k) for k in FIXED},
            "aim_error_contract": report["aim_error_pixels"], "command_clock_contract": report["command_clock"]}


def shield_for(seed):
    return "light" if seed % 2 == 0 else "heavy"


def phase_for(seed):
    return bool(seed % 2) != bool((seed // 2) % 2)


def item_for(shield):
    return "de_shield_0" if shield == "light" else "de_shield_1"


def intent(config):
    target, guard = config.split("_")
    return {"trial": {"target": target, "guard": "adaptive", "policy": "sustained", "lean": .66},
            "reference": {"target": "head", "guard": guard, "policy": "sustained", "lean": .66}}


def expected_plan(seeds, configs):
    phase = [sum(phase_for(s) == bool(p) for s in seeds) for p in (0, 1)]
    shields = {k: sum(shield_for(s) == k for s in seeds) for k in ("baseline", "light", "heavy")}
    shield_phase = {k: [sum(shield_for(s) == k and phase_for(s) == bool(p) for s in seeds)
                        for p in (0, 1)] for k in shields}
    n = len(seeds)
    return {"trials_per_configuration": n * 2, "seed_kit_groups_per_configuration": n,
            "role_pairs_per_configuration": n, "kit_groups": {"light": n, "heavy": 0},
            "shield_groups": shields, "phase_role_pairs": phase,
            "kit_phase_role_pairs": {"light": phase, "heavy": [0, 0]},
            "shield_phase_role_pairs": shield_phase, "planned_trials": n * 2 * len(configs),
            "configurations": len(configs), "unique_seeds": n}


def validate_kits(kits):
    for shield in ("light", "heavy"):
        fixture = kits["light/shield=" + shield]
        ensure(fixture["armour_kit"] == "light" and fixture["shield_fixture"] == shield, "Armour/shield fixture mislabeled")
        expected = {"armor": "de_armor_0", "helmet": "de_helmet_0", "horse": "horse_bay",
                    "lance": "lance_ash", "crest": "crest_bend", "shield": item_for(shield)}
        ensure(same(fixture["equipped"], expected), "Formal rows must keep fixed light armour/mount/lance and catalogue shield")
    light = kits["light/shield=light"]["stats"]
    heavy = kits["light/shield=heavy"]["stats"]
    ensure(light["shield_shape"] == heavy["shield_shape"], "Shield silhouette family changed")
    for key in ("shield_kg", "shield_scale", "shield_capacity"):
        ensure(number(heavy[key], key) > number(light[key], key), "Heavy shield tradeoff missing: " + key)
    ensure(number(heavy["shield_speed"], "shield_speed") < number(light["shield_speed"], "shield_speed"), "Heavy shield handling tradeoff missing")


def validate_execution(target, receipt, report, engine, memory, directory):
    ensure(receipt.get("guardian_exit_zero") is True and same(receipt.get("exit_code"), 0), "Protected execution did not exit normally")
    ensure(receipt.get("unexpected_engine_error") is False, "Wrapper reports unexpected engine error")
    ensure(report.get("passed") is True and report.get("complete") is True and report.get("failures") == [], "Incomplete/failed report")
    ensure(report.get("controller_copy_valid") is True, "Finite controller source-copy validation failed")
    refs = [r for r in receipt.get("reports", []) if normalized(r.get("path")) == normalized(directory / "report.json")]
    ensure(len(refs) == 1 and refs[0].get("passed") is True, "Receipt does not reference this completed report")
    lines = engine.splitlines()
    warnings = sum(line.strip() == CACHE_WARNING for line in lines)
    remaining = "\n".join(line for line in lines if line.strip() != CACHE_WARNING)
    ensure(not re.search(r"SCRIPT ERROR|(?:^|\n)\s*ERROR:|Parse Error|FATAL", remaining, re.I), "Unclassified engine error")
    ensure(integer(receipt.get("cache_warning_count"), "cache_warning_count") == warnings, "Cache warning receipt mismatch")
    starts = re.findall(r"^START .*?pid=(\d+)\b.*?jobMiB=(\d+)\b.*?reserveMiB=(\d+)\b.*?timeoutSeconds=(\d+)\b", memory, re.M)
    exits = re.findall(r"^EXIT code=(-?\d+) seconds=([0-9.]+)\s*$", memory, re.M)
    ensure(len(starts) == 1 and len(exits) == 1, "Missing/ambiguous guardian process start or completion")
    pid, limit, reserve, timeout = map(int, starts[0])
    ensure(pid == integer(receipt["engine_pid"], "engine_pid") and limit > 0 and reserve >= 500, "Guardian PID/limits mismatch")
    ensure(timeout == integer(target["timeout_seconds"], "timeout") == integer(receipt["timeout_seconds"], "timeout"), "Guardian timeout metadata mismatch")
    ensure(exits[0][0] == "0" and 0 < float(exits[0][1]) <= timeout + 3, "Guardian incomplete/timed-out execution")
    ensure(not re.search(r"^.*(?:\bSTOP\b|\bTIMEOUT\b|QA_DESKTOP_CLOSED=False).*$", memory, re.M), "Guardian protection/timeout/desktop-close failure")
    if target["budget"] == "gpu":
        ensure(receipt.get("isolated_desktop_closed") is True and memory.count("QA_DESKTOP_CLOSED=True") == 1, "Missing isolated GPU desktop closure")
    return {"engine_pid": pid, "job_mib": limit, "reserve_mib": reserve,
            "guardian_seconds": float(exits[0][1]), "cache_warnings": warnings,
            "verification": "Protected rule simulation; no human input or rendered-motion inference"}


def validate_controller(controller, label):
    ensure(integer(controller["count"], label) > 0, label + ": missing finite input commands")
    ensure(number(controller["age_min"], label) >= .25 - 1e-7, label + ": commands bypass observation delay")
    commands = controller["commands"]
    ensure(isinstance(commands, list) and 0 < len(commands) <= 16, label + ": invalid retained commands")
    previous = None
    for command in commands:
        at = number(command["at"], label)
        observed = number(command["observed_at"], label)
        ensure(at - observed >= .25 - 1e-7, label + ": live observation bypass")
        ensure(previous is None or at - previous >= .30 - 1e-7, label + ": command cadence bypass")
        previous = at
        for key in ("height", "guard", "gap"):
            number(command[key], label + "." + key)
        ensure(command["boost"] is True, label + ": sustained policy changed")
        boolean(command["contact_hold"], label)
        ensure(integer(command["pass"], label) == 1, label + ": multi-pass command in first-pass matrix")


def validate_row(row, batch, report_hash):
    config = row["configuration"]
    ensure(config in CONFIGS, "Unexpected configuration: " + str(config))
    seed = integer(row["seed"], "seed")
    side = integer(row["side"], "side")
    ensure(seed in SEEDS and side in (0, 1), "Unexpected seed/physical side")
    phase = boolean(row["phase_swapped"], "phase_swapped")
    shield = row["shield_fixture"]
    ensure(phase == phase_for(seed) and shield == shield_for(seed) and row["shield_item"] == item_for(shield), "Seed/shield/gait pairing mismatch")
    expected = intent(config)
    ensure(same(row["trial_intent"], expected["trial"]) and same(row["reference_intent"], expected["reference"]), "Per-row policy changed")
    fixed_row = {"protocol": PROTOCOL, "kit": "light", "mode": "war", "lean": .66,
                 "strategy": "sustained", "target": expected["trial"]["target"],
                 "after_contact": "hold", "first_pass_screen": True, "phase_pairs": "crossed", "guard_mode": "per_role"}
    for key, value in fixed_row.items():
        ensure(same(row.get(key), value), "Row control mismatch: " + key)
    ensure(row.get("complete") is True and row.get("complete_pass") is True and row.get("timeout") is False, "Incomplete or timed-out natural pass")
    full = boolean(row["full_match_complete"], "full_match_complete")
    winner = integer(row["winner"], "winner")
    ensure(winner in OUTCOMES, "Unknown outcome")
    if full:
        absolute = integer(row["result"]["winner"], "result.winner")
        ensure(absolute in (-1, 0, 1), "Invalid completed absolute winner")
        ensure(winner == (-1 if absolute == -1 else (0 if absolute == side else 1)), "Absolute/role outcome disagreement")
    else:
        ensure(winner == -2 and row["result"] == {}, "Unfinished match converted to win/loss/draw")
    ensure(same(row["terminal_tail_seconds"], 1.0 if full else 0.0), "Terminal body tail changed")
    ensure(-5 <= number(row["aim_error_pixels"], "aim_error") <= 5, "Aim-error fixture outside specified range")
    ensure(0 <= number(row["command_start_offset"], "command_offset") <= .30, "Command offset outside specified range")
    expected_phase = [{"pass": 1, "left": 1.1 if phase else 0.0, "right": 0.0 if phase else 1.1}]
    ensure(same(row["initial_phases"], expected_phase), "Actual initial gait does not match paired phase label")
    passes = row["per_pass"]
    ensure(set(passes) == {"1"} and passes["1"].get("complete_pass") is True, "Missing complete first-pass ledger")
    passage = passes["1"]
    ensure(integer(row["ticks"], "ticks") > 0 and number(row["seconds"], "seconds") <= 91.1, "Invalid simulation duration")
    ensure(abs(row["ticks"] / 120.0 - row["seconds"]) < .00001, "Simulation tick/time disagreement")
    roles = {}
    for role in ("trial", "reference"):
        validate_controller(row[role + "_controller"], role)
        end = row[role]
        for key in ("hp", "shield", "durability", "support", "stamina", "arm", "speed", "lean", "stability"):
            number(end[key], role + "." + key)
        for key in ("broken", "dead", "ko", "unseated", "unconscious"):
            boolean(end[key], role + "." + key)
        ensure(same(end, passage[role]["end"]), "Terminal role/pass snapshot mismatch")
        roles[role] = {"final": end, "start": passage[role]["start"],
                       "minimum_support": number(passage[role]["minimum_support"], "minimum_support"),
                       "minimum_stamina": number(passage[role]["minimum_stamina"], "minimum_stamina"),
                       "maximum_speed": number(passage[role]["maximum_speed"], "maximum_speed"), "hits": []}
    events = row["events"]
    ensure(isinstance(events, list), "Events missing")
    ensure(same(passage["event_indices"], list(range(len(events)))), "First-pass event ledger has omitted/duplicate indices")
    previous_time = -1.0
    for index, event in enumerate(events):
        elapsed = number(event["simulation_time"], "event time")
        ensure(previous_time <= elapsed <= row["seconds"] + row["terminal_tail_seconds"] + 1e-7, "Event time/order mismatch")
        previous_time = elapsed
        event_pass = integer(event["pass_id"], "event.pass") - (1 if event.get("phase") == "turn" else 0)
        ensure(event_pass == 1, "Non-first-pass event")
        if event["type"] != "hit":
            continue
        attacker = integer(event["attacker"], "attacker")
        defender = integer(event["defender"], "defender")
        ensure(attacker in (0, 1) and defender == 1 - attacker, "Invalid contact actors")
        attack_role = "trial" if attacker == side else "reference"
        defense_role = "reference" if attacker == side else "trial"
        ensure(event["trial_attack"] is (attacker == side) and event["trial_defender"] is (defender == side), "Contact role misattribution")
        ensure(event["requested_target"] == expected[attack_role]["target"] and event["defender_guard_policy"] == expected[defense_role]["guard"], "Contact intent attribution changed")
        ensure(same(event["requested_common_lean"], .66), "Contact lean intent changed")
        ensure(isinstance(event["zone"], str) and event["zone"], "Missing ACTUAL contact zone")
        ensure(isinstance(event["contact_geometry"], dict) and event["contact_geometry"].get("point"), "Missing production contact geometry")
        for key in ("glanced", "attaint", "broke", "shield_broke"):
            boolean(event[key], "contact." + key)
        for key in ("impulse", "speed", "defender_hp_before", "defender_hp_after", "shield_before", "shield_after"):
            number(event[key], "contact." + key)
        hp_loss = event["defender_hp_before"] - event["defender_hp_after"]
        shield_loss = event["shield_before"] - event["shield_after"]
        ensure(hp_loss >= -1e-7 and shield_loss >= -1e-7, "Contact increased defender health/shield")
        if event["zone"] == "shield":
            ensure(isinstance(event.get("shield_region"), str) and event["shield_region"], "Shield contact lacks actual region")
        # Keep natural collision fields and geometry; never replace with intent.
        roles[attack_role]["hits"].append({"event_index": index, "hp_loss": max(0.0, hp_loss),
                                           "shield_loss": max(0.0, shield_loss), "event": event})
    for decision in passage["body_decisions"]:
        index = integer(decision["event_index"], "body event index")
        ensure(0 <= index < len(events), "Body decision references absent event")
        source = events[index]
        ensure(source["type"] == "unseat" and decision["defender"] == source["defender"], "Body-decision attribution mismatch")
    return {"batch": str(batch), "report_sha256": report_hash, "configuration": config,
            "seed": seed, "side": side, "phase_swapped": phase, "shield_fixture": shield,
            "shield_item": row["shield_item"], "kit": "light", "lean": .66,
            "outcome": OUTCOMES[winner], "winner": winner, "full_match_complete": full,
            "aim_error_pixels": row["aim_error_pixels"], "command_start_offset": row["command_start_offset"],
            "seconds": row["seconds"], "ticks": row["ticks"], "roles": roles,
            "body_decisions": passage["body_decisions"], "raw_result": row["result"],
            "_absolute_events": [{k: v for k, v in e.items() if k not in ("trial", "reference", "trial_attack", "trial_defender")} for e in events]}


def mean(values):
    return sum(values) / len(values) if values else None


def describe(values):
    return {"count": len(values), "mean": mean(values), "minimum": min(values) if values else None,
            "maximum": max(values) if values else None}


def metrics(row):
    own, other = row["roles"]["trial"], row["roles"]["reference"]
    return {"win_fraction": float(row["winner"] == 0), "loss_fraction": float(row["winner"] == 1),
            "undecided_fraction": float(row["winner"] == -2),
            "trial_unseated": float(own["final"]["unseated"]), "reference_unseated": float(other["final"]["unseated"]),
            "hp_inflicted": sum(h["hp_loss"] for h in own["hits"]), "hp_suffered": sum(h["hp_loss"] for h in other["hits"]),
            "trial_minimum_support": own["minimum_support"], "reference_minimum_support": other["minimum_support"],
            "trial_broken": float(own["final"]["broken"]), "reference_broken": float(other["final"]["broken"])}


def cluster_intervals(paired, label, replicates):
    """One vector per seed: two sides have already been averaged."""
    if not paired:
        return {"seed_clusters": 0, "intervals": {}}
    strata = defaultdict(list)
    for seed, values in sorted(paired.items()):
        strata[(shield_for(seed), phase_for(seed))].append(values)
    rng_seed = int.from_bytes(hashlib.sha256(("EXPERIENCE122-v2/" + label).encode()).digest()[:8], "big")
    rng = random.Random(rng_seed)
    names = list(METRIC_NAMES)
    draws = {k: [] for k in names}
    groups = [strata[k] for k in sorted(strata)]
    count = len(paired)
    for _ in range(replicates):
        totals = [0.0] * len(names)
        for group in groups:
            for _ in group:
                value = group[rng.randrange(len(group))]
                for i, name in enumerate(names):
                    totals[i] += value[name]
        for i, name in enumerate(names):
            draws[name].append(totals[i] / count)
    def percentile(values, probability):
        ordered = sorted(values)
        at = (len(ordered) - 1) * probability
        left = int(at)
        return ordered[left] + (ordered[min(left + 1, len(ordered) - 1)] - ordered[left]) * (at - left)
    return {"seed_clusters": count, "bootstrap_replicates": replicates, "deterministic_rng_seed": rng_seed,
            "resampling": "Seed clusters, preserving shield x gait-phase counts; sides averaged within seed first",
            "strata": {s + "/phase=" + str(int(p)): len(v) for (s, p), v in sorted(strata.items())},
            "interval_scope": "Descriptive 95% percentile intervals conditional on fixed equipment/policies; small cells, not simultaneous or human win-rate intervals",
            "intervals": {k: {"mean": mean([v[k] for v in paired.values()]),
                              "lower_95": percentile(draws[k], .025), "upper_95": percentile(draws[k], .975)} for k in names}}


def aggregate(rows):
    result = {"trials": len(rows), "unique_seed_clusters": len({r["seed"] for r in rows}),
              "outcomes": {name: sum(r["outcome"] == name for r in rows) for name in OUTCOMES.values()},
              "side_counts": dict(Counter(str(r["side"]) for r in rows)),
              "shield_counts": dict(Counter(r["shield_fixture"] for r in rows)),
              "phase_counts": dict(Counter(str(int(r["phase_swapped"])) for r in rows)), "roles": {}}
    for role in ("trial", "reference"):
        values = [r["roles"][role] for r in rows]
        hits = [h for v in values for h in v["hits"]]
        result["roles"][role] = {
            "recorded_hits": len(hits), "no_recorded_hit_trials": sum(not v["hits"] for v in values),
            "actual_zones": dict(Counter(h["event"]["zone"] for h in hits)),
            "actual_shield_regions": dict(Counter(h["event"]["shield_region"] for h in hits if h["event"]["zone"] == "shield")),
            "contact_classification": dict(Counter(h["event"]["zone"] + "/" + ("glance" if h["event"]["glanced"] else "non_glance") for h in hits)),
            "glances": sum(h["event"]["glanced"] for h in hits),
            "non_glancing_contacts": sum(not h["event"]["glanced"] for h in hits),
            "attaints": sum(h["event"]["attaint"] for h in hits),
            "hp_damage_inflicted": sum(h["hp_loss"] for h in hits),
            "shield_loss_inflicted": sum(h["shield_loss"] for h in hits),
            "contact_lance_break_events": sum(h["event"]["broke"] for h in hits),
            "contact_defender_shield_break_events": sum(h["event"]["shield_broke"] for h in hits),
            "impulse": describe([h["event"]["impulse"] for h in hits]),
            "contact_speed": describe([h["event"]["speed"] for h in hits]),
            "minimum_support": describe([v["minimum_support"] for v in values]),
            "minimum_stamina": describe([v["minimum_stamina"] for v in values]),
            "maximum_speed": describe([v["maximum_speed"] for v in values]),
            "final_hp": describe([v["final"]["hp"] for v in values]),
            "final_shield": describe([v["final"]["shield"] for v in values]),
            "final_flags": {k: sum(v["final"][k] for v in values) for k in ("broken", "dead", "ko", "unseated", "unconscious")}}
    return result


class Auditor:
    def __init__(self, baseline, replicates=2000, plan_path=None):
        self.baseline = Path(baseline).resolve()
        self.replicates = replicates
        self.blockers = []
        self.batches = []
        self.rows = {}
        self.signature = None
        self.plan_path = Path(plan_path).resolve() if plan_path else None
        self.plan, self.plan_hash, self.tasks = None, None, None
        if self.plan_path:
            self.plan, self.plan_hash = read_file(self.plan_path, True)
            all_tasks = plan_lock.validate_plan(self.plan)
            plan_lock.verify_audit_tools(self.plan)
            self.tasks = {name: task for name, task in all_tasks.items() if task["kind"] == "counterplay"}
            ensure(len(self.tasks) == 39, "Explicit plan must include 39 counterplay batches")

    def check_planned_batch(self, directory, target, report):
        if self.tasks is None:
            return
        ensure(directory.name in self.tasks, "Directory is not in the explicit frozen plan")
        task = self.tasks[directory.name]
        ensure(target.get("source_revision") == self.plan["source_revision"]
               and target.get("budget") == "small" and target.get("long_qa122") is False,
               "Target/protection/revision differs from explicit plan")
        ensure(target.get("extra") == task["extra"], "Arguments differ from explicit task")
        ensure(same(fingerprint_list(target["source_fingerprints"]), fingerprint_list(self.plan["source_fingerprints"])),
               "Production fingerprints differ from explicit plan")
        ensure(hash_value(target["project_settings_sha256"]) == hash_value(self.plan["project_settings_sha256"]),
               "Project settings differ from explicit plan")
        drivers = fingerprint_list(target["external_driver_chain"])
        ensure(len(drivers) == 1 and next(iter(drivers)).endswith("/game/tests/test_counterplay122.gd")
               and next(iter(drivers.values())) == hash_value(self.plan["driver_sha256"]["game/tests/test_counterplay122.gd"]),
               "Counterplay driver differs from explicit plan")
        ensure(hash_value(report["source_sha256"]["res://tests/test_strategy122.gd"])
               == hash_value(self.plan["driver_sha256"]["game/tests/test_strategy122.gd"]),
               "Inherited strategy driver differs from explicit plan")
        ensure(len(report["rows"]) == task["expected_row_count"]
               and len(report["same_policy_checks"]) == task["expected_identity_checks"], "Planned row/identity count changed")
        expected = {(r["configuration"], r["seed"], r["side"]): r for r in task["expected_rows"]}
        seen = set()
        for row in report["rows"]:
            key = (row["configuration"], row["seed"], row["side"])
            ensure(key in expected and key not in seen, "Duplicate/unplanned explicit row")
            ensure(all(k in row and same(row[k], v) for k, v in expected[key].items()), "Explicit expected row changed")
            seen.add(key)
        ensure(seen == set(expected), "Missing explicit paired rows")

    def load_baseline(self):
        target, _ = read_file(self.baseline / "target.json", True)
        report, _ = read_file(self.baseline / "report.json", True)
        self.check_planned_batch(self.baseline, target, report)
        self.signature = signature(target, report)

    def add(self, directory):
        directory = Path(directory).resolve()
        batch = {"directory": str(directory), "included_trials": 0, "blockers": [], "artifact_sha256": {}}
        self.batches.append(batch)
        try:
            items = {}
            for name in ("target.json", "receipt.json", "report.json", "engine.log", "memory.log"):
                items[name], batch["artifact_sha256"][name] = read_file(directory / name, name.endswith(".json"))
            target, receipt, report = (items[k] for k in ("target.json", "receipt.json", "report.json"))
            self.check_planned_batch(directory, target, report)
            ensure(same(signature(target, report), self.signature), "Mixed production/driver/control/equipment baseline")
            for key, value in FIXED.items():
                ensure(same(report.get(key), value), "Formal protocol control mismatch: " + key)
            validate_kits(report["kits"])
            batch["execution"] = validate_execution(target, receipt, report, items["engine.log"], items["memory.log"], directory)
            configs = report["configurations"]
            ensure(isinstance(configs, dict) and configs and set(configs) <= set(CONFIGS), "Nonformal/empty configuration selection")
            for config in configs:
                ensure(same(configs[config], intent(config)), "Configuration intent mismatch: " + config)
            first = integer(report["first_seed"], "first_seed")
            count = integer(report["seed_count"], "seed_count")
            ensure(1 <= count <= 50, "Invalid batch seed count")
            seeds = tuple(range(first, first + count))
            ensure(set(seeds) <= set(SEEDS), "Batch seeds outside fixed predeclared matrix")
            plan = expected_plan(seeds, configs)
            ensure(same(report["plan"], plan), "Batch plan disagrees with declared seed/shield/phase pairing")
            rawrows = report["rows"]
            ensure(isinstance(rawrows, list) and len(rawrows) == plan["planned_trials"] <= 16, "Missing/excessive batch trials")
            expected = {(c, s, side) for c in configs for s in seeds for side in (0, 1)}
            batch_keys = set()
            for index, row in enumerate(rawrows):
                try:
                    condensed = validate_row(row, directory, batch["artifact_sha256"]["report.json"])
                    key = (condensed["configuration"], condensed["seed"], condensed["side"])
                    ensure(key in expected, "Row outside declared batch selection")
                    ensure(key not in batch_keys and key not in self.rows, "Duplicate configuration/seed/side; no replacement or best selection: " + str(key))
                    batch_keys.add(key)
                    self.rows[key] = condensed
                    batch["included_trials"] += 1
                except (EvidenceError, KeyError, TypeError, ValueError) as exc:
                    batch["blockers"].append("row[" + str(index) + "]: " + str(exc))
            ensure(batch_keys == expected, "Batch does not contain every declared unique configuration/seed/side")
            identities = report["same_policy_checks"]
            ensure(isinstance(identities, list), "Missing identical-policy checks")
            expected_id = set(seeds) if "head_adaptive" in configs else set()
            seen = set()
            for check in identities:
                seed = integer(check["seed"], "identity.seed")
                ensure(seed in expected_id and seed not in seen and check["configuration"] == "head_adaptive", "Missing/duplicate/unexpected identical-policy pairing")
                seen.add(seed)
                ensure(check["shield_fixture"] == shield_for(seed) and check["shield_item"] == item_for(shield_for(seed)) and same(check["phase_swapped"], phase_for(seed)), "Identity shield/phase mismatch")
                ensure(all(check.get(k) is True for k in ("complete", "raw_result_equal", "absolute_events_equal", "passed")), "Same-policy role swap is not exactly invariant")
            ensure(seen == expected_id, "Same-policy identity coverage incomplete")
        except (EvidenceError, KeyError, TypeError, ValueError, OSError, UnicodeError) as exc:
            batch["blockers"].append(str(exc))
        self.blockers.extend(str(directory) + ": " + b for b in batch["blockers"])

    def finish(self):
        if self.tasks is not None:
            directories = [Path(b["directory"]).name for b in self.batches]
            if len(directories) != 39 or set(directories) != set(self.tasks):
                self.blockers.append("Missing/duplicate/unplanned explicit counterplay batch")
        expected = {(c, s, side) for c in CONFIGS for s in SEEDS for side in (0, 1)}
        missing = sorted(expected - self.rows.keys())
        if missing:
            self.blockers.append("Incomplete fixed matrix: " + str(len(missing)) + " / 600 trials missing")
        random_inputs = {}
        for row in self.rows.values():
            key = row["seed"]
            pair = (row["aim_error_pixels"], row["command_start_offset"])
            if key in random_inputs and not same(list(pair), list(random_inputs[key])):
                self.blockers.append("Seed aim error/command clock changed across role/configuration: " + str(key))
            random_inputs[key] = pair
        comparisons, configs = {}, {}
        for config in CONFIGS:
            selected = [r for k, r in sorted(self.rows.items()) if k[0] == config]
            clusters, side_pairs = {}, []
            for seed in SEEDS:
                left, right = self.rows.get((config, seed, 0)), self.rows.get((config, seed, 1))
                if left is None or right is None:
                    continue
                lvalues, rvalues = metrics(left), metrics(right)
                clusters[seed] = {k: (lvalues[k] + rvalues[k]) / 2 for k in METRIC_NAMES}
                side_pairs.append({"seed": seed, "shield_fixture": shield_for(seed), "phase_swapped": phase_for(seed),
                                   "side0_outcome": left["outcome"], "side1_outcome": right["outcome"],
                                   "side1_minus_side0": {k: rvalues[k] - lvalues[k] for k in METRIC_NAMES}})
                if config == "head_adaptive" and (not same(left["raw_result"], right["raw_result"]) or not same(left["_absolute_events"], right["_absolute_events"])):
                    self.blockers.append("Independent identical-intent absolute event/result mismatch for seed " + str(seed))
            summary = aggregate(selected)
            summary["by_shield"] = {s: aggregate([r for r in selected if r["shield_fixture"] == s]) for s in ("light", "heavy")}
            summary["by_phase"] = {str(p): aggregate([r for r in selected if r["phase_swapped"] == bool(p)]) for p in (0, 1)}
            summary["by_shield_phase"] = {s + "/phase=" + str(p): aggregate([r for r in selected if r["shield_fixture"] == s and r["phase_swapped"] == bool(p)]) for s in ("light", "heavy") for p in (0, 1)}
            summary["side_pairs"] = side_pairs
            summary["side_outcome_crosstab"] = dict(Counter(p["side0_outcome"] + "/" + p["side1_outcome"] for p in side_pairs))
            summary["paired_seed_intervals"] = cluster_intervals(clusters, config, self.replicates)
            summary["shield_seed_intervals"] = {s: cluster_intervals({k: v for k, v in clusters.items() if shield_for(k) == s}, config + "/" + s, self.replicates) for s in ("light", "heavy")}
            configs[config] = summary
        for guard in ("chest", "head", "adaptive"):
            clusters, pairs = {}, []
            for seed in SEEDS:
                sides = []
                for side in (0, 1):
                    head = self.rows.get(("head_" + guard, seed, side))
                    flank = self.rows.get(("flank_" + guard, seed, side))
                    if head is None or flank is None:
                        continue
                    left, right = metrics(head), metrics(flank)
                    delta = {k: right[k] - left[k] for k in METRIC_NAMES}
                    sides.append(delta)
                    pairs.append({"seed": seed, "side": side, "shield_fixture": shield_for(seed), "phase_swapped": phase_for(seed),
                                  "head_outcome": head["outcome"], "flank_outcome": flank["outcome"], "flank_minus_head": delta})
                if len(sides) == 2:
                    clusters[seed] = {k: (sides[0][k] + sides[1][k]) / 2 for k in METRIC_NAMES}
            comparisons[guard] = {"direction": "flank minus head; matched guard, seed, physical side, gait, shield, armour and lean",
                                  "pairs": pairs, "seed_intervals": cluster_intervals(clusters, "flank-head/" + guard, self.replicates),
                                  "shield_seed_intervals": {s: cluster_intervals({k: v for k, v in clusters.items() if shield_for(k) == s}, "flank-head/" + guard + "/" + s, self.replicates) for s in ("light", "heavy")}}
        serial_rows = [{k: v for k, v in row.items() if not k.startswith("_")} for _, row in sorted(self.rows.items())]
        return {"audit": "EXPERIENCE122_counterplay_main_matrix", "protocol": PROTOCOL,
                "auditor_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest().upper(),
                "passed": not self.blockers, "status": "evidence_complete" if not self.blockers else "blocked",
                "baseline_directory": str(self.baseline), "baseline_signature": self.signature,
                "plan": str(self.plan_path) if self.plan_path else None, "plan_sha256": self.plan_hash,
                "fixed_design": {"configurations": CONFIGS, "seeds": [SEEDS[0], SEEDS[-1]], "paired_seeds_per_configuration": 50,
                                 "shield_seeds_per_configuration": {"light": 25, "heavy": 25}, "physical_sides": [0, 1], "trials": 600, "controls": FIXED},
                "blockers": self.blockers, "batches": self.batches, "included_trials": len(serial_rows),
                "missing_trials": [{"configuration": c, "seed": s, "side": i} for c, s, i in missing],
                "configurations": configs, "matched_head_flank": comparisons, "trial_ledger": serial_rows,
                "evidence_limits": ["Natural first-pass rule simulations with finite scripted input; not complete-match, AI, human-play, visual-motion or audio acceptance.",
                                    "Undecided -2 remains distinct from draw -1; first-pass wins use ALL trials as denominator, including undecided.",
                                    "Only 50 seed clusters per configuration, 25 per shield and 12/13 per shield-phase cell; sides and contacts are not independent samples.",
                                    "Seed-stratified percentile intervals describe this fixed design. No multiplicity correction or claim about untested gear/leans/AI/humans.",
                                    "Missing/invalid/duplicate evidence blocks completion. Descriptive partial summaries cannot certify the fixed matrix.",
                                    "Requested head/flank is intent. Actual hit zones/regions and geometry are preserved; no-recorded-hit is not automatically an aiming miss.",
                                    "Non-glancing contacts are not automatically attaints/heavy hits. Body decision attribution is not total external impulse."]}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--baseline", required=True, type=Path)
    parser.add_argument("--plan", type=Path, help="Optional explicit 64-task refreeze; required for the e1 formal comparison")
    parser.add_argument("--output", required=True, type=Path, help="New JSON audit path; never overwrites evidence")
    parser.add_argument("--bootstrap", type=int, default=2000, help="Deterministic seed-cluster draws (100..10000)")
    parser.add_argument("directories", nargs="+", type=Path, help="Explicit final-protocol batches; no discovery")
    args = parser.parse_args(argv)
    if not 100 <= args.bootstrap <= 10000:
        parser.error("--bootstrap must be 100..10000")
    if args.output.exists():
        parser.error("--output already exists; choose a new audit filename")
    try:
        auditor = Auditor(args.baseline, args.bootstrap, args.plan)
    except (EvidenceError, KeyError, TypeError, ValueError, OSError, UnicodeError) as exc:
        parser.error("Invalid explicit plan: " + str(exc))
    paths = [p.resolve() for p in args.directories]
    if len(set(paths)) != len(paths):
        auditor.blockers.append("Duplicate explicit batch directory")
    if auditor.tasks is not None and (len(paths) != 39 or {p.name for p in paths} != set(auditor.tasks)):
        auditor.blockers.append("Provide exactly the 39 directories registered in the explicit plan")
    if args.baseline.resolve() not in paths:
        auditor.blockers.append("Explicit baseline must also be an input batch; no detached favorable baseline")
    try:
        auditor.load_baseline()
        for directory in paths:
            auditor.add(directory)
    except (EvidenceError, KeyError, TypeError, ValueError, OSError, UnicodeError) as exc:
        auditor.blockers.append("Invalid baseline: " + str(exc))
    result = auditor.finish()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with args.output.open("x", encoding="utf-8", newline="\n") as stream:
        json.dump(result, stream, ensure_ascii=False, indent=2, allow_nan=False)
        stream.write("\n")
    print(json.dumps({"status": result["status"], "included_trials": result["included_trials"],
                      "blockers": len(result["blockers"]), "audit": str(args.output.resolve())}))
    return 0 if result["passed"] else 1


if __name__ == "__main__":
    sys.exit(main())
