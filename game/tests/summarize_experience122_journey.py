"""Audit explicitly supplied EXPERIENCE-122 campaign segments, offline.

Example (PowerShell; use Python -S on this host's broken optional site setup):
  python -S game/tests/summarize_experience122_journey.py --baseline RUN79 \
    --output NEW_AUDIT.json RUN79 RUN_NEXT ...

No directory discovery, best-result selection, engine execution, save edits,
or invented victories. A clean segment that exhausts its natural attempts can
resume from its unchanged save; crashes, missing evidence and mixed sources
remain blockers. All attempts, including the exhausted segments, stay visible.
"""
from __future__ import annotations

import argparse
import collections
import copy
import hashlib
import json
import math
from pathlib import Path
import re
import sys

VERSION122 = "0.5.0-c8"
STARTER_OWNED = ["mail_basic", "helm_nasal", "lance_ash", "horse_bay", "crest_bend", "shield_basic", "caparison_none"]
STARTER_EQUIPPED = {"armor": "mail_basic", "helmet": "helm_nasal", "lance": "lance_ash", "horse": "horse_bay", "crest": "crest_bend", "shield": "shield_basic", "caparison": "caparison_none"}
PROGRESS_FIELDS = {"coins", "renown", "matches", "wins", "campaign_cleared", "owned", "equipped"}
MAX_JSON_BYTES = 32 * 1024 * 1024


class EvidenceError(ValueError):
    pass


def normalized_path(value):
    return str(value).replace("\\", "/").rstrip("/").casefold()


