"""Index explicit EXPERIENCE-123 receipts without treating diagnostics as release QA."""
from pathlib import Path
import argparse
import hashlib
import json
import re

ROOT = Path(__file__).resolve().parents[2]
LOGS = ROOT / "docs/development/logs"


def digest(path):
    h = hashlib.sha256()
    with path.open("rb") as handle:
        for block in iter(lambda: handle.read(65536), b""):
            h.update(block)
    return h.hexdigest()


def read(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def audit(name):
    if not re.fullmatch(r"phys115-experience123-[a-z0-9-]+", name):
        raise ValueError("Explicit phase-local run name required")
    directory = LOGS / name
    target = read(directory / "target.json")
    receipt_path = directory / "receipt.json"
    if not receipt_path.is_file():
        raise ValueError(f"Run has no final receipt: {name}")
    receipt = read(receipt_path)
    memory = (directory / "memory.log").read_text(encoding="utf-8-sig")
    engine = (directory / "engine.log").read_text(encoding="utf-8-sig")
    row = {
        "name": name, "source_revision": target.get("source_revision"),
        "budget": target.get("budget"),
        "verification_mode": "isolated GPU" if target.get("budget") in ("gpu", "render_diagnostics_512") else "headless",
        "exit_code": receipt.get("exit_code"),
        "guardian_exit_zero": receipt.get("guardian_exit_zero"),
        "isolated_desktop_closed": receipt.get("isolated_desktop_closed"),
        "unexpected_engine_error": receipt.get("unexpected_engine_error"),
        "cache_warning_count": receipt.get("cache_warning_count"),
        "objectdb_exit_warning": "ObjectDB instances leaked at exit" in engine,
        "start_record": next((line for line in memory.splitlines() if line.startswith("START ")), None),
        "exit_records": [line for line in memory.splitlines() if line.startswith("EXIT ")],
        "peak_private_mib": max((float(v) for v in re.findall(r"privateMiB=([0-9.]+)", memory)), default=None),
        "peak_working_mib": max((float(v) for v in re.findall(r"workingMiB=([0-9.]+)", memory)), default=None),
        "minimum_available_ram_mib": min((float(v) for v in re.findall(r"availableRamMiB=([0-9.]+)", memory)), default=None),
        "files": {}, "reports": [],
    }
    for file in ("target.json", "receipt.json", "memory.log", "engine.log"):
        row["files"][file] = digest(directory / file)
    for file in ("report.json", "results/report.json"):
        path = directory / file
        if not path.is_file():
            continue
        report = read(path)
        # Preserve the report's own gate; absent `passed` is not a pass.
        item = {"file": file, "sha256": digest(path),
                "passed": report.get("passed"), "complete": report.get("complete"),
                "failures": report.get("failures"), "scope": report.get("scope"),
                "case_count": len(report["cases"]) if isinstance(report.get("cases"), list) else None}
        for key in ("checks", "releases", "comparisons", "wall_seconds", "requested_seconds"):
            if key in report:
                item[key] = report[key]
        if isinstance(report.get("candidate122"), dict):
            item["candidate"] = {key: report["candidate122"].get(key) for key in ("label", "manifest", "model", "mounted", "body")}
        if isinstance(report.get("candidate"), dict):
            item["candidate"] = {key: report["candidate"].get(key) for key in ("label", "manifest", "model", "mounted", "body")}
        row["reports"].append(item)
    return row


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("runs", nargs="+")
    args = parser.parse_args()
    if len(args.runs) != len(set(args.runs)):
        raise ValueError("Duplicate run")
    out = args.out.resolve()
    if not out.is_relative_to(ROOT / "docs/development") or out.exists():
        raise ValueError("New workspace evidence file required; earlier evidence is preserved")
    result = {"schema": "experience123-receipt-index-v1", "audit_sha256": digest(Path(__file__)),
              "scope": "Explicit completed run receipts only. Failed candidates remain failed. No aggregate release pass, human acceptance, or final-stage completion is inferred.",
              "runs": [audit(name) for name in args.runs]}
    out.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"runs": len(result["runs"]), "path": str(out), "sha256": digest(out)}))


if __name__ == "__main__":
    main()
