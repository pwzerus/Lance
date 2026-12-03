"""Prepare/audit EXPERIENCE-122 frames; never run ffmpeg, copy frames, or delete files.

prepare RESULTS [--first-frame N --last-frame M] [--prefix frames_encode]
verify RESULTS [--prefix frames_encode] [--png SOURCE_INDEX=decoded/frame.png]
               [--showinfo decoded/showinfo.log]

Indices are original zero-based journal indices, including for selected ranges.
Exact pixel checks require direct BMP decoding or lossless RGB video, not YUV/H.264.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import re
import statistics
import struct
import sys
from decimal import Decimal
from pathlib import Path

LOG_ROOT = Path("E:/GALUMU/docs/development/logs")
FRAME_LIMIT = 840
BYTE_LIMIT = 4 * 1024**3
FRAME_NAME = re.compile(r"frames/frame_\d{4}\.bmp")


def require(ok: bool, message: str) -> None:
    if not ok:
        raise ValueError(message)


def integer(value, label: str, minimum: int = 0) -> int:
    require(type(value) is int and value >= minimum, f"Invalid integer {label}: {value!r}")
    return value


def results_path(value: str) -> Path:
    requested = Path(value)
    require(requested.is_absolute(), "RESULTS must be an absolute path")
    path = requested.resolve(strict=True)
    root = LOG_ROOT.resolve(strict=True)
    require(path.is_dir() and path.name == "results", "Expected an existing results directory")
    require(path.parent.parent == root and re.fullmatch(r"phys115-experience122-[a-z0-9-]+", path.parent.name) is not None,
            "RESULTS must belong to E:/GALUMU/docs/development/logs/phys115-experience122-*/results")
    return path


def inside_file(root: Path, value: str) -> Path:
    supplied = Path(value)
    path = (supplied if supplied.is_absolute() else root / supplied).resolve(strict=True)
    require(path.is_relative_to(root) and path.is_file(), f"File escapes this results directory: {value}")
    return path


def read_bmp_header(path: Path) -> dict:
    with path.open("rb") as stream:
        header = stream.read(122)
    require(len(header) == 122 and header[:2] == b"BM", f"Not a BMP V4: {path.name}")
    size, offset = struct.unpack_from("<I", header, 2)[0], struct.unpack_from("<I", header, 10)[0]
    dib, width, signed_height = struct.unpack_from("<Iii", header, 14)
    planes, depth, compression = struct.unpack_from("<HHI", header, 26)
    masks = struct.unpack_from("<IIII", header, 54)
    require(dib == 108 and offset == 122 and planes == 1 and depth == 32 and compression == 3,
            f"Unsupported BMP layout: {path.name}")
    require(0 < width <= 8192 and 0 < abs(signed_height) <= 8192, f"Invalid BMP dimensions: {path.name}")
    modes = {(0xFF, 0xFF00, 0xFF0000, 0xFF000000): "RGBA", (0xFF0000, 0xFF00, 0xFF, 0xFF000000): "BGRA"}
    require(masks in modes, f"Unsupported BMP channel masks: {path.name}: {masks}")
    expected = offset + width * abs(signed_height) * 4
    require(expected - offset <= 64 * 1024**2, f"One decoded frame exceeds the 64 MiB pixel budget: {path.name}")
    require(size == expected == path.stat().st_size, f"BMP header/file size mismatch: {path.name}")
    require(struct.unpack_from("<I", header, 34)[0] == expected - offset, f"BMP pixel byte count mismatch: {path.name}")
    return {"width": width, "height": abs(signed_height), "orientation": 1 if signed_height < 0 else -1,
            "raw_mode": modes[masks], "offset": offset, "bytes": expected}


def load_frames(root: Path) -> tuple[list[dict], str]:
    journal = inside_file(root, "frames.jsonl")
    require(journal.stat().st_size <= 16 * 1024**2, "Frame journal exceeds the bounded capture format")
    raw = journal.read_bytes()
    rows = [json.loads(line) for line in raw.decode("utf-8-sig").splitlines() if line.strip()]
    require(2 <= len(rows) <= FRAME_LIMIT, "Expected 2 through 840 actual frame records")
    previous = -1
    events = 0
    total = 0
    dimensions = None
    for index, row in enumerate(rows):
        require(isinstance(row, dict), f"Frame {index} is not an object")
        require(integer(row.get("index"), "index") == index, "Non-contiguous original frame indices")
        name = row.get("file", "")
        require(isinstance(name, str) and FRAME_NAME.fullmatch(name) is not None and name == f"frames/frame_{index:04d}.bmp",
                f"Unexpected frame filename at index {index}")
        timestamp = integer(row.get("wall_usec"), "wall_usec")
        require(timestamp > previous, f"Display timestamps are not strictly increasing at {index}")
        require(integer(row.get("elapsed_usec"), "elapsed_usec") == timestamp - rows[0]["wall_usec"],
                f"Elapsed timestamp mismatch at {index}")
        previous = timestamp
        width, height = integer(row.get("width"), "width", 1), integer(row.get("height"), "height", 1)
        if dimensions is None:
            dimensions = (width, height)
        require((width, height) == dimensions, "Frame dimensions changed within one capture")
        header = read_bmp_header(inside_file(root, name))
        require((header["width"], header["height"]) == dimensions, f"Journal/BMP dimensions disagree at {index}")
        require(integer(row.get("bytes"), "bytes", 1) == header["bytes"], f"Journal/file size disagrees at {index}")
        total += header["bytes"]
        current_events = integer(row.get("event_count"), "event_count")
        require(current_events >= events and row.get("event_last_index") == current_events - 1,
                f"Non-monotonic or inconsistent event index at {index}")
        events = current_events
        for field in ("model_time", "time_scale"):
            require(type(row.get(field)) in (int, float) and math.isfinite(row[field]) and row[field] >= 0,
                    f"Invalid {field} at {index}")
        for field in ("readback_usec", "frame_write_usec", "bmp_pack_usec", "capture_usec", "missed_sampling_slots"):
            integer(row.get(field), field)
    require(total <= BYTE_LIMIT, "Frame files exceed the 4 GiB per-run budget")
    require(rows[-1]["elapsed_usec"] <= 35_000_000, "Frame timestamps exceed the 35 second capture budget")
    return rows, hashlib.sha256(raw).hexdigest()


def timing_summary(rows: list[dict]) -> dict:
    elapsed = (rows[-1]["wall_usec"] - rows[0]["wall_usec"]) / 1_000_000
    result = {"frames": len(rows), "first_index": rows[0]["index"], "last_index": rows[-1]["index"],
              "display_span_seconds": elapsed, "actual_sample_hz": (len(rows) - 1) / elapsed,
              "total_frame_bytes": sum(row["bytes"] for row in rows), "missed_slots": sum(row["missed_sampling_slots"] for row in rows)}
    for field in ("readback_usec", "frame_write_usec", "bmp_pack_usec", "capture_usec"):
        values = sorted(row[field] / 1000 for row in rows)
        result[field.replace("_usec", "_ms")] = {"mean": statistics.fmean(values), "median": statistics.median(values),
                                                 "p95": values[math.ceil(len(values) * .95) - 1], "max": values[-1], "total": sum(values)}
    return result


def write_new(path: Path, text: str) -> None:
    with path.open("x", encoding="utf-8", newline="\n") as stream:
        stream.write(text)


def prepare(root: Path, args) -> dict:
    rows, digest = load_frames(root)
    first = 0 if args.first_frame is None else args.first_frame
    last = len(rows) - 1 if args.last_frame is None else args.last_frame
    require(0 <= first < last < len(rows), "Select at least two existing frames with inclusive --first-frame/--last-frame")
    selected = rows[first:last + 1]
    manifest = root / f"{args.prefix}.ffconcat"
    audit_path = root / f"{args.prefix}.audit.json"
    require(not manifest.exists() and not audit_path.exists(), "Preserve existing outputs; use a new --prefix")
    lines = ["ffconcat version 1.0"]
    for position, row in enumerate(selected):
        lines += [f"file '{row['file']}'", "option framerate 1000"]
        if position + 1 < len(selected):
            delta = selected[position + 1]["wall_usec"] - row["wall_usec"]
            lines.append(f"duration {Decimal(delta) / Decimal(1_000_000):.6f}")
    # The final displayed frame occurs once. No generated tail or duplicated endpoint.
    event_frames = []
    previous_events = 0
    for row in rows:
        if row["event_count"] > previous_events:
            event_frames.append({"source_index": row["index"], "elapsed_usec": row["elapsed_usec"],
                                 "new_event_indices": list(range(previous_events, row["event_count"]))})
        previous_events = row["event_count"]
    audit = {"format_validated": True, "results": str(root), "frame_index_sha256": digest,
             "source_summary": timing_summary(rows), "selected_summary": timing_summary(selected),
             "width": rows[0]["width"], "height": rows[0]["height"], "new_event_frames": event_frames,
             "selected": [{"source_index": row["index"], "file": row["file"], "bytes": row["bytes"],
                           "expected_pts_usec": row["wall_usec"] - selected[0]["wall_usec"]} for row in selected],
             "source_frame_content_hashed": False, "encoding_performed": False,
             "limits": "All BMP headers, sizes, file presence and journal timestamps checked. Journal SHA is not a hash of all pixel payloads. No ffmpeg, frame copies, deletion, interpolation or gameplay/human judgment. Capture overhead is not uninstrumented game FPS."}
    write_new(manifest, "\n".join(lines) + "\n")
    write_new(audit_path, json.dumps(audit, ensure_ascii=False, indent=2) + "\n")
    return {"audit": str(audit_path), "manifest": str(manifest), "selected_summary": audit["selected_summary"], "new_event_frames": event_frames}


def compare_png(root: Path, row: dict, png_name: str) -> dict:
    from PIL import Image, ImageChops

    bmp_path, png_path = inside_file(root, row["file"]), inside_file(root, png_name)
    require(png_path.suffix.lower() == ".png", "Decoded comparison must be a PNG")
    header = read_bmp_header(bmp_path)
    with bmp_path.open("rb") as stream:
        stream.seek(header["offset"])
        pixels = stream.read()
    # Interpret raw bytes from masks and signed height, without asking Pillow to decode BMP.
    source = Image.frombytes("RGBA", (header["width"], header["height"]), pixels, "raw", header["raw_mode"], 0, header["orientation"])
    del pixels
    with Image.open(png_path) as opened:
        require(opened.size == source.size, f"Decoded PNG was resized: {png_path.name}")
        decoded = opened.convert("RGBA")
    difference = ImageChops.difference(source, decoded)
    extrema = difference.getextrema()
    bands = difference.split()
    maximum = bands[0].copy()
    for band in bands[1:]:
        combined = ImageChops.lighter(maximum, band)
        maximum.close(); maximum = combined
    changed_pixels = sum(maximum.histogram()[1:])
    row_result = {"source_index": row["source_index"], "decoded_png": str(png_path.relative_to(root)),
                  "width": source.width, "height": source.height, "exact_rgba_equal": changed_pixels == 0,
                  "different_pixels": changed_pixels, "max_channel_difference_rgba": [high for _, high in extrema],
                  "difference_bbox": maximum.getbbox(), "bmp_raw_mode_from_masks": header["raw_mode"],
                  "bmp_top_down": header["orientation"] == 1}
    source.close(); decoded.close(); difference.close(); maximum.close()
    for band in bands:
        band.close()
    return row_result


def verify_pts(root: Path, selected: list[dict], name: str) -> dict:
    path = inside_file(root, name)
    require(path.stat().st_size <= 32 * 1024**2, "Showinfo log unexpectedly exceeds 32 MiB")
    pattern = re.compile(r"\bn:\s*(\d+)\s+pts:\s*-?\d+\s+pts_time:\s*([-+\d.eE]+)")
    entries = []
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        if "showinfo" not in line:
            continue
        found = pattern.search(line)
        if found:
            entries.append((int(found[1]), Decimal(found[2])))
    failures = []
    if len(entries) != len(selected):
        failures.append(f"Decoded frame count {len(entries)} differs from source count {len(selected)}")
    errors = []
    for ordinal, (number, timestamp) in enumerate(entries):
        if ordinal >= len(selected):
            break
        if number != ordinal or not timestamp.is_finite():
            failures.append(f"Invalid/repeated frame index or time at decoded frame {ordinal}"); continue
        if ordinal and timestamp <= entries[ordinal - 1][1]:
            failures.append(f"Non-increasing decoded timestamp at frame {ordinal}")
        error = abs(timestamp - Decimal(selected[ordinal]["expected_pts_usec"]) / Decimal(1_000_000))
        errors.append(error)
        if error > Decimal("0.001000001"):
            failures.append(f"Frame {ordinal} timestamp differs by {float(error) * 1000:.6f} ms")
    return {"passed": not failures, "decoded_frames": len(entries), "expected_frames": len(selected),
            "max_error_ms": float(max(errors, default=Decimal(0))) * 1000, "failures": failures,
            "scope": "Every decoded frame number and pts_time checked against actual sampled timestamps; tolerance 1 ms. Pixel identity is checked only for explicitly supplied PNGs."}


def verify(root: Path, args) -> dict:
    require(args.png or args.showinfo, "Verify needs --png SOURCE_INDEX=FILE and/or --showinfo FILE")
    require(len(args.png) <= 16, "Verify at most 16 selected PNGs per invocation")
    output = root / f"{args.prefix}.verify.json"
    require(not output.exists(), "Preserve existing verification output; use a new prepared --prefix")
    rows, digest = load_frames(root)
    audit = json.loads(inside_file(root, f"{args.prefix}.audit.json").read_text(encoding="utf-8"))
    require(audit["frame_index_sha256"] == digest, "Frame journal changed after preparation")
    selected = audit["selected"]
    require(isinstance(selected, list) and len(selected) >= 2, "Invalid prepared selection")
    lookup = {}
    for index, item in enumerate(selected):
        source_index = integer(item.get("source_index"), "selected source_index")
        require(source_index < len(rows), "Prepared index is outside the source capture")
        require(not index or source_index == selected[index - 1]["source_index"] + 1, "Prepared selection is not contiguous")
        require(item["file"] == rows[source_index]["file"] and item["bytes"] == rows[source_index]["bytes"], "Prepared file metadata changed")
        require(item["expected_pts_usec"] == rows[source_index]["wall_usec"] - rows[selected[0]["source_index"]]["wall_usec"], "Prepared timestamp changed")
        lookup[source_index] = item
    result = {"passed": True, "frame_index_sha256": digest, "png_checks": [], "pts_check": None, "failures": [],
              "limits": "Exact PNG comparison assumes direct BMP decoding or RGB lossless encoding. Lossy YUV/H.264 changes are not excused as exact equality. No ffmpeg or deletion is performed."}
    for specification in args.png:
        try:
            number, name = specification.split("=", 1)
            index = int(number)
            require(index in lookup, f"PNG frame {index} is outside the prepared selection")
            check = compare_png(root, lookup[index], name)
            result["png_checks"].append(check)
            if not check["exact_rgba_equal"]:
                result["failures"].append(f"Full-resolution pixel comparison failed for source frame {index}")
        except (ValueError, OSError) as error:
            result["failures"].append(str(error))
    if args.showinfo:
        result["pts_check"] = verify_pts(root, selected, args.showinfo)
        result["failures"].extend(result["pts_check"]["failures"])
    result["passed"] = not result["failures"]
    write_new(output, json.dumps(result, ensure_ascii=False, indent=2) + "\n")
    return result


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("mode", choices=("prepare", "verify"))
    parser.add_argument("results")
    parser.add_argument("--prefix", default="frames_encode")
    parser.add_argument("--first-frame", type=int)
    parser.add_argument("--last-frame", type=int)
    parser.add_argument("--png", action="append", default=[])
    parser.add_argument("--showinfo")
    args = parser.parse_args()
    try:
        require(re.fullmatch(r"[a-z][a-z0-9_]{0,63}", args.prefix) is not None, "Invalid local output prefix")
        require(args.mode != "prepare" or not (args.png or args.showinfo), "PNG/PTS checks belong to verify mode")
        require(args.mode != "verify" or (args.first_frame is None and args.last_frame is None), "Verify uses the already prepared selection")
        root = results_path(args.results)
        result = prepare(root, args) if args.mode == "prepare" else verify(root, args)
        print(json.dumps(result, ensure_ascii=False, indent=2))
        return 0 if result.get("passed", True) else 1
    except (ValueError, OSError, KeyError, TypeError, ImportError) as error:
        print(f"VIDEO122 audit error: {error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