def no_duplicates(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise EvidenceError("Duplicate JSON key: " + key)
        result[key] = value
    return result


def reject_constant(value):
    raise EvidenceError("Non-finite JSON number: " + value)


def read_json(path):
    if not path.is_file():
        raise EvidenceError("Missing completed evidence: " + str(path))
    if path.stat().st_size > MAX_JSON_BYTES:
        raise EvidenceError("Evidence exceeds bounded JSON read: " + str(path))
    data = path.read_bytes()
    try:
        result = json.loads(data.decode("utf-8-sig"), object_pairs_hook=no_duplicates, parse_constant=reject_constant)
    except (ValueError, UnicodeError) as exc:
        raise EvidenceError("Invalid JSON " + str(path) + ": " + str(exc)) from exc
    if not isinstance(result, dict):
        raise EvidenceError("Expected JSON object: " + str(path))
    return result, hashlib.sha256(data).hexdigest().upper()


def read_log(path):
    if not path.is_file() or path.stat().st_size > MAX_JSON_BYTES:
        raise EvidenceError("Missing/oversized original execution log: " + str(path))
    data = path.read_bytes()
    try:
        text = data.decode("utf-8-sig")
    except UnicodeError as exc:
        raise EvidenceError("Invalid original execution log: " + str(path)) from exc
    return text, hashlib.sha256(data).hexdigest().upper()


def integer(value, label):
    if type(value) is int:
        return value
    if type(value) is not float or not math.isfinite(value) or value != int(value):
        raise EvidenceError(label + " must be an integral JSON number")
    return int(value)


def number(value, label):
    if type(value) not in (int, float) or not math.isfinite(value):
        raise EvidenceError(label + " must be a finite JSON number")
    return float(value)


def differences(actual, expected, at="$"):
    """Exact JSON semantic equality; only int/float number representation varies."""
    if type(actual) in (int, float) and type(expected) in (int, float):
        return [] if actual == expected else [at + ": numeric value"]
    if type(actual) is not type(expected):
        return [at + ": type"]
    if isinstance(actual, dict):
        found = [at + "." + key + ": missing/extra key" for key in sorted(set(actual) ^ set(expected))]
        for key in sorted(set(actual) & set(expected)):
            found.extend(differences(actual[key], expected[key], at + "." + key))
        return found
    if isinstance(actual, list):
        found = [] if len(actual) == len(expected) else [at + ": array length"]
        for index, (left, right) in enumerate(zip(actual, expected)):
            found.extend(differences(left, right, at + "[" + str(index) + "]"))
        return found
    return [] if actual == expected else [at + ": value"]


def fingerprint_map(entries, label):
    if not isinstance(entries, list) or not entries:
        raise EvidenceError("Missing " + label)
    result = {}
    for entry in entries:
        key = normalized_path(entry["path"])
        value = str(entry["sha256"]).upper()
        if key in result or len(value) != 64 or any(c not in "0123456789ABCDEF" for c in value):
            raise EvidenceError("Invalid/duplicate fingerprint in " + label)
        result[key] = value
    return result


def metadata_signature(target):
    if target.get("target") != "source" or target.get("budget") != "gpu":
        raise EvidenceError("Expected protected source/GPU journey target")
    source = fingerprint_map(target.get("source_fingerprints"), "production fingerprints")
    if "game/scripts/core/joust_match.gd" not in source:
        raise EvidenceError("Source metadata omits the combat model fingerprint")
    chain = target.get("external_driver_chain")
    drivers = fingerprint_map(chain, "external driver chain")
    if not normalized_path(chain[0]["path"]).endswith("/test_journey122.gd"):
        raise EvidenceError("Expected current world-height journey122 driver")
    project_hash = target.get("project_settings_sha256")
    if not isinstance(project_hash, str) or len(project_hash) != 64:
        raise EvidenceError("Missing frozen project-settings hash")
    return {"production": source, "drivers": drivers, "project_settings": project_hash.upper()}


def profile_argument(extra):
    # The runner records the explicit unquoted, no-space QA path used here.
    tokens = str(extra).split()
    values = [token[len("--profile="):] for token in tokens if token.startswith("--profile=")]
    if len(values) != 1 or not values[0].startswith("E:/GALUMU/docs/development/logs/experience122-") or not values[0].endswith("qa_journey"):
        raise EvidenceError("Missing/ambiguous isolated journey profile path")
    return normalized_path(values[0])


def attempt_limit(extra):
    values = [token[len("--attempts="):] for token in str(extra).split() if token.startswith("--attempts=")]
    if not values:
        return 3  # test_journey110's actual default, not inferred from rows.
    if len(values) != 1 or values[0] not in ["1", "2", "3"]:
        raise EvidenceError("Invalid/ambiguous declared journey attempt limit")
    return int(values[0])


class Auditor:
    def __init__(self, baseline):
        self.baseline = baseline.resolve()
        self.blockers = []
        self.warnings = []
        self.segments = []
        self.attempts = []
        self.purchases = []
        self.levels = collections.defaultdict(list)
        self.signature = None
        self.profile_path = None
        self.previous_profile = None
        self.next_level = 1
        self.total_rows = 0

    def require(self, condition, message):
        if not condition:
            self.blockers.append(message)
        return condition

    def equal(self, actual, expected, label):
        found = differences(actual, expected)
        return self.require(not found, label + ": " + "; ".join(found[:12]))

    def baseline_check(self):
        target, digest = read_json(self.baseline / "target.json")
        self.signature = metadata_signature(target)
        self.profile_path = profile_argument(target.get("extra", ""))
        return {"directory": str(self.baseline), "target_sha256": digest, "source_revision_label": target.get("source_revision"), "profile_path": self.profile_path}

    def check_controls(self, row, tag):
        controls = row["controls"]
        self.require(controls.get("source") == "Input.parse_input_event: mouse height, held left button, W, guard 1/2/3", tag + " missing actual finite event route")
        self.require(controls.get("command_cadence_game_seconds") == .6 and controls.get("observation_delay_game_seconds") == .25 and controls.get("aim_error_world_pixels") == -8, tag + " changed input contract")
        count = integer(controls["command_count"], tag + " command count")
        commands = controls["commands"]
        self.require(count > 0 and isinstance(commands, list) and len(commands) == min(256, count), tag + " incomplete command evidence")
        self.require(number(controls["minimum_observation_age"], tag) >= .25 - 1e-5, tag + " observation delay bypassed")
        if count > 1:
            self.require(number(controls["minimum_command_gap"], tag) >= .6 - 1e-5, tag + " command cadence bypassed")
        self.require(number(controls["max_height_error"], tag) < .002, tag + " world-height mapping failure")
        last_by_pass = {}
        for command in commands:
            stamp = number(command["time"], tag)
            pass_id = integer(command["pass"], tag)
            self.require(stamp - number(command["observation_time"], tag) >= .25 - 1e-5, tag + " command used a too-fresh observation")
            if pass_id in last_by_pass:
                self.require(stamp - last_by_pass[pass_id] >= .6 - 1e-5, tag + " recorded within-pass command cadence failure")
            last_by_pass[pass_id] = stamp
            self.require(abs(number(command["actual_world_y"], tag) - number(command["requested_world_y"], tag)) < .002, tag + " recorded pointer mapping failure")

    def apply_purchase(self, purchase, ledger, segment, position):
        tag = str(segment) + " purchase " + str(position)
        price = integer(purchase["price"], tag + " price")
        item = purchase["id"]
        self.require(isinstance(item, str) and item not in ledger["owned"], tag + " repeated/unidentified purchased item")
        self.require(price >= 0 and price <= ledger["coins"], tag + " unavailable purchase money")
        self.equal(integer(purchase["coins_before"], tag), ledger["coins"], tag + " pre-purchase balance")
        self.equal(integer(purchase["renown"], tag), ledger["renown"], tag + " purchase renown")
        self.equal(integer(purchase["profile_matches"], tag), ledger["matches"], tag + " purchase chronology")
        ledger["coins"] -= price
        self.equal(integer(purchase["coins_after"], tag), ledger["coins"], tag + " exact single debit")
        ledger["owned"].append(item)
        trace = purchase.get("transaction_trace", [])
        self.require(isinstance(trace, list) and any(row.get("stage") == "save_total" for row in trace), tag + " missing actual transaction/save trace")
        self.purchases.append({"segment": str(segment), "purchase_index": position,
                               "before_level": self.next_level if self.next_level <= 80 else None,
                               **copy.deepcopy(purchase)})

    def execution_evidence(self, directory, target, receipt):
        engine, engine_hash = read_log(directory / "engine.log")
        memory, memory_hash = read_log(directory / "memory.log")
        cache_line = "ERROR: Can't create shader cache folder, no shader caching will happen: user://"
        cache_count = sum(line == cache_line for line in engine.splitlines())
        unexplained = "\n".join(line for line in engine.splitlines() if line != cache_line)
        self.require(re.search(r"SCRIPT ERROR|ERROR:|Parse Error", unexplained, re.IGNORECASE) is None,
                     str(directory) + " original engine log contains a real error (only the exact isolated-cache line is classified)")
        starts = re.findall(r"^START [^\r\n]*\bpid=(\d+) ", memory, re.MULTILINE)
        exits = re.findall(r"^EXIT code=(-?\d+) seconds=([0-9.]+)\r?$", memory, re.MULTILINE)
        normal = len(starts) == 1 and len(exits) == 1 and exits[0][0] == "0"
        normal = normal and re.search(r"^(?:STOP\b|TIMEOUT:)", memory, re.MULTILINE) is None
        normal = normal and len(re.findall(r"^QA_DESKTOP_CLOSED=True\r?$", memory, re.MULTILINE)) == 1
        if len(starts) == 1:
            normal = normal and int(starts[0]) == receipt.get("engine_pid")
        if len(exits) == 1:
            elapsed = float(exits[0][1])
            normal = normal and math.isfinite(elapsed) and 0 < elapsed <= number(target["timeout_seconds"], "timeout") + 1.0
            if receipt.get("guardian_seconds") is not None:
                normal = normal and elapsed == number(receipt["guardian_seconds"], "guardian seconds")
        self.require(normal, str(directory) + " original guardian log lacks one clean bounded exit/desktop recovery")
        self.require(receipt.get("cache_warning_count") == cache_count, str(directory) + " classified cache count disagrees with original log")
        return {"engine_log_sha256": engine_hash, "memory_log_sha256": memory_hash,
                "exact_cache_warnings": cache_count, "clean_guardian_exit": normal}

    def check_segment(self, directory, order):
        prior_blockers = len(self.blockers)
        target, target_hash = read_json(directory / "target.json")
        # Record and compare metadata even when this run has not finished.
        try:
            signature = metadata_signature(target)
            self.equal(signature, self.signature, str(directory) + " frozen source/project/driver fingerprint mismatch")
        except (EvidenceError, KeyError, TypeError) as exc:
            # Incompatible evidence remains visible in the audit ledger, but
            # cannot contribute to a passing result. Never cherry-pick it out.
            self.blockers.append(str(directory) + " incompatible source: " + str(exc))
        self.equal(profile_argument(target.get("extra", "")), self.profile_path, str(directory) + " isolated save chain changed")
        report_path = directory / "results" / "report.json"
        report, report_hash = read_json(report_path)
        receipt, receipt_hash = read_json(directory / "receipt.json")
        entry = {"directory": str(directory), "order": order, "target_sha256": target_hash, "report_sha256": report_hash, "receipt_sha256": receipt_hash, "source_revision_label": target.get("source_revision"), "first": report.get("first"), "last": report.get("last"), "passed": report.get("passed"), "completed_requested_segment": report.get("completed_requested_segment"), "scope": report.get("scope"), "configuration": target.get("extra"), "guardian_seconds": receipt.get("guardian_seconds")}
        self.segments.append(entry)
        self.require(receipt.get("exit_code") == 0 and receipt.get("guardian_exit_zero") is True and receipt.get("isolated_desktop_closed") is True, str(directory) + " protected GPU execution did not complete cleanly")
        entry["execution_evidence"] = self.execution_evidence(directory, target, receipt)
        completion = report.get("completed_requested_segment")
        self.require(type(completion) is bool, str(directory) + " missing explicit completion state")
        self.require(type(receipt.get("unexpected_engine_error")) is bool, str(directory) + " missing wrapper error state")
        matching = [value for value in receipt.get("reports", []) if normalized_path(value.get("path", "")) == normalized_path(report_path.resolve())]
        self.require(len(matching) == 1 and matching[0].get("passed") is True and matching[0].get("complete") is completion, str(directory) + " missing matching receipt for this exact report/completion state")
        self.require(report.get("passed") is True and report.get("failures") == [], str(directory) + " reports unresolved test failures")
        maximum_attempts = attempt_limit(target.get("extra", ""))
        self.require(report.get("version") == VERSION122, str(directory) + " unexpected project version label")
        first = integer(report["first"], "first level")
        last = integer(report["last"], "last level")
        self.require(1 <= first <= last <= 80, str(directory) + " invalid requested level range")
        self.require(first == self.next_level, str(directory) + " starts outside the next naturally unlocked level " + str(self.next_level))
        initial = report["initial_profile"]
        final = report["final_profile"]
        if self.previous_profile is None:
            expected = {"coins": 520, "renown": 0, "wins": 0, "matches": 0, "campaign_cleared": [], "owned": STARTER_OWNED, "equipped": STARTER_EQUIPPED}
            self.equal({key: initial.get(key) for key in expected}, expected, "Initial profile is not the untouched starter economy/collection")
            self.require(first == 1, "A complete journey must start at level 1")
        else:
            self.equal(initial, self.previous_profile, str(directory) + " previous final/current initial profile discontinuity")
        ledger = copy.deepcopy(initial)
        for field in ["coins", "renown", "matches", "wins"]:
            ledger[field] = integer(ledger[field], field)
        self.require(len(ledger["owned"]) == len(set(ledger["owned"])), str(directory) + " duplicate initial inventory")
        purchases = report["purchases"]
        attempt_rows = report["rows"]
        self.require(isinstance(purchases, list) and isinstance(attempt_rows, list) and bool(attempt_rows), str(directory) + " no recorded natural matches")
        pointer = 0
        previous_level = None
        previous_attempt = 0
        for position, row in enumerate(attempt_rows):
            tag = str(directory) + " row " + str(position)
            while pointer < len(purchases) and integer(purchases[pointer]["profile_matches"], tag) == ledger["matches"]:
                self.apply_purchase(purchases[pointer], ledger, directory, pointer)
                pointer += 1
            if pointer < len(purchases):
                self.require(integer(purchases[pointer]["profile_matches"], tag) > ledger["matches"], tag + " purchase chronology skipped a transaction")
            level = integer(row["level"], tag)
            attempt = integer(row["attempt"], tag)
            self.require(first <= level <= last and level == self.next_level, tag + " skipped/replayed/reordered campaign level")
            self.require(1 <= attempt <= maximum_attempts and attempt == (previous_attempt + 1 if level == previous_level else 1), tag + " missing or reordered attempt; preserve every failure")
            previous_level, previous_attempt = level, attempt
            self.require(row.get("strategy") == {1: "forward", 2: "reserve", 3: "coast"}.get(attempt), tag + " changed retry strategy not reflected in fixed driver")
            seeds = row["seeds"]
            self.require(seeds.get("model") == 10301 + (attempt - 1) * 97 and seeds.get("ai") == 10732 + (attempt - 1) * 97 and seeds.get("applied_after_initialization") is True, tag + " missing/changed deterministic seed disclosure")
            self.check_controls(row, tag)
            self.require(set(row["equipped"]) == set(STARTER_EQUIPPED) and all(item in ledger["owned"] for item in row["equipped"].values()), tag + " equipment was not owned through this ledger")
            ledger["equipped"] = copy.deepcopy(row["equipped"])
            winner = integer(row["result"]["winner"], tag + " winner")
            self.require(winner in [-1, 0, 1], tag + " invalid natural result")
            won = winner == 0
            was_new = level not in ledger["campaign_cleared"]
            normal_reward = 120 + 12 * (level - 1) + (300 if level % 10 == 0 else 0)
            coins = (normal_reward if was_new else normal_reward // 4) if won else 0
            renown = (3 if level % 10 == 0 else 1) if won and was_new else 0
            expected_reward = {"coins": coins, "renown": renown, "first_clear": won and was_new, "level": level}
            self.equal(row["reward"], expected_reward, tag + " actual reward diverges from frozen first-clear/replay/loss rules")
            ledger["matches"] += 1
            ledger["coins"] += coins
            ledger["renown"] += renown
            if won:
                ledger["wins"] += 1
                if was_new:
                    ledger["campaign_cleared"].append(level)
                    ledger["campaign_cleared"].sort()
                self.next_level += 1
            self.equal(integer(row["coins"], tag), ledger["coins"], tag + " unexplained currency change")
            self.equal(integer(row["renown"], tag), ledger["renown"], tag + " unexplained renown change")
            self.require(isinstance(row.get("hits"), list), tag + " actual contact ledger missing")
            detail = {"segment": str(directory), "row_index": position, "level": level, "attempt": attempt, "winner": winner, "strategy": row.get("strategy"), "high_guard": row.get("high_guard"), "low_line": row.get("low_line"), "result": copy.deepcopy(row["result"]), "reward": copy.deepcopy(row["reward"]), "seeds": copy.deepcopy(seeds), "coins_after": row["coins"], "renown_after": row["renown"], "equipped": copy.deepcopy(row["equipped"]), "contact_count": len(row["hits"]), "command_count": row["controls"]["command_count"]}
            self.attempts.append(detail)
            self.levels[level].append(detail)
            self.total_rows += 1
        while pointer < len(purchases) and integer(purchases[pointer]["profile_matches"], str(directory)) == ledger["matches"]:
            self.apply_purchase(purchases[pointer], ledger, directory, pointer)
            pointer += 1
        self.require(pointer == len(purchases), str(directory) + " unconsumed/omitted purchase entries")
        self.equal(final, ledger, str(directory) + " final profile disagrees with every recorded match and purchase")
        self.equal({key: initial[key] for key in initial if key not in PROGRESS_FIELDS}, {key: final[key] for key in final if key not in PROGRESS_FIELDS}, str(directory) + " unrelated profile fields changed")
        self.require(all(wait.get("ready") is True for wait in report.get("ui_waits", [])), str(directory) + " unresolved armory action readiness")
        if completion is True:
            self.require(self.next_level == last + 1, str(directory) + " claims completion without naturally clearing its requested last level")
            self.require(receipt.get("unexpected_engine_error") is False, str(directory) + " completed segment has an unexplained wrapper error")
            entry["completion_state"] = "completed"
        else:
            terminal_level = integer(attempt_rows[-1]["level"], "last attempted level") if attempt_rows else -1
            terminal_attempts = [row for row in attempt_rows if row.get("level") == terminal_level]
            exhausted = (completion is False and first <= terminal_level <= last and terminal_level == self.next_level
                         and len(terminal_attempts) == maximum_attempts
                         and [row.get("attempt") for row in terminal_attempts] == list(range(1, maximum_attempts + 1))
                         and all(row["result"]["winner"] in [-1, 1] for row in terminal_attempts))
            self.require(exhausted, str(directory) + " incomplete run did not exhaust every declared natural attempt at the unpassed frontier")
            accepted = exhausted and len(self.blockers) == prior_blockers
            entry.update({"completion_state": "natural_attempts_exhausted" if accepted else "invalid_incomplete",
                          "resume_first": terminal_level, "declared_attempt_limit": maximum_attempts,
                          "natural_stop_accepted": accepted, "wrapper_error_classified_as_incomplete": accepted and receipt.get("unexpected_engine_error") is True})
            warning = {"segment": str(directory), "kind": "requested_segment_not_completed", "accepted_for_continuation": accepted,
                       "unpassed_level": terminal_level, "attempts_recorded": len(terminal_attempts),
                       "message": "All natural failures remain recorded. Continue the same saved frontier; this segment itself did not complete its requested range."}
            self.warnings.append(warning)
            entry["completion_warning"] = warning
        self.previous_profile = copy.deepcopy(final)
        entry.update({"matches": len(attempt_rows), "wins": sum(row["result"]["winner"] == 0 for row in attempt_rows), "purchases": len(purchases), "initial_matches": initial["matches"], "final_matches": final["matches"], "coins_after": final["coins"]})

    def audit(self, paths):
        baseline_evidence = {}
        try:
            baseline_evidence = self.baseline_check()
        except (EvidenceError, KeyError, TypeError, OSError) as exc:
            self.blockers.append("Baseline blocked: " + str(exc))
        seen = set()
        for index, raw in enumerate(paths):
            path = raw.resolve()
            key = normalized_path(path)
            if not self.require(key not in seen, "Duplicate supplied segment: " + str(path)):
                continue
            seen.add(key)
            try:
                self.check_segment(path, index)
            except (EvidenceError, KeyError, TypeError, AttributeError, OSError) as exc:
                self.blockers.append(str(path) + ": " + str(exc))
        won_levels = sorted(level for level, attempts in self.levels.items() if any(row["winner"] == 0 for row in attempts))
        self.require(won_levels == list(range(1, 81)), "Incomplete 1–80 journey; missing natural wins: " + str(sorted(set(range(1, 81)) - set(won_levels))))
        self.require(self.next_level == 81, "Final frontier is not the end of level 80")
        if self.previous_profile is not None:
            self.equal(self.previous_profile.get("campaign_cleared"), list(range(1, 81)), "Final save lacks exactly the 80 earned clears")
        chapters = []
        for chapter in range(8):
            numbers = list(range(chapter * 10 + 1, chapter * 10 + 11))
            records = [attempt for level in numbers for attempt in self.levels.get(level, [])]
            chapters.append({"chapter": chapter + 1, "levels": numbers, "complete": all(level in won_levels for level in numbers), "matches": len(records), "losses": sum(row["winner"] == 1 for row in records), "draws": sum(row["winner"] == -1 for row in records), "reward_coins": sum(row["reward"]["coins"] for row in records), "reward_renown": sum(row["reward"]["renown"] for row in records)})
        per_level = []
        for level in range(1, 81):
            records = self.levels.get(level, [])
            per_level.append({"level": level, "attempt_count": len(records), "won": level in won_levels,
                              "reward_coins": sum(row["reward"]["coins"] for row in records),
                              "reward_renown": sum(row["reward"]["renown"] for row in records),
                              "purchases_before_level": [item for item in self.purchases if item["before_level"] == level],
                              "attempts": records})
        return {
            "passed": not self.blockers,
            "status": "complete_recorded_journey" if not self.blockers else "blocked",
            "blockers": self.blockers,
            "warnings": self.warnings,
            "baseline": baseline_evidence,
            "baseline_model_sha256": self.signature["production"]["game/scripts/core/joust_match.gd"] if self.signature else None,
            "explicit_input_order": [str(path.resolve()) for path in paths],
            "segments": self.segments,
            "natural_won_levels": won_levels,
            "matches": self.total_rows,
            "losses": sum(row["winner"] == 1 for row in self.attempts),
            "draws": sum(row["winner"] == -1 for row in self.attempts),
            "chapters": chapters,
            "per_level": per_level,
            "out_of_range_attempts": [row for row in self.attempts if not 1 <= row["level"] <= 80],
            "purchases": self.purchases,
            "final_profile": self.previous_profile,
            "evidence_limits": [
                "Offline audit of explicitly supplied recorded evidence; no new engine execution and no search for favorable runs.",
                "A normal, error-free segment that exhausts every declared natural attempt may resume from its exact final save. Its incomplete warning and every failure remain; crashes, missing reports, rule failures and mixed sources still block.",
                "Scripted world-height control has finite timing but reads engine pose coordinates; it is not image perception, OS input or a fresh human player.",
                "First-entry briefing is skipped by this driver. This does not validate independent tutorial comprehension, perceived difficulty, sustained enjoyment, FPS targets or Windows/iOS release readiness.",
                "Receipt and SHA checks establish consistency with the supplied local evidence, not a signature or proof against deliberate report tampering.",
            ],
        }


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--baseline", type=Path, required=True, help="Explicit reviewed frozen segment directory (target.json required)")
    parser.add_argument("--output", type=Path, help="New output JSON; existing evidence is never overwritten")
    parser.add_argument("segments", nargs="+", type=Path, help="Explicit segment directories in actual play order; no wildcards/discovery")
    args = parser.parse_args(argv)
    result = Auditor(args.baseline).audit(args.segments)
    encoded = json.dumps(result, ensure_ascii=False, indent=2, allow_nan=False) + "\n"
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        try:
            with args.output.open("x", encoding="utf-8", newline="\n") as output:
                output.write(encoded)
        except FileExistsError:
            parser.error("Refusing to overwrite existing evidence: " + str(args.output))
        print(json.dumps({"status": result["status"], "output": str(args.output.resolve()), "recorded_matches": result["matches"], "won_levels": len(result["natural_won_levels"]), "blockers": result["blockers"]}, ensure_ascii=False))
    else:
        print(encoded, end="")
    return 0 if result["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
